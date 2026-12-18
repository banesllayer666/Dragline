class_name GreedyCampaign
extends Campaign
## The same hands as any other player of Campaign, but a head for money: borrows what the bank gives, puts money or the car on
## every race that looks safe, goes where a night pays best, and changes cars as soon as another one is quicker for the money.
## Shows what the game pays for when nobody plays for fun. Takes everything from the game's own rules, so it finds the next best
## thing when one of them changes.

## What it does; take one away to see what it was worth.
var ways := {"loans": true, "bets": true, "pinks": true, "brackets": true, "cars": true, "grudges": true, "staff": true}
## What a win over somebody new is worth to it besides the money, at the prizes of the first region.
var hurry := 900.0
## Reached with less than this over the bills nothing is bought or bet.
const KEEP := 400

var _guess := RandomNumberGenerator.new()
## Stock times of every car new from the dealer, by id.
static var _showroom := {}


func _init(kind := "decent", difficulty := "normal", seed := 1) -> void:
	super(kind, difficulty, seed)
	_guess.seed = seed


func keep() -> int:
	return KEEP + c.bills_due()


# --- the morning -----------------------------------------------------------------------------------

func _morning() -> void:
	if ways.staff and not c.staff.has("apprentice") and c.day > 3 and c.days_to_bills() > 4:
		c.hire_staff("apprentice")
	_sell_spare()
	super()
	if c.loan > 0 and c.money > c.loan + keep() + 3000:
		c.repay(c.loan)


## Money for a purchase: its own, and the bank's when that isn't enough.
func _raise(price: int) -> bool:
	var short := price + keep() - c.money
	if short > 0 and ways.loans:
		var steps := ceili(short / float(Career.LOAN_STEP)) * Career.LOAN_STEP
		if c.loan + steps <= c.loan_limit():
			c.borrow(steps)
	return c.money >= price + keep()


func _in_reach() -> int:
	return c.money - keep() + (maxi(0, c.loan_limit() - c.loan) / Career.LOAN_STEP * Career.LOAN_STEP if ways.loans else 0)


## A car or a part: what makes it quicker for less. It waits for a car that is nearly in reach.
func _shop() -> void:
	if c.hours_left <= 0.0 or c.carry_hours > 0.0:
		return
	for i in 5:
		var before := c.money - c.loan
		var brace := _brace()
		var part := {"part": brace, "rate": 9.9} if brace != null else _best_part()
		var car := _best_car() if ways.cars and brace == null else {}
		if not car.is_empty() and float(car.rate) > float(part.get("rate", 0.0)):
			if _in_reach() >= int(car.price) and _raise(int(car.price)) and _buy_car(car):
				books["cars"] = int(books.get("cars", 0)) + c.money - c.loan - before
				continue
			if int(car.price) - _in_reach() < 6.0 * _nightly():
				return  # nearly there
		if part.is_empty() or c.hours_left <= 0.0 or not _raise(int(part.part.price)):
			return
		if float(part.get("tool", 0)) > 0 and _raise(int(part.part.price) + int(part.tool)):
			c.spend(int(part.tool), "Bought a tool")
			c.tools.append(part.part.required_tool)
		_buy_part(part.part, keep())
		books["parts and tools"] = int(books.get("parts and tools", 0)) + c.money - c.loan - before
		if c.carry_hours > 0.0:
			return


## What a night brings, lately and at least.
func _nightly() -> float:
	var sum := 0
	for t in by_kind.values():
		sum += maxi(0, int(t[2]))
	return maxf(800.0 * Career.venue_mult(WorldData.legal_venue(c.world.region).id), sum / maxf(8.0, c.day))


## The bar or the cage the strip asks for, or what keeps the body straight; null when it needs nothing.
func _brace() -> Part:
	var p := next_part()
	return p if p != null and p.slot == "frame" else null


