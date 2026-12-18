class_name Campaign
extends RefCounted
## Plays a career by itself, by the game's real rules, to see whether it holds: every morning it repairs, works and buys like a
## sensible player, every evening it races the one who gets it furthest. Races are simulated, not driven. For tests and
## tools/campaign.gd; the game never runs it.

## How good the player is: reaction (mean, spread), shift error, share of the best tune they find, jobs they get right.
## Reaction is seconds after green over AiDriver.LIGHT_REACTION_S, as real people in a browser let go: 0.40, 0.30, 0.25 and 0.21 s.
const PLAYERS := {
	"new": {"react": 0.23, "spread": 0.08, "shift": 260.0, "tune": 0.0, "jobs": 0.6},
	"decent": {"react": 0.13, "spread": 0.05, "shift": 130.0, "tune": 0.6, "jobs": 0.85},
	"good": {"react": 0.08, "spread": 0.03, "shift": 50.0, "tune": 1.0, "jobs": 0.95},
	"perfect": {"react": 0.04, "spread": 0.01, "shift": 12.0, "tune": 1.0, "jobs": 1.0},
}
## What to buy, in order; each is fitted where it goes. [part, only worth it once another is there]
const SHOPPING: PackedStringArray = ["perf_ignition", "drag_radial", "street_cam", "drag_shocks", "long_runner", "front_coilovers", "ported_heads", "short_throw_5", "high_flow_fuel",
	"t61_turbo", "street_clutch", "close_ratio_5", "stripped", "limited_slip", "nos_dual", "race_cam", "light_panels", "twin_pump_fuel", "et_slick", "wheelie_short", "forged_54", "race_heads",
	"coil_on_plug", "twin_disc", "t76_turbo", "race_fuel", "single_plane", "ladder_bar", "drag_struts", "drag_4spd", "spool_diff", "roller_cam", "nos_triple", "stroker_58", "carbon_panels", "magneto", "cnc_heads", "tunnel_ram",
	"prog_ignition", "four_link", "pro_slick", "alloy_58", "twin_t58", "methanol_fuel", "triple_disc", "sequential", "slippery"]

## Parts are repaired from this much wear: past CarAge.FRESH_WEAR they cost time, and the dearer the later.
const REPAIR_FROM := 50.0

var c: Career
var build: CarBuild
var who: Dictionary
var player := AiProfile.new()
var log: Array[Dictionary] = []
## Every night goes into the log, not only the steps up.
var diary := false
## Money by where it came from and went to.
var books := {}
## The same for the races, entry and stake included: kind -> [nights, won, money]. A bet or a car on it counts as a kind of its own.
var by_kind := {}
var nos_from := 1
var my_et := {}
var _dice := RandomNumberGenerator.new()
var _tuned := ""
var _won_today := false
## Runs raced, and the breakdowns on them by name (none while Mishap is switched off).
var runs_raced := 0
var mishaps := {}
## Events a night: 1 goes home after the first race; more go back to the meet for another while the night goes on
## (Career.night_goes_on), as a player may.
var events := 1
## Events raced, and nights raced (more events than nights: it went back to the meet).
var events_raced := 0
var nights_raced := 0
## One-against-one nights won and lost, and the catch-up (RivalMemory.assist_s) summed over them.
var series := {"won": 0, "lost": 0, "help": 0.0}


func _init(kind := "decent", difficulty := "normal", seed := 1) -> void:
	who = PLAYERS[kind]
	_dice.seed = seed
	Session.start_career(difficulty, seed)
	c = Session.career
	build = Session.build
	player.reaction_mean_s = who.react
	player.reaction_spread_s = who.spread
	player.shift_error_rpm = who.shift


## Plays until the finals are won, the career ends or `days` pass.
func run(days := 400) -> void:
	note("start")
	while c.day <= days and not c.over and not c.world.won:
		_morning()
		_evening()


func note(what: String) -> void:
	log.append({"day": c.day, "what": what, "money": c.money, "loan": c.loan, "region": c.world.region, "rank": c.world.rank_of_player(c.world.region) if c.world.region != "finals" else 0,
		"et": snappedf(best_et(), 0.01), "rep": c.reputation})


