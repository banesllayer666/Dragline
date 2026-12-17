class_name RoadWeekBot
extends RefCounted
## Plays whole Road Weeks by the game's own rules, to see whether a soft and a hard way both make sense. Passes are simulated once a
## day (and again when the car changed), by a decent driver.

## Three kinds of car, each as a sensible owner would bring it: what is fitted, and how worn it is.
const CARS := {
	"mild": {"model": "vortek_stinger_gt", "parts": ["drag_radial", "perf_ignition", "long_runner", "street_cam", "drag_shocks", "roll_bar"], "km": 40000, "wear": 12.0, "region": "sundown"},
	"turbo": {"model": "kanzai_raijin", "parts": ["t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_radial", "drag_shocks", "front_intercooler", "k6_cams_2", "roll_cage"], "km": 70000, "wear": 22.0, "region": "minato"},
	"monster": {"model": "vortek_stinger_gt", "parts": ["t76_turbo", "race_fuel", "forged_54", "race_heads", "roller_cam", "twin_disc", "drag_4spd", "spool_diff", "et_slick", "nos_dual", "drag_shocks", "drag_struts", "roll_cage", "coil_on_plug", "race_cooling"], "km": 60000, "wear": 22.0, "region": "puerto"},
}
const WAYS := {
	"soft": {"pace": "easy", "boost": 0.6, "nos": false, "passes": 2, "helps": true, "kit": ["toolbox", "spares", "water", "rope"]},
	"hard": {"pace": "steady", "boost": 1.0, "nos": true, "passes": 3, "helps": false, "kit": ["toolbox", "spares", "jack"]},
}

## What five ordinary days bring in each region: a decent player's work, races, entries and repairs, without bills and sponsors
## (Campaign, measured on 2026-12-17; the last region from a single night, so it is an estimate).
const ORDINARY := {"sundown": 2830, "minato": 4690, "alpenfeld": 8070, "puerto": 13600, "karsk": 11540, "finals": 14000}

static var _tunes := {}

var c: Career
var b: CarBuild
var way: Dictionary
var _dice := RandomNumberGenerator.new()
var _pass := {}


static func car(kind: String, how: String) -> CarBuild:
	var k: Dictionary = CARS[kind]
	var out := CarBuild.stock(CarCatalog.get_model(k.model))
	for id in k.parts:
		out.install(PartCatalog.equivalent(PartCatalog.get_part(id), out.model))
	out.km = k.km
	for slot in out.parts:
		out.wear[slot] = k.wear
	var key := kind + how
	if not _tunes.has(key):
		out.tune.fuel = Fuel.RACE if how == "hard" and out.parts.has("power_adder") else Fuel.PUMP
		if out.parts.has("power_adder"):
			out.tune.boost_psi = float(out.parts.power_adder.effects.boost_max_psi) * 0.8
		out.apply_clamp()
		var t: Tune = Tuner.best(out, Timeslip.QUARTER_M, null, 1).tune
		if out.parts.has("power_adder"):
			t.boost_psi = minf(t.boost_psi, float(out.parts.power_adder.effects.boost_max_psi)) * float(WAYS[how].boost)
		if how == "soft":
			t.ignition_adv_deg -= 2.0
			t.rev_limiter_rpm -= 300.0
			t.shift_light_rpm -= 300.0
			for i in t.nos_jets_hp.size():
				t.nos_jets_hp[i] = 0.0
			# With less power it wants another launch.
			out.tune = t
			var best := INF
			var launch := t.launch_rpm
			for by in range(-2400, 1300, 300):
				out.tune.launch_rpm = launch + by
				var et := float(Tuner.pass_of(out.to_spec(), Timeslip.QUARTER_M, 0).et)
				if et < best:
					best = et
					t = out.tune.copy()
		_tunes[key] = t
	out.tune = _tunes[key].copy()
	out.apply_clamp()
	return out