## Of the next parts on the list the one that is quicker for its money, the nights it costs in the garage counted too:
## {"part", "rate" (seconds for $1,000), "tool" (its price, when it pays to buy it)}, or {}.
func _best_part() -> Dictionary:
	var out := {}
	var seen := 0
	for id in SHOPPING:
		var p := PartCatalog.equivalent(PartCatalog.get_part(id), build.model)
		if p == null or p.price == 0 or seen >= 8:
			continue
		var now: Part = build.parts.get(p.slot)
		if now != null and (now.price >= p.price or now.id == p.id):
			continue
		seen += 1
		if p.price > _in_reach():
			continue
		var tool := int(Career.TOOLS.get(p.required_tool, 0)) if p.required_tool != "" and not c.has_tool(p.required_tool) else 0
		var lost := ceilf(maxf(0.0, c.fit_hours(p) - c.hours_left) / c.day_hours()) * _nightly()
		var with := ceilf(maxf(0.0, p.install_hours - c.hours_left) / c.day_hours()) * _nightly() + tool * 0.5
		if tool > 0 and (with > lost or p.price + tool > _in_reach()):
			tool = 0
		var rate := maxf(0.01, best_et() - _with_part(p)) / (p.price + (with if tool > 0 else lost)) * 1000.0
		if out.is_empty() or rate > float(out.rate):
			out = {"part": p, "rate": rate, "tool": tool}
	return out


func _with_part(p: Part) -> float:
	var key := "with %s %s" % [p.id, _key()]
	if not my_et.has(key):
		var b := CarSave.twin(build)
		b.install(p)
		b.replace_part(p.slot)
		if p.slot == "power_adder":
			b.tune.boost_psi = float(p.effects.boost_max_psi) * 0.8
		b.apply_clamp()
		my_et[key] = Tuner.pass_of(b.to_spec(), Timeslip.QUARTER_M, nos_from).et
	return my_et[key]


static func stock_et(m: CarModel) -> float:
	if not _showroom.has(m.id):
		_showroom[m.id] = Tuner.pass_of(CarBuild.brand_new(m).to_spec()).et
	return _showroom[m.id]


## The car that makes it quicker for the least money: {"rate", "price", "new" (id) or "offer" (place in the list)}, or {}.
func _best_car() -> Dictionary:
	var mine := best_et()
	var old := Career.car_sell_price(build)
	var out := {}
	var all := []
	for m in CarCatalog.all():
		if not m.secret:
			all.append({"price": Career.new_car_price(m), "new": m.id, "et": stock_et(m)})
	for i in c.car_offers.size():
		var o: Dictionary = c.car_offers[i]
		if o.kind == "classified":
			all.append({"price": int(o.price), "offer": i, "et": stock_et(CarCatalog.get_model(o.car.model)) + 0.12})
	for x in all:
		if mine - float(x.et) < 0.3:
			continue
		x["rate"] = (mine - float(x.et)) / maxf(500.0, int(x.price) - old) * 1000.0
		if int(x.price) < _in_reach() + 10.0 * _nightly() and (out.is_empty() or float(x.rate) > float(out.rate)):
			out = x
	return out


func _buy_car(x: Dictionary) -> bool:
	if not c.has_free_bay():
		if c.cars.is_empty() or Session.sell_car(c.cars.size() - 1) != "":
			return false
	if (Session.buy_new_car(x.new) if x.has("new") else Session.buy_car(int(x.offer))) != "":
		return false
	note("buys a " + str(c.cars[-1].model))
	_drive(c.cars.size() - 1)
	if not (ways.pinks and c.cars.size() == 1 and Career.car_sell_price(CarSave.parse(c.cars[0])) < 3000):  # an old one to have two
		Session.sell_car(c.cars.size() - 1)
	return true


func _drive(i: int) -> void:
	Session.drive_car(i)
	build = Session.build
	_tuned = ""
	nos_from = 1


## Cars it won: the quicker one is driven, the rest is money. One cheap one stays, so that people race for cars.
func _sell_spare() -> void:
	var before := c.money
	for i in range(c.cars.size() - 1, -1, -1):
		var b := CarSave.parse(c.cars[i])
		if ways.cars and _spare_et(b) < best_et() - 0.05 and Under.strip_refusal(b) == "":
			_drive(i)
			note("drives the " + build.model.id)
	while c.cars.size() > (1 if ways.pinks else 0):
		var dear := 0
		for i in c.cars.size():
			if Career.car_sell_price(CarSave.parse(c.cars[i])) > Career.car_sell_price(CarSave.parse(c.cars[dear])):
				dear = i
		if Session.sell_car(dear) != "":
			break
	if ways.pinks and c.cars.size() == 1 and not c.has_free_bay() and c.money > int(Career.TOOLS.bay_3) + keep():
		c.spend(int(Career.TOOLS.bay_3), "Bought a bay")
		c.tools.append("bay_3")
	_book("cars", before)