func _book(what: String, before: int) -> void:
	books[what] = int(books.get(what, 0)) + c.money - before


func best_et(finish := Timeslip.QUARTER_M) -> float:
	var key := "%s %.0f" % [_key(), finish]
	if not my_et.has(key):
		my_et[key] = Tuner.pass_of(build.to_spec(), finish, nos_from).et
	return my_et[key]


## What the next jobs, bills and races cost or bring is written down as it goes.
func _tally(kind: String, won: bool, amount: int) -> void:
	var t: Array = by_kind.get(kind, [0, 0, 0])
	by_kind[kind] = [t[0] + 1, t[1] + int(won), t[2] + amount]


func _key() -> String:
	return str(hash([build.model.id, nos_from, build.parts.values().map(func(p): return p.id), build.tune.to_dict(), build.faults.size(), int(build.shell / 4.0), build.wear.values().map(func(w): return int(w / 10.0))]))


func _morning() -> void:
	for s in Career.SPONSOR_DEALS:  # the best two who want them
		if c.reputation >= int(Career.SPONSOR_DEALS[s].rep) and c.deal(s).is_empty():
			if c.deals.size() >= Career.MAX_DEALS and int(c.deals[0].get("pay", Career.SPONSOR_DEALS[c.deals[0].name].pay)) < int(Career.SPONSOR_DEALS[s].pay):
				c.deals.remove_at(0)
			c.sign_sponsor(s)
	_repair()
	_shop()
	_work()
	_tune()


## Customers first: they pay best by the hour.
func _work() -> void:
	var before := c.money
	for j in c.jobs.duplicate():
		if j.accepted or c.jobs.filter(func(x): return x.accepted).size() >= Career.JOB_BAY:
			continue
		var f := FaultCatalog.get_fault(j.fault)
		if c.hours_left < Career.JOB_TEST_HOURS[f.test] + Career.JOB_REPLACE_HOURS + 0.5 or not c.can_afford(Career.JOB_PART_COST):
			continue
		c.accept_job(j.id)
		var tries := 0
		while not j.diagnosed and tries < 3 and c.hours_left > 1.0:
			tries += 1
			c.job_test(j.id, f.test if _dice.randf() < who.jobs else Career.JOB_TEST_HOURS.keys()[_dice.randi_range(0, 3)])
		if j.diagnosed and c.job_replace(j.id, f.slot) == "":
			c.deliver(j.id)
	_book("jobs", before)
	before = c.money
	for w in c.work.duplicate():
		if not w.accepted and c.work.filter(func(x): return x.accepted).size() < 1 and c.hours_left > 3.0:
			WorkOrders.accept(c, int(w.id))
	for w in c.work.duplicate():
		if w.accepted and c.hours_left > 1.5:
			WorkOrders.work(c, int(w.id))
	_book("other work", before)


## Faults on the own car are found and mended (a new part), worn parts repaired once they cost time, worn tyres bought.
func _repair() -> void:
	var before := c.money
	for f in build.faults.duplicate():
		var fault := FaultCatalog.get_fault(f.id)
		if f.id == Mishap.PLUG_FAULT:
			if c.hours_left >= Mishap.PLUGS_HOURS and c.spend(mini(c.money, Mishap.PLUGS_PRICE), "Cleaned the plugs"):
				c.use_hours(Mishap.PLUGS_HOURS)
				Mishap.clean_plugs(build)
		elif fault != null:
			_replace(fault.slot)
	for slot in Mishap.patchable(build):  # no money for a new one
		if c.hours_left > 0.0 and c.spend(Mishap.patch_price(c.money), "Patched up the car"):
			Mishap.patch(build, slot)
			c.use_hours_spanning(Mishap.PATCH_HOURS)
			build.apart = build.apart or c.carry_hours > 0.0
	for slot in Repair.slots_to_repair(build):  # worst first, while there is time and money for it
		if float(build.wear.get(slot, 0.0)) > REPAIR_FROM:
			_mend(slot)
	if float(build.wear.get("tyres", 0.0)) > 55.0 and build.parts.has("tyres"):
		_replace("tyres")
	if build.shell > 25.0 and c.hours_left > 0.0 and c.money > Chassis.mend_price(build) + 300 and c.spend(Chassis.mend_price(build), "Weld up"):
		build.shell = 0.0
		c.use_hours_spanning(Chassis.MEND_HOURS * (1.0 if c.has_tool("welder") else Career.NO_TOOL_FACTOR))
		build.apart = build.apart or c.carry_hours > 0.0
	_book("repairs", before)