## One week; returns {"place" (0 = didn't finish), "days", "pay", "avg", "class"}.
func week(kind: String, how: String, seed: int) -> Dictionary:
	_dice.seed = hash([kind, how, seed])
	way = WAYS[how]
	c = Career.create("normal", seed)
	c.money = 20000
	c.world.unlocked.assign(["harlan", "sundown", "minato", "alpenfeld"])
	c.world.region = CARS[kind].region
	b = car(kind, how)
	Session.career = c
	Session.build = b
	var picks := []
	var room := RoadWeek.boot_kg(b) - RoadWeek.weight(way.kit, [])
	for id in [b.parts.tyres.id, b.parts.clutch.id, b.model.stock_parts.ignition]:  # spares, as many as go in
		if RoadWeek.part_kg(id) <= room:
			room -= RoadWeek.part_kg(id)
			picks.append(c.inventory.size())
			c.inventory.append(Career.make_item(id, 0.0, ""))
	var no := RoadWeek.sign_up(c, b, way.kit, picks)
	if no != "":
		return {"no": no}
	while RoadWeek.is_on(c):
		_day()
	var last: Dictionary = c.road.last
	return {"place": last.place, "days": last.days, "pay": last.pay, "avg": last.avg, "class": last["class"], "why": last.why, "start": RoadWeek.entry(c)}


func _day() -> void:
	RoadWeek.drive(c, b, way.pace)
	while RoadWeek.is_on(c) and not c.road.event.is_empty():
		var can := RoadWeek.choices(c, b).filter(func(x): return RoadWeek.choice_refusal(c, x) == "").map(func(x): return x.id)
		var order := ["give", "pull", "fit", "patch", "water", "favour", "kind", "lorry", "nurse", "home"] if way.helps else ["pass", "fit", "patch", "water", "favour", "kind", "lorry", "nurse", "home"]
		for id in order:
			if can.has(id):
				RoadWeek.answer(c, b, id)
				break
	if not RoadWeek.is_on(c):
		return
	_repair()
	_pass = {}
	var tries := 0
	while RoadWeek.is_on(c) and tries < int(way.passes) and RoadWeek.go_to_line(c, b) == "" and RoadWeek.line_up(c, b) == "":
		tries += 1
		if _pass.is_empty():
			_pass = Tuner.pass_of(c.conditions.apply(b.to_spec()), Timeslip.QUARTER_M, 2 if way.nos else 0, 0.0, true)
		var et := float(_pass.et) + absf(_dice.randfn(0.04, 0.06))
		RoadWeek.note_pass(c, et if float(_pass.et) < 29.0 else 0.0)
		RoadWeek.back(c)
		if FaultModel.after_run(b, _pass.log, _dice) != "":
			_pass = {}
			_repair()
		elif float(_pass.et) >= 29.0:  # broken: a spare, or that was the day
			_repair()
			_pass = {}
	RoadWeek.close_day(c, b)
	if not RoadWeek.is_on(c):
		return
	_repair()
	if c.road.favour != "" and not RoadWeek.favour_part(c, b).is_empty():
		RoadWeek.call_favour(c, b)
		_repair()
	RoadWeek.sleep(c, b)


## What somebody does who looks the car over: faults found, small ones mended, spares fitted where it is worst.
func _repair() -> void:
	for f in b.faults.duplicate():
		f.diagnosed = true
		if RoadWeek.patch(c, b, f.id) == "":
			continue
		_fit(FaultCatalog.get_fault(f.id).slot)
	for slot in b.parts.keys():
		if float(b.wear.get(slot, 0.0)) > 70.0:
			_fit(slot)


func _fit(slot: String) -> void:
	var at := RoadWeek.spare_for(c, b, slot)
	if at >= 0 and float(c.inventory[at].wear) < float(b.wear.get(slot, 0.0)) + 40.0 and c.use_hours(c.fit_hours(PartCatalog.get_part(c.inventory[at].part))):
		RoadWeek._swap_in(c, b, at)


## {"finished", "place", "pay", "days"} over `n` weeks.
static func many(kind: String, how: String, n: int, from := 1) -> Dictionary:
	var bot := RoadWeekBot.new()
	var done := 0
	var places := 0
	var pay := 0
	var days := 0
	var wins := 0
	var ends := {}
	var cls := ""
	var all := []
	for i in n:
		var w := bot.week(kind, how, from + i)
		if w.has("no"):
			return w
		all.append(w)
		cls = w["class"]
		days += int(w.days)
		pay += int(w.pay)
		if int(w.place) > 0:
			done += 1
			places += int(w.place)
			wins += int(w.place == 1)
		else:
			ends[w.why] = int(ends.get(w.why, 0)) + 1
	return {"class": cls, "finished": float(done) / n, "place": float(places) / maxi(1, done), "pay": float(pay) / n, "days": float(days) / n, "wins": float(wins) / n, "ends": ends, "weeks": all}