func _spare_et(b: CarBuild) -> float:
	var key := "spare " + str(hash([b.model.id, b.parts.values().map(func(p): return p.id), b.wear.values().map(func(w): return int(w / 10.0))]))
	if not my_et.has(key):
		my_et[key] = Tuner.pass_of(b.to_spec(), Timeslip.QUARTER_M, 1).et
	return my_et[key]


# --- the evening -----------------------------------------------------------------------------------

## Looks at every race there is tonight and takes the one that is worth most.
func _evening() -> void:
	if c.impounded() or (c.carry_hours > 0.0 and build.apart) or not c.pending_raid.is_empty() or Mishap.refusal(build) != "":
		if diary:
			note("no race: %s" % ("impounded" if c.impounded() else ("in pieces, %.0f h" % c.carry_hours if c.carry_hours > 0.0 else Mishap.refusal(build))))
		_end()
		return
	var region := c.world.region
	c.wait_until("night")
	if region == "finals":
		if c.conditions.wet:
			_end()
		else:
			_race("bracket", WorldData.legal_venue(region), "")
		return
	if c.world.left_in(region).is_empty() and _moves_on():
		return
	var best := {"worth": 1.0}
	var all := _offers(region)
	for x in all:
		if float(x.worth) > float(best.worth):
			best = x
	var day := c.day
	if diary and not best.has("kind"):
		all.sort_custom(func(a, b): return float(a.worth) > float(b.worth))
		note("no race worth it: %s" % [all.slice(0, 3).map(func(x): return "%s %s %d" % [x.kind, x.get("id", ""), roundi(x.worth)])])
	if best.has("kind"):
		match best.kind:
			"qualifying":
				_qualify(best.v)
			"grudge":
				_grudge(best)
			_:
				_race(best.kind, best.v, best.get("id", ""), best.get("stake", {}))
	if c.day == day:
		_end()


func _moves_on() -> bool:
	var region := c.world.region
	var next: String = WorldState.ORDER[WorldState.ORDER.find(region) + 1]
	if c.money <= 300 * WorldData.region(next).number + 300:
		return false
	note("beat everyone in " + region)
	c.travel(next)
	note("arrives in " + next)
	return true


## What a run costs in parts, by what it paid so far.
func _run_cost() -> float:
	return clampf(-float(books.get("repairs", 0)) / maxf(20.0, runs_raced), 10.0, 400.0)


## Somebody new who can be beaten tonight is worth this much more than the money.
func _hurry(v: Venue, p: float) -> float:
	return p * hurry * Career.venue_mult(v.id) * (3.0 if p > 0.6 else 1.0)