## A worn part is repaired: cheaper than a new one, but it takes its hours (and may run into tomorrow).
func _mend(slot: String) -> void:
	var p: Part = build.parts[slot]
	var wear := float(build.wear.get(slot, 0.0))
	var cost := Repair.price(p, build.line_of(slot), wear, build.model)
	if c.money >= cost + 500 + c.bills_due() and c.hours_left > 0.0 and c.spend(cost, "Repair"):
		if c.use_hours_spanning(Repair.hours(p, wear, c)):  # hours_left > 0, so it always starts
			Repair.apply(build, slot)
		build.apart = build.apart or c.carry_hours > 0.0


func _replace(slot: String) -> void:
	var p: Part = build.parts[slot]
	var cost := Career.renew_cost(p, build.line_of(slot), build.model)
	if c.money >= cost + 100 and c.hours_left > 0.0 and c.spend(cost, "Replace"):
		build.replace_part(slot)
		c.use_hours_spanning(c.fit_hours(p))
		build.apart = build.apart or c.carry_hours > 0.0


## The next part on the list, with its tool when the tool pays for itself.
func _shop() -> void:
	if c.hours_left <= 0.0 or c.carry_hours > 0.0:
		return
	var before := c.money
	var p := next_part()
	var keep := 500 + c.bills_due()
	if p != null and _can_buy(p, keep):
		_buy_part(p, keep)
	_book("parts and tools", before)


## The next part worth having on this car, or null.
func next_part() -> Part:
	var list := Array(SHOPPING)
	var brace := Chassis.needed(build, 1.12)
	if brace == "" and Under.strip_refusal(build) != "":
		brace = "roll_cage" if Chassis.strip_et(build) <= Chassis.CAGE_ET + 0.15 else "roll_bar"  # by the inspectors' clock
	if brace != "":
		list.push_front(brace)
	for id in list:
		var p := PartCatalog.equivalent(PartCatalog.get_part(id), build.model)
		if p == null or p.price == 0:
			continue
		var now: Part = build.parts.get(p.slot)
		if now == null or (now.price < p.price and now.id != p.id):
			return p
	return null


func _can_buy(p: Part, keep: int) -> bool:
	return c.money >= p.price + keep


## Pays for it and fits it, with its tool when there is money for that too.
func _buy_part(p: Part, keep: int) -> void:
	var now: Part = build.parts.get(p.slot)
	var tool: int = Career.TOOLS.get(p.required_tool, 0) if p.required_tool != "" and not c.has_tool(p.required_tool) else 0
	if tool > 0 and c.money >= p.price + tool + keep:
		c.spend(tool, "Bought a tool")
		c.tools.append(p.required_tool)
	c.spend(p.price, "Bought " + p.display_name)
	if now != null:
		c.earn(Career.sell_value(Career.make_item(now.id, float(build.wear.get(p.slot, 0.0)), "")), "Sold")
	c.use_hours_spanning(c.fit_hours(p))
	build.apart = build.apart or c.carry_hours > 0.0
	build.install(p)
	build.replace_part(p.slot)
	if p.slot == "power_adder":
		build.tune.boost_psi = float(p.effects.boost_max_psi) * 0.8
		build.apply_clamp()
	_tuned = ""


