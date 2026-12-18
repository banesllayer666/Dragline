extends GutTest
## The land next to the garage: bought once, a car stand and a parts shop built on it, upkeep with the bills, cars and parts
## put up for sale that AI buyers take over the days, offers to accept or turn down, parts off the car and rebuilt for the shop,
## and the save (never a car or a part twice).


func _c(money := 50000) -> Career:
	var c := Career.create("normal", 3)
	c.money = money
	return c


func _car(model := "vortek_stinger_gt", wear := 20.0) -> Dictionary:
	var b := CarBuild.stock(CarCatalog.get_model(model))
	for slot in b.parts:
		b.wear[slot] = wear
	return CarSave.to_dict(b, Livery.new())


## Land with both built and open.
func _ready_land(c: Career) -> void:
	var money := c.money
	c.money += 20000
	assert_eq(Land.buy(c), "")
	assert_eq(Land.build(c, "stand"), "")
	assert_eq(Land.build(c, "shop"), "")
	c.land.stand = c.day
	c.land.shop = c.day
	c.money = money


## The next morning, for buyers only.
func _morning(c: Career) -> void:
	c.day += 1
	Land.morning(c)


func test_the_land_is_bought_once():
	var c := _c()
	assert_false(Land.owned(c))
	assert_ne(Land.build(c, "stand"), "", "nothing is built on land you don't have")
	assert_eq(Land.buy(c), "")
	assert_eq(c.money, 50000 - Land.PRICE)
	assert_ne(Land.buy(c), "", "a second time")
	assert_eq(c.money, 50000 - Land.PRICE, "and nothing paid for it")
	assert_eq(c.ledger[-1].amount, -Land.PRICE)
	var poor := _c(Land.PRICE - 1)
	assert_ne(Land.buy(poor), "")
	assert_false(Land.owned(poor))


func test_building_costs_and_takes_days():
	var c := _c()
	Land.buy(c)
	var before := c.money
	assert_eq(Land.build(c, "stand"), "")
	assert_eq(c.money, before - int(Land.BUILD.stand.price))
	assert_ne(Land.build(c, "stand"), "", "built once")
	assert_ne(Land.build(c, "garden"), "")
	assert_true(Land.building(c, "stand"))
	assert_false(Land.is_open(c, "stand"))
	assert_ne(Land.list_car(c, 0, 1000), "", "nothing goes on an unfinished stand")
	for i in int(Land.BUILD.stand.days):
		c.end_day()
	assert_true(Land.is_open(c, "stand"))
	assert_true(c.ledger.any(func(e): return e.text == "Your car stand is open"))
	before = c.money
	assert_eq(Land.build(c, "shop"), "")
	assert_eq(c.money, before - int(Land.BUILD.shop.price))


func test_upkeep_comes_with_the_weekly_bills():
	var c := _c()
	var bills := c.bills_due()
	Land.buy(c)
	assert_eq(c.bills_due(), bills + int(Land.UPKEEP.land))
	Land.build(c, "stand")
	Land.build(c, "shop")
	var all := int(Land.UPKEEP.land) + int(Land.UPKEEP.stand) + int(Land.UPKEEP.shop)
	assert_eq(Land.upkeep(c), all)
	assert_eq(c.bills_due(), bills + all)
	while c.day % 7 != 0:
		c.end_day()
	c.end_day()
	var paid := c.ledger.filter(func(e): return e.text == "Upkeep of your land")
	assert_eq(paid.size(), 1)
	assert_eq(paid[0].amount, -all)
	assert_eq(c.records.books["Your land"][1], Land.PRICE + int(Land.BUILD.stand.price) + int(Land.BUILD.shop.price) + all, "statistics count it all")


func test_a_car_goes_on_the_stand_and_back():
	var c := _c()
	_ready_land(c)
	c.tools.append("bay_3")
	c.cars.append(_car())
	c.cars.append(_car("kanzai_shiro"))
	assert_eq(Land.list_car(c, 5, 3000), "No such car")
	assert_ne(Land.list_car(c, 0, 10), "", "too cheap to be meant")
	assert_eq(Land.list_car(c, 0, 3000), "")
	assert_eq(c.cars.size(), 1, "it left the garage")
	assert_eq(c.land.cars.size(), 1)
	assert_eq(c.land.cars[0].price, 3000)
	assert_eq(c.land.cars[0].since, c.day)
	var id := int(c.land.cars[0].id)
	assert_eq(Land.price_car(c, id, 3500), "")
	assert_eq(c.land.cars[0].price, 3500)
	assert_eq(Land.unlist_car(c, id), "")
	assert_eq(c.cars.size(), 2)
	assert_true(c.land.cars.is_empty())
	assert_ne(Land.unlist_car(c, id), "", "not twice")
	assert_eq(c.cars.size(), 2)