## Every race of tonight: {"kind", "v", "id", "stake", "worth"}.
func _offers(region: String) -> Array:
	var out := []
	var strip := WorldData.legal_venue(region)
	var wet: bool = c.conditions.wet
	var mult := Career.venue_mult(strip.id)
	if not wet and Under.strip_refusal(build) == "":
		var knock := _field_odds(strip, false)
		if c.main_event_refusal(strip.id) == "":
			out.append({"kind": "main_event", "v": strip, "worth": _cup_worth("main_event", strip, knock)})
		elif c.qualifying_refusal(strip.id) == "" and ways.brackets:
			out.append({"kind": "qualifying", "v": strip, "worth": (_cup_worth("main_event", strip, knock) - RaceTerms.entry("qualifying", strip)) / 2.0})
		var cls := ClassNights.tonight(c, strip)
		if ways.brackets and cls == "":
			out.append({"kind": "bracket", "v": strip, "worth": _cup_worth("bracket", strip, knock)})
		elif cls != "" and ClassNights.fits(cls, build):
			var n := _drivers(region).size()
			var odds := range(n).map(func(i): return class_chance(cls, strip, i, n))
			var mean := 0.0
			for o in odds:
				mean += o / n
			out.append({"kind": "bracket", "v": strip, "worth": _cup_worth("bracket", strip, [mean, odds[-1]])})
		if ways.brackets:
			out.append({"kind": "dial_in", "v": strip, "worth": _cup_worth("dial_in", strip, _field_odds(strip, true))})
	for v in WorldData.venues_in(region):
		if not c.world.is_open(v.id) or (v.legal and (wet or Under.strip_refusal(build) != "")) or c.world.heat_at(v.id) > 75.0:
			continue
		var safe := 1.0 if v.legal else 1.0 - c.world.heat_at(v.id) / 200.0
		var police := (1.0 - safe) * Career.RAID_FINE * WorldData.region(region).number
		for id in c.world.present_at(v.id):
			if c.contract(id).is_empty():
				var x := _duel(v, id)
				x.worth = float(x.worth) * safe - police
				out.append(x)
		if not v.legal:
			out.append({"kind": "wide", "v": v, "worth": _wide_worth(v) * safe - police})
	if ways.grudges and GrudgeNight.is_tonight(c):
		out.append_array(_grudges(mult))
	return out


func _field_odds(v: Venue, dial: bool) -> Array:
	var list := _drivers(v.region).map(func(p): return _dial_chance(p) if dial else _chance(p.id, v.finish_m))
	var mean := 0.0
	for p in list:
		mean += p / list.size()
	return [mean, list[-1]]


## A bracket: two rounds against anybody and the last against the best of them.
func _cup_worth(kind: String, v: Venue, odds: Array) -> float:
	var two: float = odds[0] * odds[0]
	var out := two * float(odds[1]) * RaceTerms.prize(c, kind, v, 1) + two * (1.0 - float(odds[1])) * RaceTerms.prize(c, kind, v, 2) + float(odds[0]) * (1.0 - float(odds[0])) * RaceTerms.prize(c, kind, v, 3)
	return out - RaceTerms.entry(kind, v) - 2.4 * _run_cost()


func _wide_worth(v: Venue) -> float:
	var sum := 0.0
	for i in 40:
		sum += RaceTerms.prize(c, "wide", v, _wide_place(v, _guess)) / 40.0
	return sum - RaceTerms.entry("wide", v) - _run_cost()


## One against one, with what is best to put on it.
func _duel(v: Venue, id: String) -> Dictionary:
	var kind := RaceTerms.kind_against(c, v, id)
	var series := kind == "heads_up" and Career.is_ladder(v.id)
	var one := _chance(id, v.finish_m)
	var p := one * one * (3.0 - 2.0 * one) if series else one
	var driver := AiProfile.get_profile(id)
	var win := p * RaceTerms.prize(c, kind, v, 1, id) - RaceTerms.entry(kind, v) - (2.4 if series else 1.0) * _run_cost()
	if not c.world.has_beaten(id):
		win += _hurry(v, p)
	var pot := RaceTerms.pot(c, kind, v, id)
	var out := {"kind": kind, "v": v, "id": id, "stake": {}, "worth": win + (2.0 * p - 1.0) * pot}
	var odds := Career.bet_odds(best_et(v.finish_m) + Career.YOUR_REACTION, rival_et(driver, v.finish_m) + driver.reaction_mean_s)
	if ways.bets:
		for sum in _sums(RaceTerms.bet_limit(driver, Career.venue_mult(v.id)), Career.venue_mult(v.id)):
			var stake := {"type": "bet", "amount": sum, "odds": odds}
			var worth: float = win + p * sum * odds - (1.0 - p) * sum
			if sum <= c.money - RaceTerms.entry(kind, v) - KEEP and worth > float(out.worth) and c.stake_refusal(stake, v.id, driver, build) == "":
				out.stake = stake
				out.worth = worth
	if ways.pinks and c.stake_refusal({"type": "pink"}, v.id, driver, build, odds) == "":
		var worth: float = win + p * Career.CAR_SELL_RATE * Career.car_value(driver.own_car()) - (1.0 - p) * Career.car_value(build) * 1.3
		if worth > float(out.worth):
			out.stake = {"type": "pink"}
			out.worth = worth
	return out