## A tune as good as this player finds.
func _tune() -> void:
	var key := str(build.parts.values().map(func(p): return p.id))
	if key == _tuned or who.tune <= 0.0:
		return
	_tuned = key
	var best := _best_tune()
	nos_from = int(best.nos_from)
	var t: Tune = best.tune
	var part := float(who.tune)
	for f in ["afr", "ignition_adv_deg", "boost_psi", "launch_rpm", "shift_light_rpm", "final_drive"]:
		build.tune.set(f, lerpf(float(build.tune.get(f)), float(t.get(f)), part))
	build.tune.rev_limiter_rpm = t.rev_limiter_rpm
	if part >= 0.9:
		build.tune = t.copy()
	build.apply_clamp()


## Tunes found before, by car and parts, when somebody keeps them (tools/campaign_play.gd: finding one takes ten seconds).
static var tunes = null


func _best_tune() -> Dictionary:
	if tunes == null:
		return Tuner.best(build, Timeslip.QUARTER_M, null, 2)
	var key := str(hash([build.model.id, build.parts.keys(), build.parts.values().map(func(p): return p.id), build.parts.values().map(func(p): return str(p.effects))]))
	if not tunes.has(key):
		var b := Tuner.best(build, Timeslip.QUARTER_M, null, 2)
		tunes[key] = {"nos_from": b.nos_from, "tune": b.tune.to_dict()}
	return {"nos_from": int(tunes[key].nos_from), "tune": _tune_from(tunes[key].tune)}


static func _tune_from(d: Dictionary) -> Tune:
	var t := Tune.new()
	for f in Tune.FIELDS:
		var now = t.get(f)
		var v = d.get(f, now)
		t.set(f, PackedFloat32Array(v) if now is PackedFloat32Array else (PackedInt32Array(v) if now is PackedInt32Array else (int(v) if now is int else v)))
	return t


## The race that gets them furthest tonight, if the car is whole.
func _evening() -> void:
	var day := c.day
	if c.impounded() or (c.carry_hours > 0.0 and build.apart) or not c.pending_raid.is_empty():
		_end()
		return
	var region := c.world.region
	c.wait_until("night")
	if region != "finals" and c.world.left_in(region).is_empty():
		var next: String = WorldState.ORDER[WorldState.ORDER.find(region) + 1]
		var cost := 300 * WorldData.region(next).number
		if c.money > cost + 300:
			note("beat everyone in " + region)
			c.travel(next)
			note("arrives in " + next)
			return
	var strip := WorldData.legal_venue(region)
	var dry := not c.conditions.wet
	var raced := -1
	while _can_race(day) and c.races_tonight != raced:  # back to the meet for another, while something there is worth it
		raced = c.races_tonight
		_tonight(day, region, strip, dry)
	if c.day == day:
		_end()


## Whether tonight has room for another event.
func _can_race(day: int) -> bool:
	return c.day == day and c.night.is_empty() and c.races_tonight < events


## One pick of tonight's races: the one that gets them furthest.
func _tonight(day: int, region: String, strip: Venue, dry: bool) -> void:
	if region == "finals":
		if dry:
			_race("bracket", strip, "")
	else:
		# Whoever is left at the place you have got to, if the car is good for it.
		for v in WorldData.venues_in(region):
			var left := c.world.left_at(v.id)
			if left.is_empty():
				continue
			if (dry or not v.legal) and c.world.heat_at(v.id) < 70.0:
				for id in left:
					if _can_race(day) and _chance(id, v.finish_m) > 0.3:
						_race(RaceTerms.kind_against(c, v, id), v, id)
			break
		# Else a call-out up the ladder, or somebody on the street who can be beaten.
		if _can_race(day) and dry:
			for id in c.world.targets_at(strip.id):
				if _can_race(day) and _chance(id, strip.finish_m) > 0.4:
					_race("heads_up", strip, id)
		if _can_race(day):
			var spots := WorldData.venues_in(region).filter(func(v): return not v.legal and c.world.is_open(v.id))
			spots.sort_custom(func(a, b): return c.world.heat_at(a.id) < c.world.heat_at(b.id))
			var drivers: Array = Array(c.world.present_at(spots[0].id)).filter(func(id): return _chance(id, spots[0].finish_m) > 0.5) if not spots.is_empty() else []
			if not drivers.is_empty() and c.world.heat_at(spots[0].id) < 45.0 and c.money > 150:
				_race("heads_up", spots[0], drivers[-1])
		# Back at the meet with nothing else worth it: the strip's bracket, once a night.
		if events > 1 and c.races_tonight > 0 and _can_race(day) and dry and not c.bracket_tonight and _chance(_drivers(region)[-1].id, strip.finish_m) > 0.35:
			_race("bracket", strip, "")