func test_a_car_comes_home_only_to_a_free_bay():
	var c := _c()
	_ready_land(c)
	c.cars.append(_car())
	Land.list_car(c, 0, 3000)
	c.cars.append(_car())  # the garage is full again (two places, the car you drive in one)
	assert_false(c.has_free_bay())
	assert_eq(Land.unlist_car(c, int(c.land.cars[0].id)), "No free garage place for it")
	assert_eq(c.land.cars.size(), 1)


func test_the_stand_has_three_places_and_no_hot_cars():
	var c := _c()
	_ready_land(c)
	var hot := CarSave.parse(_car())
	hot.origin = "hot"
	c.cars.append(CarSave.to_dict(hot, Livery.new()))
	assert_eq(Land.list_car(c, 0, 2000), "A car without papers can't be sold in the open")
	assert_eq(c.cars.size(), 1)
	c.cars[0] = _car()
	c.cars[0]["apart"] = true
	assert_eq(Land.list_car(c, 0, 2000), "That car is still in pieces")
	c.cars[0] = _car()
	for i in 3:
		assert_eq(Land.list_car(c, 0, 2000), "")
		c.cars.append(_car())
	assert_ne(Land.list_car(c, 0, 2000), "", "full")
	assert_eq(c.cars.size(), 1)


func test_buyers_come_quicker_for_a_cheaper_car():
	var c := _c()
	_ready_land(c)
	var car := _car()
	var fair := Land.car_fair(car)
	var at := func(share: float) -> float: return Land.car_chance(c, {"car": car, "price": roundi(fair * share)})
	assert_gt(at.call(0.8), at.call(1.0))
	assert_gt(at.call(1.0), at.call(1.1))
	assert_gt(at.call(1.1), 0.0)
	assert_eq(at.call(Land.CAR_TOP + 0.01), 0.0, "nobody pays that much")
	assert_almost_eq(at.call(0.5), at.call(0.6), 1e-6, "cheaper than cheap doesn't bring more")
	var worn := _car("vortek_stinger_gt", 80.0)
	assert_lt(Land.car_chance(c, {"car": worn, "price": roundi(Land.car_fair(worn))}), at.call(1.0), "a tired car sells slower")
	var dear := _car("corvara_zenit")
	assert_lt(Land.car_chance(c, {"car": dear, "price": roundi(Land.car_fair(dear))}), at.call(1.0), "fewer people buy supercars")
	while c.weekday() != "Fri":
		c.day += 1
	var friday: float = at.call(1.0)
	c.day += 1
	assert_almost_eq(at.call(1.0), friday * Land.WEEKEND, 1e-6, "Saturday brings more people")


## Days until each of `n` cars at this share of their worth is sold or offered for.
func _days_to_buyer(share: float, n := 60) -> float:
	var total := 0
	for k in n:
		var c := Career.create("normal", 100 + k)
		c.money = 0
		_ready_land(c)
		c.cars.append(_car())
		Land.list_car(c, 0, maxi(Land.MIN_PRICE, roundi(Land.car_fair(c.cars[0]) * share)))
		var days := 0
		while not c.land.cars.is_empty() and int(c.land.cars[0].offer) == 0 and days < 200:
			_morning(c)
			days += 1
		total += days
	return float(total) / n


func test_a_fair_price_sells_in_days_and_a_dear_one_in_weeks():
	var fair := _days_to_buyer(1.0)
	var dear := _days_to_buyer(1.2)
	gut.p("days to a buyer: at its worth %.1f, at 120%% %.1f, at 90%% %.1f" % [fair, dear, _days_to_buyer(0.9)])
	assert_between(fair, 2.0, 10.0)
	assert_gt(dear, fair * 2.0)