## What people put on a race, up to their limit.
static func _sums(limit: int, mult: float) -> Array:
	return Array(GrudgeNight.SUMS).map(func(s): return RaceTerms.bet_sum(s, mult)).filter(func(s): return s <= limit)


func _qualify(v: Venue) -> void:
	var before := c.money
	if c.start_night("qualifying", v.id) != "":
		return
	c.qualify_pass(best_et(v.finish_m) + _dice.randf_range(0.0, 0.05))
	runs_raced += 3
	var spec := build.to_spec()
	var log: Dictionary = Tuner.pass_of(spec, v.finish_m, nos_from, 0.0, true)
	for i in 3:
		FaultModel.after_run(build, log.log, _dice)
	var bills := c.bills_due() if c.day % 7 == 0 else 0
	c.finish_night(1, 1)
	_book("entries", before - bills)
	books["bills and interest"] = int(books.get("bills and interest", 0)) - bills
	_tally("qualifying", not c.meet.is_empty(), c.money - before + bills)


# --- grudge night ------------------------------------------------------------------------------------

## The three people it could beat with the most money on them.
func _grudges(_mult: float) -> Array:
	var v := GrudgeNight.spot(c)
	var out := []
	for id in GrudgeNight.crowd(c).slice(-4):
		var p := AiProfile.get_profile(id)
		var g := GrudgeNight.gap(c, p, build, RaceEvent.ai_entrant(p))
		var sum := mini(GrudgeNight.limit(c, p, build), maxi(0, c.money - KEEP))
		var fits := GrudgeNight.sums(c).filter(func(s): return s <= sum)
		if fits.is_empty():
			continue
		var odds := _grudge_odds(p, g, 0)
		out.append({"kind": "grudge", "v": v, "id": id, "sum": fits[-1], "g": g, "worth": (2.0 * odds - 1.0) * fits[-1] - _run_cost() + (_hurry(v, odds) if not c.world.has_beaten(id) else 0.0)})
	return out


func _grudge_odds(p: AiProfile, g: Dictionary, start: int) -> float:
	var gap: float = -float(g["true"]) + Career.YOUR_REACTION - who.react + GrudgeNight.worth_s(start, g.speed)
	return clampf(0.5 + 0.5 * tanh(gap / sqrt(pow(p.reaction_spread_s, 2.0) + pow(who.spread, 2.0) + 0.0016) / 1.25), 0.01, 0.99)


## Talks until there is a deal, and takes what they want when it still pays.
func _grudge(x: Dictionary) -> void:
	var p := AiProfile.get_profile(x.id)
	var usual := RaceEvent.ai_entrant(p)
	var start := 0
	for i in GrudgeNight.OFFERS:
		var said := GrudgeNight.offer(c, p, build, usual, int(x.sum), false, start)
		var t := GrudgeNight.talk(c, p.id)
		if said.state == "more" and _grudge_odds(p, x.g, int(t.start)) > 0.65:
			GrudgeNight.agree(c, p, build)
		if t.state in ["deal", "no"]:
			break
		start -= 1
	var t := GrudgeNight.talk(c, p.id)
	if t.state != "deal":
		return
	var before := c.money
	if GrudgeNight.start_night(c, p, build) != "":
		if not c.pending_raid.is_empty():
			_end()
			_book("police", before)
		return
	_run_grudge(p, x.g, int(t.start), before)


func _run_grudge(p: AiProfile, g: Dictionary, start: int, before: int) -> void:
	_forced = int(_dice.randf() < _grudge_odds(p, g, start))
	_run_night("grudge", GrudgeNight.spot(c), p.id, c.night.stake, before)
	_forced = -1


## The race was decided before (a head start changes the odds): 1 won, 0 lost, -1 by the cars.
var _forced := -1


func _wins(id: String, finish: float) -> bool:
	var won := super(id, finish)
	return won if _forced < 0 else _forced == 1