func _end() -> void:
	if not c.pending_raid.is_empty():
		if c.raid_pay_fine() != "":
			c.raid_run()
		return
	var before := c.money
	c.end_day()
	_book("bills and interest", before)


func _drivers(region: String) -> Array:
	return (AiProfile.finals_field() if region == "finals" else AiProfile.for_region(region)) as Array


## The share of races won against a driver, from both cars' times and both drivers' hands, as the driver turns up tonight
## (RivalMemory: what they remember of you, and the catch-up). A rival who jumps the light loses.
func _chance(id: String, finish: float, late := 0.0) -> float:
	var a := RivalMemory.adjust(c, AiProfile.get_profile(id))
	var p: AiProfile = a.profile
	var gap: float = rival_et(p, finish, float(a.power)) + p.reaction_mean_s - best_et(finish) - who.react - float(who.shift) * 0.0001 - late
	var spread: float = sqrt(pow(p.reaction_spread_s, 2.0) + pow(who.spread, 2.0) + 0.0016)
	var red := 0.5 + 0.5 * erf_approx(-p.reaction_mean_s / maxf(0.001, p.reaction_spread_s) / sqrt(2.0))
	return clampf(red + (1.0 - red) * (0.5 + 0.5 * tanh(gap / spread / 1.25)), 0.01, 0.99)


## The error function, near enough (Abramowitz and Stegun 7.1.26).
static func erf_approx(x: float) -> float:
	var t := 1.0 / (1.0 + 0.3275911 * absf(x))
	var y := 1.0 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * exp(-x * x)
	return y if x >= 0.0 else -y


## What each breakdown costs on a quarter mile, in seconds; the others end the run.
const COSTS_S := {Trouble.TYRE: 0.6, Trouble.STUCK: 2.5, Trouble.TURBO: 1.3, Trouble.PLUG: 0.5, Trouble.NO_START: 0.0, Trouble.CLUTCH: 0.4}


## One run against somebody: by the odds, unless something breaks on either car.
func _wins(id: String, finish: float) -> bool:
	runs_raced += 1
	var start := _dice.randfn(who.react, who.spread)
	if start > 0.0:  # the game measures your starts (Session.record_race)
		RivalMemory.note_start(c, start)
	if Mishap.share() <= 0.0 or runs_raced <= Mishap.QUIET_RACES:
		return _dice.randf() < _chance(id, finish)
	var kind := _breakdown(finish)
	if kind != Trouble.NONE:
		mishaps[Mishap.KEYS[kind]] = int(mishaps.get(Mishap.KEYS[kind], 0)) + 1
		var odds := _chance(id, finish, float(COSTS_S.get(kind, INF))) if COSTS_S.has(kind) else 0.0
		Mishap.mark(build, kind, _dice)
		return _dice.randf() < odds
	if Mishap.refusal(build) != "":
		return false
	if _dice.randf() < Mishap.RIVAL_CHANCE * 0.6 * Mishap.share():  # most of theirs cost them the race
		return true
	return _dice.randf() < _chance(id, finish)


## The dice for the own car, as before a real run.
func _breakdown(finish: float) -> int:
	var s := build.to_spec()
	Mishap.roll(s, Mishap.risk(build, s), finish, _dice, Mishap.share())
	return int(s.mishap) if s.mishap_strength >= 1.0 or not int(s.mishap) in [Trouble.TYRE, Trouble.ENGINE] else Trouble.NONE  # it neither overheats its tyres nor sits on the limiter


static var _rivals := {}


## What a driver runs, with `power` on their car (RivalMemory's dyno).
static func rival_et(p: AiProfile, finish: float, power := 1.0) -> float:
	var key := "%s %.0f %.4f" % [p.id, finish, power]
	if not _rivals.has(key):
		var b := p.build()
		b.power_tweak *= power
		_rivals[key] = AiDriver.typical_et(p, b.to_spec(), finish)
	return _rivals[key]