func test_buyers_haggle_and_the_offer_can_be_taken():
	var c: Career = null
	var l := {}
	var fair := 0.0
	for k in 40:  # some buyers pay what is asked: look until one haggles
		c = Career.create("normal", 200 + k)
		c.money = 0
		_ready_land(c)
		c.cars.append(_car())
		fair = Land.car_fair(c.cars[0])
		Land.list_car(c, 0, roundi(fair * 1.15))
		l = c.land.cars[0]
		var days := 0
		while int(l.offer) == 0 and c.land.cars.has(l) and days < 300:
			_morning(c)
			days += 1
		if int(l.offer) > 0:
			break
	assert_gt(int(l.offer), 0, "at 115%% buyers offer less")
	assert_between(int(l.offer), roundi(fair * 0.8), int(l.price) - 50)
	var offer := int(l.offer)
	var money := c.money
	assert_eq(Land.accept_offer(c, int(l.id)), "")
	assert_eq(c.money, money + offer)
	assert_true(c.land.cars.is_empty())
	assert_ne(Land.accept_offer(c, int(l.id)), "", "a car is sold once")
	assert_eq(c.money, money + offer)
	assert_eq(c.land.sold[-1].price, offer)


func test_an_offer_turned_down_is_gone_and_one_lasts_a_day():
	var c := _c(0)
	_ready_land(c)
	c.cars.append(_car())
	c.land.cars.append({"id": 9, "car": c.cars.pop_back(), "price": 9000, "since": 1, "offer": 4000})
	assert_eq(Land.decline_offer(c, 9), "")
	assert_eq(int(c.land.cars[0].offer), 0)
	assert_ne(Land.accept_offer(c, 9), "")
	c.land.cars[0].offer = 4000
	c.land.cars[0].price = 999999  # nobody comes at that price: the offer just goes
	_morning(c)
	assert_eq(int(c.land.cars[0].offer), 0)


func test_a_sold_car_is_gone_and_paid_and_counted():
	var c := _c(0)
	_ready_land(c)
	c.cars.append(_car())
	var price := roundi(Land.car_fair(c.cars[0]) * 0.9)  # under 95 %: buyers just pay
	Land.list_car(c, 0, price)
	var days := 0
	while not c.land.cars.is_empty() and days < 200:
		_morning(c)
		days += 1
	assert_true(c.land.cars.is_empty())
	assert_true(c.cars.is_empty(), "not back in the garage either")
	assert_eq(c.money, price)
	assert_eq(c.ledger[-1].text, "Sold at your stand: " + CarCatalog.get_model("vortek_stinger_gt").display_name)
	assert_eq(c.records.books["Your car stand"][0], price)
	assert_gt(price, Career.car_sell_price(CarSave.parse(_car())), "better than the dealer")


func test_parts_go_on_the_shelves_and_sell():
	var c := _c(0)
	_ready_land(c)
	c.inventory.append(Career.make_item("open_zoomies", 30.0, "", "apex"))
	var stock_id: String = (load(Career.STOCK_MODEL) as CarModel).stock_parts.values()[0]
	c.inventory.append(Career.make_item(stock_id, 0.0, ""))
	assert_eq(Land.list_part(c, 1, 100), "Nobody pays for a factory part: the dealer scraps it")
	var fair := Land.part_fair(c.inventory[0])
	assert_almost_eq(fair, PartLine.price(PartCatalog.get_part("open_zoomies"), "apex") * Land.PART_FAIR * 0.7, 0.01)
	assert_eq(Land.list_part(c, 0, roundi(fair)), "")
	assert_eq(c.inventory.size(), 1)
	var l: Dictionary = c.land.parts[0]
	assert_eq(l.line, "apex")
	assert_eq(l.wear, 30.0)
	assert_eq(Land.unlist_part(c, int(l.id)), "")
	assert_eq(c.inventory.size(), 2)
	assert_eq(c.inventory[1], Career.make_item("open_zoomies", 30.0, "", "apex"), "back as it was")
	Land.list_part(c, 1, roundi(fair))
	var days := 0
	while not c.land.parts.is_empty() and days < 200:
		_morning(c)
		days += 1
	assert_true(c.land.parts.is_empty())
	assert_eq(c.money, roundi(fair))
	assert_eq(c.records.books["Your parts shop"][0], roundi(fair))
	assert_lt(Land.part_chance(c, {"part": "open_zoomies", "wear": 0.0, "fault": "", "price": 99999}), 1e-6)


