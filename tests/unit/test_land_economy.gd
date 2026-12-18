extends GutTest
## The stand and the shop must not print money. These tests play the loops a careful player would, with today's prices:
## buy a car (classified, junkyard, barn, the Undermarket with papers) or a part (junkyard, used, new on a sale day), do it
## up (Repair.price and Repair.hours, a new part for a fault, tyres renewed) and sell it at the stand or the shop at its
## worth or 10 % over, paying the stand's upkeep while it waits. What a loop makes for every hour of work must stay near
## what customer work pays (WORK), and what it makes with no work at all must be nothing.

const DAYS := 25
## Customer work in the first region (the worst paid): about $40 an hour (test_repair HOUR_PAY).
const WORK := 40.0
## A loop may pay this much better than customer work (for the waiting and the risk), never more.
const MARGIN := 1.25
## The asking prices tried at the stand and the shop: at what buyers think it is worth, and 10 % over.
const ASKING := [1.0, 1.1]
static var _seen := {}


# --- doing a car up ------------------------------------------------------------------------------------

## What the stand pays for `b` at `share` of what its buyers think it is worth.
static func _stand(b: CarBuild, share: float) -> float:
	return Land.car_fair(CarSave.to_dict(b, Livery.new())) * share


## The jobs a car could have, in the order a mechanic does them: [kind, slot].
static func _jobs(b: CarBuild) -> Array:
	var out := []
	for f in b.faults:
		var fault := FaultCatalog.get_fault(f.id)
		if f.diagnosed and fault != null:
			out.append(["plugs" if f.id == Mishap.PLUG_FAULT else "renew", fault.slot])
	for slot in Repair.slots_to_repair(b):
		out.append(["repair", slot])
	if b.parts.has("tyres") and float(b.wear.get("tyres", 0.0)) >= Repair.MIN_WEAR:
		out.append(["renew", "tyres"])
	for slot in b.model.stock_parts:
		if not b.parts.has(slot):
			out.append(["fit", slot])
	if b.shell >= 1.0:
		out.append(["weld", ""])
	return out


## Does job `job` on `b`: [money, hours], or [] when there is nothing to do.
static func _do(b: CarBuild, job: Array) -> Array:
	var slot: String = job[1]
	match job[0]:
		"repair":
			var w := float(b.wear.get(slot, 0.0))
			var p: Part = b.parts[slot]
			if not Repair.worn(p, w):
				return []
			var cost := [float(Repair.price(p, b.line_of(slot), w, b.model)), Repair.hours(p, w)]
			Repair.apply(b, slot)
			return cost
		"renew":
			var p: Part = b.parts.get(slot)
			if p == null:
				return []
			var cost := [float(Career.renew_cost(p, b.line_of(slot), b.model)), Repair.labour_hours(p)]
			b.replace_part(slot)
			return cost
		"plugs":
			if not b.has_fault(Mishap.PLUG_FAULT):
				return []
			Mishap.clean_plugs(b)
			return [float(Mishap.PLUGS_PRICE), Mishap.PLUGS_HOURS]
		"fit":
			var stock := PartCatalog.get_part(str(b.model.stock_parts[slot]))
			if stock == null or b.parts.has(slot) or b.install(stock) != "":
				return []
			return [float(Career.stock_slot_cost(b.model, slot)), Repair.labour_hours(stock)]
		"weld":
			var cost := [float(Chassis.mend_price(b)), Chassis.MEND_HOURS]
			b.shell = 0.0
			return cost
	return []