func _race(kind: String, v: Venue, id: String, stake := {}) -> void:
	var before := c.money
	if c.start_night(kind, v.id, id, stake) != "":
		if not c.pending_raid.is_empty():
			_end()
			_book("police", before)
		return
	_run_night(kind, v, id, stake, before)


## The races of a night that has started. `before`: the money before anything was paid in.
func _run_night(kind: String, v: Venue, id: String, stake: Dictionary, before: int) -> void:
	events_raced += 1
	nights_raced += int(c.races_tonight == 0)
	var bet := int(stake.get("amount", 0))
	_book("entries", before - bet)
	if bet > 0:
		books["bets"] = int(books.get("bets", 0)) - bet
	var runs := 1
	var won := true
	var place := 1
	var field := 2
	if kind == "heads_up" and Career.is_ladder(v.id):
		var mine := 0
		var theirs := 0
		while mine < 2 and theirs < 2:
			if _wins(id, v.finish_m):
				mine += 1
			else:
				theirs += 1
		runs = mine + theirs
		won = mine == 2
		place = 1 if won else 2
	elif kind == "wide":
		field = 8
		place = _wide_place(v, _dice)
		won = place == 1
	elif kind in ["bracket", "main_event", "dial_in"]:
		field = 8
		runs = 0
		var rivals: Array = _drivers(v.region).duplicate()
		for r in 3:
			runs += 1
			var p: AiProfile = rivals[_dice.randi_range(0, rivals.size() - 1)] if r < 2 else rivals[-1]
			var cls := str(c.night.get("cls", ""))
			var beat: bool = _dial_wins(p) if kind == "dial_in" else (_class_wins(cls, v, rivals.find(p), rivals.size()) if cls != "" else _wins(p.id, v.finish_m))
			if not beat:
				won = false
				place = [5, 3, 2][r]
				break
	else:
		won = _wins(id, v.finish_m)
		place = 1 if won else 2
	var spec := build.to_spec()
	var pass_log: Dictionary = Tuner.pass_of(spec, v.finish_m, nos_from, 0.0, true)
	for r in runs:
		FaultModel.after_run(build, pass_log.log, _dice)
	_note_race(kind, v, id, won, place, field)
	var paid := c.money - before
	var mid := c.money
	var bills := c.bills_due() if c.day % 7 == 0 else 0
	var today := c.day
	var rank := c.world.left_in(v.region).size() if v.region != "finals" else 0
	var back := roundi(bet * (1.0 + float(stake.get("odds", 0.0)))) if won else 0
	if kind != "bracket":
		series["won" if won else "lost"] += 1
		series.help += RivalMemory.assist_s(c)
	c.finish_night(place, field, runs if won else 0, false, "", c.deals.map(func(d): return d.name), c.races_tonight + 1 < events)
	if c.day == today:  # the night goes on: the bills come when it ends (_end)
		bills = 0
	_book("prizes on the ladder" if v.legal else "prizes on the street", mid - bills + back)
	books["bets"] = int(books.get("bets", 0)) + back
	books["bills and interest"] = int(books.get("bills and interest", 0)) - bills
	_tally("%s%s" % [kind + (" first win" if kind in ["heads_up", "friendly"] and won and v.region != "finals" and c.world.left_in(v.region).size() < rank else ""),
		" for a car" if stake.get("type") == "pink" else (" with a bet" if bet > 0 and kind != "grudge" else "")], won, paid + c.money - mid + bills)
	if diary:
		note("%s %s at %s%s: place %d, %+d" % [kind, id, v.id, " for " + str(stake.get("amount", "the car")) if not stake.is_empty() else "", place, c.money - before + bills])
	if stake.get("type") == "pink":
		_settle_pink(won, AiProfile.get_profile(id))
	if c.world.won:
		note("WINS THE FINALS")
	elif v.region != "finals" and c.world.left_in(v.region).size() < rank:
		note("%d left in %s" % [c.world.left_in(v.region).size(), v.region])