func test_a_faulty_part_is_worth_less_to_a_buyer():
	var good := Career.make_item("open_zoomies", 30.0, "")
	var bad := Career.make_item("open_zoomies", 30.0, "something")
	assert_almost_eq(Land.part_fair(bad), Land.part_fair(good) * Land.FAULTY, 0.01)


func test_the_shelves_fill_up():
	var c := _c()
	_ready_land(c)
	for i in Land.SHELVES + 1:
		c.inventory.append(Career.make_item("open_zoomies", 10.0, ""))
	for i in Land.SHELVES:
		assert_eq(Land.list_part(c, 0, 500), "")
	assert_ne(Land.list_part(c, 0, 500), "")
	assert_eq(c.inventory.size(), 1)


func test_a_part_off_the_car_keeps_its_wear_and_faults():
	var c := _c()
	_ready_land(c)
	var b := CarBuild.stock(load(Career.STOCK_MODEL))
	assert_eq(b.install(PartCatalog.get_part("open_zoomies"), "endura"), "")
	b.wear["exhaust"] = 42.0
	var flt := FaultCatalog.for_slot("exhaust")
	if not flt.is_empty():
		b.add_fault(flt[0].id, 100.0)
	assert_true(Land.strippable(b).has("exhaust"))
	var hours := c.hours_left
	assert_eq(Land.strip(c, b, "exhaust"), "")
	assert_false(b.parts.has("exhaust"), "an exhaust may be left off")
	var item: Dictionary = c.inventory[-1]
	assert_eq(item.part, "open_zoomies")
	assert_eq(item.wear, 42.0)
	assert_eq(item.get("line"), "endura")
	assert_eq(item.fault, flt[0].id if not flt.is_empty() else "")
	assert_lt(c.hours_left, hours)
	assert_ne(Land.strip(c, b, "exhaust"), "", "nothing there now")


func test_an_upgrade_that_must_be_there_leaves_a_new_factory_part():
	var c := _c()
	var b := CarBuild.stock(load(Career.STOCK_MODEL))
	var slot := ""
	var up: Part = null
	for p in PartCatalog.all():
		if p.price > 0 and not CarBuild.OPTIONAL_SLOTS.has(p.slot) and p.slot != "tyres" and p.fits_car(b.model) and b.model.stock_parts.has(p.slot):
			up = p
			slot = p.slot
			break
	assert_not_null(up)
	b.install(up)
	b.wear[slot] = 60.0
	assert_ne(Land.strip(c, b, b.model.stock_parts.keys().filter(func(s): return s != slot)[0]), "", "a factory part is worth nothing")
	var money := c.money
	assert_eq(Land.strip(c, b, slot), "")
	assert_eq(b.parts[slot].id, b.model.stock_parts[slot], "the factory part is back")
	assert_eq(float(b.wear.get(slot, 0.0)), 0.0, "new")
	assert_eq(c.money, money - Career.stock_slot_cost(b.model, slot), "a new factory part of that kind, as Replace charges")
	assert_eq(c.inventory[-1].part, up.id)
	assert_eq(c.inventory[-1].wear, 60.0)


func test_rebuilding_a_part_on_the_bench():
	var c := _c()
	var item := Career.make_item("open_zoomies", 70.0, "", "standard")
	c.inventory.append(item)
	assert_ne(Land.rebuild(c, 0), "", "the bench is in the shop")
	_ready_land(c)
	c.inventory[0].fault = "something hidden"
	var cost: Array = Land.rebuild_cost(c.inventory[0])
	var part := PartCatalog.get_part(str(c.inventory[0].part))
	var line_price := float(PartLine.price(part, c.inventory[0].get("line")))
	assert_gte(int(cost[0]), Repair.price(part, c.inventory[0].get("line"), 70.0) + int(line_price * Land.REBUILD_CHECK), "the workshop's repair + the fault check")
	assert_lt(int(cost[0]), Repair.price(part, c.inventory[0].get("line"), 70.0) + int(line_price * Land.REBUILD_CHECK) + 5, "the same formula")
	assert_gte(float(cost[1]), Repair.hours(part, 70.0) + Land.FAULT_HOURS - 0.25, "nor quicker")
	var money := c.money
	var hours := c.hours_left
	assert_eq(Land.rebuild(c, 0), "")
	assert_eq(c.money, money - int(cost[0]))
	assert_almost_eq(c.hours_left, hours - float(cost[1]), 0.001)
	assert_eq(c.inventory[0].wear, Land.REBUILT_WEAR)
	assert_eq(c.inventory[0].fault, "", "its faults found and fixed")
	assert_ne(Land.rebuild(c, 0), "", "as good as it gets")
	assert_eq(c.records.books["Your parts shop"][1], int(cost[0]))
	c.inventory.append(Career.make_item("open_zoomies", 100.0, ""))
	c.hours_left = 1.0
	assert_ne(Land.rebuild(c, 1), "", "not enough hours today")
	assert_eq(c.inventory[1].wear, 100.0)