## Does `b` up for `sell` (b -> $): every job that raises the price by more than its money is done. Returns [money, hours,
## the best a single job paid an hour over its money].
static func _do_up(b: CarBuild, sell: Callable) -> Array:
	var money := 0.0
	var hours := 0.0
	var best := -INF
	for job in _jobs(b):
		var keep := CarSave.to_dict(b, Livery.new())
		var before: float = sell.call(b)
		var cost := _do(b, job)
		if cost.is_empty():
			continue
		var gain: float = sell.call(b) - before - float(cost[0])
		if gain <= 0.0:
			var back := CarSave.parse(keep)
			b.parts = back.parts
			b.wear = back.wear
			b.faults = back.faults
			b.lines = back.lines
			b.plugs = back.plugs
			b.shell = back.shell
			continue
		money += float(cost[0])
		hours += float(cost[1])
		best = maxf(best, gain / maxf(0.5, float(cost[1])))
	return [money, hours, best]


## The days a car waits on the stand at that price, and what that share of the stand's upkeep costs.
static func _wait(c: Career, b: CarBuild, price: float) -> Array:
	var chance := Land.car_chance(c, {"car": CarSave.to_dict(b, Livery.new()), "price": roundi(price)})
	var days := minf(1.0 / chance if chance > 0.0 else INF, 365.0)
	return [days, Land.UPKEEP.stand * days / 7.0 / Land.STAND_PLACES]


## A car bought for `paid`, done up (or not) and sold at the stand at `share`: [profit, hours, days, best job $/h].
static func _flip(c: Career, b: CarBuild, paid: float, share: float, work := true, hours := 0.0) -> Array:
	var up := _do_up(b, func(x): return _stand(x, share)) if work else [0.0, 0.0, -INF]
	var price := _stand(b, share)
	var wait := _wait(c, b, price)
	return [price - paid - float(up[0]) - float(wait[1]), float(up[1]) + hours, wait[0], up[2]]


## Sums of a loop: {"n", "profit", "hours", "days", "money", "worst", "job", "what"} (worst: the most one car made over
## MARGIN × WORK for its hours; job: the best a single job paid an hour).
static func _sum() -> Dictionary:
	return {"n": 0, "profit": 0.0, "hours": 0.0, "days": 0.0, "money": 0.0, "worst": -INF, "job": -INF, "what": ""}


static func _add(s: Dictionary, r: Array, paid: float, what: String) -> void:
	s.n += 1
	s.profit += float(r[0])
	s.hours += float(r[1])
	s.days += float(r[2])
	s.money += paid
	s.job = maxf(s.job, float(r[3]))
	var over := float(r[0]) - MARGIN * WORK * float(r[1])
	if over > s.worst:
		s.worst = over
		s.what = what


func _report(name: String, s: Dictionary) -> void:
	var n := maxf(1.0, s.n)
	gut.p("%-32s %3d: $%7.0f each (%5.1f%% of the money), %5.1f h, %5.1f days, $%5.0f an hour; best job $%.0f/h; worst %+.0f (%s)" % [
		name, s.n, s.profit / n, 100.0 * s.profit / maxf(1.0, s.money), s.hours / n, s.days / n, s.profit / maxf(0.5, s.hours), s.job, s.worst, s.what])


## A loop may earn MARGIN × customer work for its hours, and no car or part in it more than that (+$100 for rounding).
func _check(name: String, s: Dictionary) -> void:
	_report(name, s)
	assert_lte(s.profit, MARGIN * WORK * s.hours + 1.0, name + ": pays better than customer work")
	assert_lte(s.worst, 100.0, name + ": one pays better than customer work: " + s.what)


# --- cars ----------------------------------------------------------------------------------------------

