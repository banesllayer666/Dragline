extends GutTest
## The stand and the shop must not print money: what a careful player makes buying cars and parts in town, doing them up and
## selling them on their land, against the money and the hours it takes. A modest margin for work and waiting, never a sure
## profit without either.

const DAYS := 25
static var _seen := {}


## Every junkyard and used part the market offers over many mornings: [{"item", "price"}].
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


## Buy, maybe rebuild, sell: mean [profit, profit / money put in, hours, days on the shelf].
func _flip_parts(kind: String, rebuild: bool, share: float) -> Array:
	var profit := 0.0
	var spent := 0.0
	var hours := 0.0
	var days := 0.0
	var offers := _market(kind)
	for o in offers:
		var item: Dictionary = Career.clean_item(o)
		var cost := float(o.price)
		if rebuild:
			var r: Array = Land.rebuild_cost(item)
			cost += float(r[0])
			hours += float(r[1])
			item.wear = minf(float(item.wear), Land.REBUILT_WEAR)
			item.fault = ""
		var sale := _sale(item, share)
		profit += float(sale[0]) - cost
		spent += cost
		days += minf(float(sale[1]), 365.0)
	var n := float(offers.size())
	return [profit / n, profit / spent, hours / n, days / n]


func test_junk_rebuilt_and_sold_pays_a_little_for_the_work():
	for share in [1.0, 1.1]:
		var r := _flip_parts("junk", true, share)
		gut.p("junk, rebuilt, at %d%%: $%.0f a part (%.0f%% of the money in), %.1f h, %.1f days on the shelf, $%.0f an hour" % [share * 100, r[0], r[1] * 100, r[2], r[3], r[0] / r[2]])
		assert_gt(r[0], 0.0, "work is paid")
		assert_lt(r[1], 0.3, "but it is no gold mine")
		assert_lt(r[0] / r[2], 80.0, "an hour on the bench pays about like an hour of customer work")


func test_junk_as_found_or_used_parts_make_nothing():
	for kind in ["junk", "used"]:
		var r := _flip_parts(kind, false, 1.0)
		gut.p("%s, as found, at its worth: $%.0f a part (%.0f%%)" % [kind, r[0], r[1] * 100])
		assert_lt(r[0], 0.0, kind + " bought and put straight on a shelf loses")
	var used := _flip_parts("used", true, 1.0)
	gut.p("used, rebuilt, at its worth: $%.0f a part (%.0f%%)" % [used[0], used[1] * 100])
	assert_lt(used[0], 0.0, "used parts already cost what they are worth")


func test_new_parts_cannot_be_sold_on_at_a_profit():
	for p in PartCatalog.all():
		if p.price <= 0:
			continue
		for line in PartLine.ORDER:
			var cheapest := PartLine.price(p, line) * Career.SALE_RATE  # a supplier's sale day
			var dearest := Land.part_fair(Career.make_item(p.id, 0.0, "", line)) * Land.PART_TOP  # nobody buys above this
			assert_lt(dearest, cheapest, "%s %s" % [p.id, line])


## Every car the market offers over many mornings, bought, its worn factory parts renewed when that pays at the stand, sold
## there at `share` of its worth: mean [profit, profit / money in, hours, days on the stand].
func _flip_cars(share: float, renew: bool) -> Array:
	var profit := 0.0
	var spent := 0.0
	var hours := 0.0
	var days := 0.0
	var n := 0
	for k in DAYS:
		var c := Career.create("normal", 900 + k)
		for o in c.car_offers:
			var b := CarSave.parse(o.car)
			var cost := float(o.price)
			if renew:
				for slot in b.parts.keys():
					if b.parts[slot].price > 0:
						continue
					var per_part := Career.stock_part_cost(b.model)
					var before := Land.car_fair(CarSave.to_dict(b, Livery.new()))
					var old := float(b.wear.get(slot, 0.0))
					b.wear[slot] = 0.0
					if Land.car_fair(CarSave.to_dict(b, Livery.new())) * share - before * share > per_part:
						cost += per_part
						hours += maxf(0.5, b.parts[slot].install_hours)
					else:
						b.wear[slot] = old
			var car := CarSave.to_dict(b, Livery.new())
			var price := roundi(Land.car_fair(car) * share)
			var chance := Land.car_chance(c, {"car": car, "price": price})
			var wait := minf(1.0 / chance if chance > 0.0 else INF, 365.0)
			cost += Land.UPKEEP.stand * wait / 7.0 / Land.STAND_PLACES  # its share of the stand's upkeep
			profit += price - cost
			spent += cost
			days += wait
			n += 1
	return [profit / n, profit / spent, hours / n, days / n]


func test_cars_bought_in_town_and_sold_at_the_stand():
	var as_bought := _flip_cars(1.0, false)
	gut.p("cars as bought, at their worth: $%.0f a car (%.0f%%), %.1f days" % [as_bought[0], as_bought[1] * 100, as_bought[3]])
	assert_lt(as_bought[0], 0.0, "no money in buying a car and putting it straight on the stand")
	for share in [1.0, 1.1]:
		var r := _flip_cars(share, true)
		gut.p("cars done up, at %d%%: $%.0f a car (%.0f%% of the money in), %.1f h, %.1f days, $%.0f an hour" % [share * 100, r[0], r[1] * 100, r[2], r[3], r[0] / maxf(0.5, r[2])])
		assert_lt(r[1], 0.12, "a done-up car pays for the work, modestly")


func test_the_stand_beats_the_dealer():
	var car := CarSave.to_dict(CarBuild.stock(load(Career.STOCK_MODEL)), Livery.new())
	assert_gt(Land.car_fair(car), Career.car_sell_price(CarSave.parse(car)) * 1.5, "a car sold at its worth brings half as much again as the dealer pays")
	var item := Career.make_item("open_zoomies", 40.0, "")
	assert_gt(Land.part_fair(item), Career.sell_value(item) * 1.5)