## Tells the challenges and the statistics about it, as a driven race would.
func _note_race(kind: String, v: Venue, id: String, won: bool, place: int, field: int) -> void:
	c.records.add_race({"day": c.day, "venue": v.id, "kind": kind, "rival": id, "won": won, "place": place, "of": field, "et": best_et(v.finish_m), "rt": 0.4 + who.react, "mph": 100.0,
		"finish": v.finish_m, "car": build.model.id, "pay": 0})
	var before := c.money
	var p := AiProfile.get_profile(id)
	Challenges.race(c, {"won": won, "event_won": won, "kind": kind, "street": not v.legal, "rival_skill": p.skill if p != null else 0, "finished": true, "red_light": false, "reaction": 0.4 + who.react,
		"used_nos": build.parts.has("nos"), "shifts": 3, "perfect": float(who.shift) < 60.0, "km": build.km, "origin": build.origin, "category": build.model.category})
	_book("challenges", before)


func _settle_pink(won: bool, p: AiProfile) -> void:
	if won:
		c.take_rival_car(p)
		return
	var next := c.lose_car(p, build.model.display_name)
	if not next.is_empty():
		Session._drive(next)
		build = Session.build
		_tuned = ""


## Where they come in of eight cars that all leave at once.
func _wide_place(v: Venue, dice: RandomNumberGenerator) -> int:
	var mine := best_et(v.finish_m) + float(who.shift) * 0.0001 + dice.randfn(who.react, sqrt(pow(who.spread, 2.0) + 0.0008))
	var place := 1
	for p in _drivers(v.region).slice(-7):
		place += int(rival_et(p, v.finish_m) + dice.randfn(p.reaction_mean_s, sqrt(pow(p.reaction_spread_s, 2.0) + 0.0008)) < mine)
	return place


## A class night: the rival drives a car that runs the time of their place in the class.
func class_chance(cls: String, v: Venue, i: int, n: int) -> float:
	var p: AiProfile = _drivers(v.region)[i]
	var gap: float = ClassNights.time_of(cls, v.region, i, n) + p.reaction_mean_s - best_et(v.finish_m) - who.react - float(who.shift) * 0.0001
	return clampf(0.5 + 0.5 * tanh(gap / sqrt(pow(p.reaction_spread_s, 2.0) + pow(who.spread, 2.0) + 0.0016) / 1.25), 0.01, 0.99)


func _class_wins(cls: String, v: Venue, i: int, n: int) -> bool:
	runs_raced += 1
	return _dice.randf() < class_chance(cls, v, i, n)


## A handicap race: both cars are as quick as they say, so the hands decide.
func _dial_chance(p: AiProfile) -> float:
	return clampf(0.5 + 0.5 * tanh((p.reaction_mean_s - who.react) / sqrt(pow(p.reaction_spread_s, 2.0) + pow(who.spread, 2.0) + 0.0016) / 1.25), 0.05, 0.95)


func _dial_wins(p: AiProfile) -> bool:
	runs_raced += 1
	return _dice.randf() < _dial_chance(p)


## The longest time without moving up, in days.
func longest_wait() -> int:
	var most := 0
	var last := 1
	for e in log:
		most = maxi(most, int(e.day) - last)
		last = int(e.day)
	return most


## How the one-against-one nights went: {"nights", "won" (share), "help" (mean catch-up, s), "rt" (measured reaction),
## "dyno" (rivals who went to the dyno), "practice" (the most practice of anybody, s)}.
func report() -> Dictionary:
	var n: int = series.won + series.lost
	var dynos := 0
	var most := 0.0
	for id in c.rivals:
		dynos += int(int(c.rivals[id].dyno) > 0)
		most = maxf(most, float(c.rivals[id].practice))
	return {"nights": n, "won": snappedf(series.won / maxf(1.0, n), 0.01), "help": snappedf(series.help / maxf(1.0, n), 0.001),
		"rt": snappedf(RivalMemory.your_reaction(c), 0.001), "dyno": dynos, "practice": snappedf(most, 0.001)}