func test_losing_the_last_car_brings_one_home_from_the_stand():
	var c := Career.create("hardcore", 3)
	c.money = 50000
	_ready_land(c)
	c.cars.append(_car())
	Land.list_car(c, 0, 3000)
	var next := c.lose_car(null, "Stinger", "a friend")
	assert_false(next.is_empty(), "the car on the stand is driven now")
	assert_false(c.over)
	assert_true(c.land.cars.is_empty())


func test_the_land_survives_a_save():
	var c := _c()
	_ready_land(c)
	c.cars.append(_car())
	Land.list_car(c, 0, 4321)
	c.land.cars[0].offer = 4000
	c.inventory.append(Career.make_item("open_zoomies", 30.0, "", "apex"))
	Land.list_part(c, 0, 600)
	c.land.sold.append({"day": 2, "what": "Thing", "price": 10})
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.to_dict(), c.to_dict())
	assert_eq(back.land.cars.size(), 1)
	assert_eq(back.land.parts[0].line, "apex")
	assert_eq(int(back.land.next), int(c.land.next))
	var fresh := Career.from_dict(JSON.parse_string(JSON.stringify(_c().to_dict())))
	assert_true(fresh.land.is_empty(), "no land in an old save")


func test_bad_land_in_a_save():
	var d := _c().to_dict()
	for bad in [null, 5, "land", [], {}]:
		d.land = bad
		assert_true(Career.from_dict(d).land.is_empty(), str(bad))
	var car := _car()
	d.land = {"stand": 3, "shop": "soon", "next": -4, "sold": [{"day": 1}, 7],
		"cars": [{"id": 1, "car": car, "price": 1e12, "since": 1, "offer": -5}, {"id": 1, "car": car, "price": 100}, {"id": 2, "car": {"model": "nope"}, "price": 100},
			{"id": 3, "car": car, "price": "lots"}, "car", {"id": 4, "car": car, "price": 5, "offer": 1e9}],
		"parts": [{"id": 5, "part": "open_zoomies", "wear": 10, "fault": "", "price": 100}]}
	var land := Career.from_dict(d).land
	assert_eq(land.stand, 3)
	assert_eq(land.shop, -1)
	assert_eq(land.cars.size(), 2, "the same id twice, unknown cars and prices without a number are left out")
	assert_eq(land.cars[0].price, Land.MAX_PRICE)
	assert_eq(land.cars[0].offer, 0)
	assert_eq(land.cars[1].price, Land.MIN_PRICE)
	assert_eq(land.cars[1].offer, Land.MIN_PRICE)
	assert_true(land.parts.is_empty(), "no shop, no shelves")
	assert_eq(land.next, 5, "new ids never meet old ones")
	assert_true(land.sold.is_empty())
	d.land.cars = []
	for i in 6:
		d.land.cars.append({"id": 10 + i, "car": car, "price": 1000})
	assert_eq(Career.from_dict(d).land.cars.size(), Land.STAND_PLACES)


func test_listing_ids_never_repeat():
	var c := _c()
	_ready_land(c)
	c.tools.append("bay_3")
	var seen := {}
	for i in 5:
		c.cars.append(_car())
		Land.list_car(c, 0, 3000)
		var l: Dictionary = c.land.cars[-1]
		assert_false(seen.has(l.id))
		seen[l.id] = true
		Land.unlist_car(c, int(l.id))
		c.cars.clear()
	c.inventory.append(Career.make_item("open_zoomies", 10.0, ""))
	Land.list_part(c, 0, 500)
	assert_false(seen.has(c.land.parts[0].id))