## Every car of the catalogue as the market sells it, from a $3k car to a supercar: [{"b", "price", "what"}].
## `kind`: "junkyard" or "classified" (worn as the market rolls them, with the faults an inspection finds), at the least
## the market ever asks (its worth, less the inspection's rebate).
func _catalogue(kind: String) -> Array:
	if _seen.has(kind):
		return _seen[kind]
	var c := Career.create("normal", 77)
	var out := []
	for m in CarCatalog.all():
		for i in 2:
			var b := CarBuild.stock(m)
			if kind == "junkyard":
				c._roll_condition(b, 55.0, 90.0, c.rng.randi_range(1, 3))
			else:
				c._roll_condition(b, 10.0, 45.0, 1 if c.rng.randf() < Career.CLASSIFIED_FAULT_CHANCE else 0)
			b.origin = kind
			b.km = c.rng.randi_range(Career.OFFER_KM[kind][0] / 100, Career.OFFER_KM[kind][1] / 100) * 100
			c.car_offers = [{"kind": kind, "price": Career.car_value(b), "car": CarSave.to_dict(b, Livery.new())}]
			c.hours_left = 10.0
			c.money = 1000000
			c.inspect_offer(0)
			out.append({"b": CarSave.parse(c.car_offers[0].car), "price": float(c.car_offers[0].price), "what": "%s %s $%d" % [kind, m.id, m.price]})
	_seen[kind] = out
	return out


func test_market_cars_done_up_and_sold_at_the_stand():
	var c := Career.create("normal", 1)
	for kind in ["classified", "junkyard"]:
		for share in ASKING:
			var s := _sum()
			for o in _catalogue(kind):
				var b := CarSave.twin(o.b)
				_add(s, _flip(c, b, o.price + Career.INSPECT_COST, share, true, Career.INSPECT_HOURS), o.price, o.what)
			_check("%s, done up, at %d%%" % [kind, share * 100], s)


func test_market_cars_put_straight_on_the_stand_lose():
	var c := Career.create("normal", 1)
	for kind in ["classified", "junkyard"]:
		var s := _sum()
		for o in _catalogue(kind):
			_add(s, _flip(c, CarSave.twin(o.b), o.price, ASKING[-1], false), o.price, o.what)
		_report("%s, as bought, at %d%%" % [kind, ASKING[-1] * 100], s)
		assert_lte(s.worst, 0.0, kind + ": no money without work: " + s.what)


## The market as it rolls over many mornings (cheap cars are common), inspected and bought at the asking price.
func test_the_market_as_it_comes():
	for share in ASKING:
		var s := _sum()
		for k in DAYS:
			var c := Career.create("normal", 900 + k)
			for i in c.car_offers.size():
				c.hours_left = 10.0
				c.money = 1000000
				c.inspect_offer(i)
				var o: Dictionary = c.car_offers[i]
				var b := CarSave.parse(o.car)
				_add(s, _flip(c, b, float(o.price) + Career.INSPECT_COST, share, true, Career.INSPECT_HOURS), float(o.price), "%s %s" % [o.kind, b.model.id])
		_check("market as it comes, at %d%%" % [share * 100], s)


func test_barn_finds_done_up_and_sold_at_the_stand():
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var c := Career.create("normal", 1)
	for share in ASKING:
		var s := _sum()
		for m in CarCatalog.all():
			for i in 2:
				var b := CarBuild.stock(m)
				b.km = dice.randi_range(90, 220) * 1000
				b.origin = "junkyard"
				for slot in b.parts:
					b.wear[slot] = float(dice.randi_range(45, 85))
				var price := float(DayEvents.barn_price(b))
				assert_lt(price, float(Career.car_value(b)), m.id + ": still cheaper than the market")
				_add(s, _flip(c, b, price + 100.0, share, true, 2.0), price, "barn %s $%d" % [m.id, m.price])
		_check("barn finds, done up, at %d%%" % [share * 100], s)


## Your starter (or any car you have), repaired before it goes on the stand: what the repairs add, for their hours.
func test_your_own_car_repaired_for_the_stand():
	for share in ASKING:
		var s := _sum()
		for st in Starters.ALL:
			var b := Starters.build(st.id)
			var as_is := _stand(b, share)
			var up := _do_up(b, func(x): return _stand(x, share))
			_add(s, [_stand(b, share) - as_is - float(up[0]), up[1], 0.0, up[2]], as_is, st.id)
		_check("your starter repaired, at %d%%" % [share * 100], s)


## A car without papers from the Undermarket, papers bought, sold at the stand.
func test_hot_cars_with_papers_make_nothing_at_the_stand():
	var c := Career.create("normal", 1)
	c.world.found_under = true
	for share in ASKING:
		var s := _sum()
		for day in 30:
			c.day = 1 + day
			for o in Under.cars(c):
				var b := CarSave.parse(o.car)
				var paid := float(o.price) + Under.papers_fee(b)
				c.money = 1000000
				assert_eq(Under.make_papers(c, b), "")
				_add(s, _flip(c, b, paid, share, true), paid, "hot %s" % b.model.id)
		_check("hot cars with papers, at %d%%" % [share * 100], s)


## Racing a car to a name and selling it: what its wins add, against what it cost (beyond the purses it won).
func test_a_famous_car_sells_for_little_more():
	var worst := -INF
	for m in CarCatalog.all():
		var b := CarBuild.stock(m)
		b.km = 60000
		var paid := float(Career.car_value(b))
		for i in 18:  # two nights of three brackets, every race against a quicker car
			CarWins.add(b, CarWins.fame_for(1.0, 2.0))
		for slot in b.parts:
			b.wear[slot] = 15.0  # it has raced
		var bonus := float(CarWins.bonus(b))
		assert_lte(bonus, float(Career.car_value(b)) * 0.15 + 10.0, m.id + ": wins add a modest share")
		for share in ASKING:
			var up := _do_up(b, func(x): return _stand(x, share))
			var gain := _stand(b, share) - paid - float(up[0])
			worst = maxf(worst, gain / paid)
	gut.p("a famous car sold at the stand: at best %+.1f%% of what it cost" % [worst * 100])
	assert_lt(worst, 0.05, "fame is no money printer")


func test_the_stand_beats_the_dealer():
	var car := CarSave.to_dict(CarBuild.stock(load(Career.STOCK_MODEL)), Livery.new())
	assert_gt(Land.car_fair(car), Career.car_sell_price(CarSave.parse(car)) * 1.3, "a car sold at the stand brings a third more than the dealer pays")
	var item := Career.make_item("open_zoomies", 40.0, "")
	assert_gt(Land.part_fair(item), Career.sell_value(item) * 1.4, "a part at the shop brings more than the dealer pays")


# --- parts ---------------------------------------------------------------------------------------------

## Every junkyard and used part the market offers over many mornings.
func _market(kind: String) -> Array:
	if _seen.has(kind):
		return _seen[kind]
	var out := []
	for k in DAYS:
		var c := Career.create("normal", 500 + k)
		for o in (c.junk_offers if kind == "junk" else c.used_offers):
			out.append(o)
	_seen[kind] = out
	return out


## What a part fetches at the shop at `share` of what buyers think it is worth, and the days it waits there on average.
static func _sale(item: Dictionary, share: float) -> Array:
	var c := Career.create("normal", 1)
	var price := roundi(Land.part_fair(item) * share)
	var chance := Land.part_chance(c, {"part": item.part, "wear": item.wear, "fault": item.fault, "line": item.get("line", "standard"), "price": price})
	return [price, 1.0 / chance if chance > 0.0 else INF]