## The bench takes what the workshop repairs: tyres are bought new.
func test_tyres_are_not_rebuilt_on_the_bench():
	var c := _c()
	_ready_land(c)
	c.inventory.append(Career.make_item("et_slick", 80.0, "", "standard"))
	assert_eq(Land.rebuild_cost(c.inventory[0]), [0, 0.0])
	var money := c.money
	assert_eq(Land.rebuild(c, 0), "Tyres can't be repaired, only replaced")
	assert_eq(c.money, money)
	assert_eq(c.inventory[0].wear, 80.0)


## While a car is out racing or at stake (its garage place may be promised to a car you could win), nothing goes on or
## off the stand. On Road Week the shelves and offers wait too.
func test_no_cars_on_or_off_the_stand_while_racing_or_at_stake():
	var c := _c()
	_ready_land(c)
	c.tools.append("bay_3")
	c.cars.append(_car())
	c.cars.append(_car())
	assert_eq(Land.list_car(c, 0, 3000), "")
	var id := int(c.land.cars[0].id)
	c.night = {"kind": "heads_up"}
	assert_eq(Land.unlist_car(c, id), "Your car is entered in tonight's race")
	assert_eq(Land.list_car(c, 0, 3000), "Your car is entered in tonight's race")
	c.night = {}
	c.friend_stake = {"id": "x", "type": "pink", "amount": 0, "against": "Ana", "me": "Me"}
	assert_eq(Land.unlist_car(c, id), "Your car is at stake against Ana")
	assert_eq(Land.list_car(c, 0, 3000), "Your car is at stake against Ana")
	assert_eq(c.land.cars.size(), 1)
	assert_eq(c.cars.size(), 1)
	c.friend_stake = {}
	assert_eq(Land.unlist_car(c, id), "")
	assert_eq(c.cars.size(), 2)


## A buyer's offer never beats the asking price: asking less than they offered, they just pay the price.
func test_an_offer_is_never_above_the_price():
	var c := _c()
	_ready_land(c)
	c.cars.append(_car())
	assert_eq(Land.list_car(c, 0, 3000), "")
	var l: Dictionary = c.land.cars[0]
	l.offer = 2800
	assert_eq(Land.price_car(c, int(l.id), 2500), "")
	assert_eq(int(l.offer), 0, "the offer is gone")
	l.offer = 2400
	var money := c.money
	assert_eq(Land.accept_offer(c, int(l.id)), "")
	assert_eq(c.money, money + 2400)


## A car with papers bought at the Undermarket: buyers at a stand see where it came from.
func test_bought_papers_show_at_the_stand():
	var b := CarSave.parse(_car())
	var plain := Land.fair_of(b)
	b.origin = "papered"
	assert_almost_eq(Land.fair_of(b), plain * Land.PAPERED_RATE / Land.STAND_RATE, 1.0)
	assert_lte(roundi(Land.fair_of(b) * Land.CAR_TOP), roundi(Career.car_sell_price(b) * 1.05), "never more than a dealer pays, whatever you ask")
	var again := CarSave.parse(CarSave.to_dict(b, Livery.new()))
	assert_eq(again.origin, "papered", "it stays in the save")


## Nothing comes off the car while it is entered tonight or at stake, and never the frame.
func test_no_stripping_while_racing_or_at_stake():
	var c := _c()
	_ready_land(c)
	var b := CarBuild.stock(load(Career.STOCK_MODEL))
	assert_eq(b.install(PartCatalog.get_part("open_zoomies")), "")
	c.night = {"kind": "heads_up"}
	assert_eq(Land.strip(c, b, "exhaust"), "Your car is entered in tonight's race")
	c.night = {}
	c.friend_stake = {"id": "x", "type": "pink", "amount": 0, "against": "Ana", "me": "Me"}
	assert_eq(Land.strip(c, b, "exhaust"), "Your car is at stake against Ana")
	c.friend_stake = {}
	assert_true(b.parts.has("exhaust"))
	for p in PartCatalog.all():
		if p.slot == "frame" and p.price > 0 and p.fits_car(b.model) and b.install(p) == "":
			assert_eq(Land.strip(c, b, "frame"), "It is welded into the car")
			break
	assert_eq(Land.strip(c, b, "exhaust"), "")