## Buy, then "bench" (rebuilt in the shop), "workshop" (fitted to your car, repaired, taken off again) or "" (as found),
## and sell at the shop.
func _flip_parts(kind: String, how: String, share: float) -> Dictionary:
	var s := _sum()
	for o in _market(kind):
		var item: Dictionary = Career.clean_item(o)
		var p := PartCatalog.get_part(item.part)
		var cost := float(o.price)
		var hours := 0.0
		if how == "bench":
			if not Repair.can_repair(p):
				continue  # the bench won't take it
			var r: Array = Land.rebuild_cost(item)
			cost += float(r[0])
			hours += float(r[1])
			item.wear = minf(float(item.wear), Land.REBUILT_WEAR)
			item.fault = ""
			item.erase("also")
		elif how == "workshop":
			if not Repair.worn(p, float(item.wear)):
				continue
			cost += Repair.price(p, item.get("line"), float(item.wear))
			hours += Repair.hours(p, float(item.wear)) + Repair.labour_hours(p) * 1.5  # on, and off again (half)
			item.wear = Repair.after(float(item.wear))
		var sale := _sale(item, share)
		var days := minf(float(sale[1]), 365.0)
		cost += Land.UPKEEP.shop * days / 7.0 / Land.SHELVES
		_add(s, [float(sale[0]) - cost, hours, days, -INF], float(o.price), "%s %s %s %.0f%%" % [kind, item.get("line", "standard"), p.id, float(o.wear)])
	return s


func test_junk_parts_done_up_and_sold_pay_about_a_wage():
	for how in ["bench", "workshop"]:
		for share in ASKING:
			var s := _flip_parts("junk", how, share)
			_check("junk parts, %s, at %d%%" % [how, share * 100], s)
			assert_lt(s.profit / maxf(1.0, s.money), 0.5, "and no gold mine")


func test_junk_as_found_or_used_parts_make_nothing():
	for kind in ["junk", "used"]:
		var s := _flip_parts(kind, "", ASKING[0])
		_report("%s, as found, at its worth" % kind, s)
		assert_lt(s.profit, 0.0, kind + " bought and put straight on a shelf loses")
	var used := _flip_parts("used", "bench", ASKING[0])
	_report("used, rebuilt, at its worth", used)
	assert_lt(used.profit, 0.0, "used parts already cost what they are worth")


## New parts at their cheapest (a supplier's sale day, ordered on the computer) never sell on at a profit.
func test_new_parts_cannot_be_sold_on_at_a_profit():
	for p in PartCatalog.all():
		if p.price <= 0:
			continue
		for line in PartLine.ORDER:
			var cheapest := PartLine.price(p, line) * Career.SALE_RATE * Career.ORDER_RATE
			var dearest := Land.part_fair(Career.make_item(p.id, 0.0, "", line)) * Land.PART_TOP  # nobody buys above this
			assert_lt(dearest, cheapest, "%s %s" % [p.id, line])


## For the notes: what a worn car is worth now (put right at the workshop's prices and HOUR_PAY) against the old
## condition formula (35 % + 65 % of what is left), and what junk parts cost.
func test_report():
	gut.p("model                    price |   worth at 30 / 60 / 90 % wear (old formula)")
	for id in ["kanzai_mame", "vortek_stinger_gt", "brennwald_stark", "ashdown_meteor", "corvara_zenit"]:
		var m := CarCatalog.get_model(id)
		var cells := []
		var last := Career.car_value(CarBuild.stock(m))
		for w in [30.0, 60.0, 90.0]:
			var b := CarBuild.stock(m)
			for slot in b.parts:
				b.wear[slot] = w
			cells.append("%3.0f%% (%3.0f%%)" % [100.0 * Career.car_value(b) / m.price, 100.0 * (0.35 + 0.65 * (1.0 - w / 100.0))])
			assert_lte(Career.car_value(b), last, "%s: more wear, less worth" % id)
			last = Career.car_value(b)
		gut.p("%-22s %7d | %s" % [id, m.price, " / ".join(cells)])
	var share := 0.0
	var floored := 0
	var offers := _market("junk")
	for o in offers:
		var p := PartCatalog.get_part(o.part)
		share += float(o.price) / PartLine.price(p, o.get("line"))
		if int(o.price) == Career.part_floor(Career.clean_item(o)) + 1:
			floored += 1
	gut.p("junk parts: %.0f%% of their new price on average, %d of %d priced by what they would fetch done up" % [100.0 * share / offers.size(), floored, offers.size()])
	assert_lt(share / offers.size(), 0.45, "junk is still cheap")
