extends GutTest
## Several car models, owning and trading cars, and the daily car market.

const SAVE := "user://test_cars.json"


func before_each():
	Session.start_career("normal", 3)
	Session.career.money = 60000


func after_each():
	Session.career = null
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	for p in [SAVE, Session.CAREER_SAVE]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _car(model_id: String) -> Dictionary:
	return CarSave.to_dict(CarBuild.stock(CarCatalog.get_model(model_id)), Livery.random_for(9))


func test_the_first_four_models_have_their_own_pace():
	assert_null(CarCatalog.get_model("nope"))
	var ets: Array[float] = []
	for id in ["vortek_hauler", "brennwald_kurz", "vortek_stinger_gt", "kanzai_shiro"]:
		var m := CarCatalog.get_model(id)
		assert_gt(m.price, 0, id)
		for slot in m.stock_parts:
			assert_true(PartCatalog.get_part(m.stock_parts[slot]).fits(m.engine_family), id + " " + slot)
		ets.append(BotDriver.run_quarter(CarSim.new(CarBuild.stock(m).to_spec()), BotDriver.new(0)).et)
	for i in range(1, 4):
		assert_lt(ets[i], ets[i - 1] - 0.15, "each one clearly quicker: %s" % str(ets))


func test_each_model_saves_and_loads():
	for m in CarCatalog.all():
		Session.build = CarBuild.stock(m)
		Session.save_build(SAVE)
		Session.reset_to_stock()
		assert_true(Session.load_build(SAVE))
		assert_eq(Session.build.model.id, m.id)


func test_version_3_save_loads_without_stored_cars():
	var d: Dictionary = JSON.parse_string(JSON.stringify(Session.build_to_dict()))
	d.version = 3
	for k in ["cars", "car_offers", "pink_wait"]:
		d.career.erase(k)
	assert_true(Session.build_from_dict(d))
	assert_eq(Career.from_dict(d.career).cars.size(), 0)


func test_damaged_stored_cars_are_dropped():
	Session.career.cars = [_car("kanzai_shiro")] as Array[Dictionary]
	var d: Dictionary = JSON.parse_string(JSON.stringify(Session.career.to_dict()))
	d.cars.append({"model": "nope"})
	d.cars.append(7)
	d.car_offers = [{"kind": "classified", "price": 5, "car": {}}, "x"]
	var c := Career.from_dict(d)
	assert_eq(c.cars.size(), 1)
	assert_eq(c.cars[0].model, "kanzai_shiro")
	assert_eq(c.car_offers.size(), 0)


func test_swapping_keeps_everything_about_both_cars():
	Session.build.install(PartCatalog.get_part("drag_radial"), "apex")
	Session.build.wear["tyres"] = 33.0
	Session.build.add_fault("misfire" if FaultCatalog.get_fault("misfire") != null else FaultCatalog.for_slot("ignition")[0].id, 120.0)
	Session.build.tune.launch_rpm = 4300.0
	Session.livery.set("body", "2d5fb8" if Livery.PALETTE.has("2d5fb8") else Livery.PALETTE[3])
	var before := Session.build_to_dict()
	Session.career.cars = [_car("brennwald_kurz")] as Array[Dictionary]
	assert_eq(Session.drive_car(0), "")
	assert_eq(Session.build.model.id, "brennwald_kurz")
	assert_eq(Session.livery.to_dict(), Livery.random_for(9).to_dict())
	assert_eq(Session.drive_car(0), "")
	var after := Session.build_to_dict()
	for k in ["model", "parts", "lines", "tune", "wear", "faults", "livery"]:
		assert_eq(after[k], before[k], k)
	assert_ne(Session.drive_car(5), "")


func test_cars_survive_closing_the_game():
	Session.career.cars = [_car("vortek_hauler")] as Array[Dictionary]
	Session.drive_car(0)
	Session.career = null
	assert_true(Session.load_career())
	assert_eq(Session.build.model.id, "vortek_hauler")
	assert_eq(Session.career.cars[0].model, "vortek_stinger_gt")


## A car is worth its model's price and what its upgrades fetch, less what putting it right costs: the workshop's prices
## and Career.HOUR_PAY for every hour (a worn part repaired, a known fault a new part).
func test_car_value():
	var b := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))
	assert_eq(Career.car_value(b), 6500)
	b.wear["short_block"] = 50.0
	var block: Part = b.parts.short_block
	assert_eq(Career.car_value(b), 6500 - roundi(Repair.price(block, "standard", 50.0, b.model) + Repair.hours(block, 50.0) * Career.HOUR_PAY), "less by its repair and the hours")
	for slot in b.parts:
		b.wear[slot] = 100.0
	assert_eq(Career.car_value(b), roundi(maxf(6500 * Career.WRECK_SHARE, 6500 - Career.put_right(b))))
	assert_lt(Career.car_value(b), 6500 * 0.6, "a worn-out car is worth a good deal less")
	b.wear.clear()
	b.install(PartCatalog.get_part("drag_radial"))
	assert_eq(Career.car_value(b), 6500 + roundi(900 * Career.SELL_RATE))
	b.add_fault(FaultCatalog.for_slot("ignition")[0].id, 100.0)
	assert_eq(Career.car_value(b), 6500 + 360, "a hidden fault isn't given away by the price")
	b.faults[0].diagnosed = true
	var ignition: Part = b.parts.ignition
	var renew := Career.renew_cost(ignition, "standard", b.model) + Repair.labour_hours(ignition) * Career.HOUR_PAY
	assert_eq(Career.car_value(b), 6500 + 360 - roundi(renew), "a known fault: a new part and its fitting")


func test_market_each_morning():
	var junk_faults := 0
	for day in 20:
		Session.career.roll_car_offers()
		assert_eq(Session.career.car_offers.size(), 4)
		for o in Session.career.car_offers:
			var b := CarSave.parse(o.car)
			assert_not_null(b)
			assert_gt(int(o.price), Career.car_sell_price(b), "buying then selling loses money")
			var w: float = b.wear.ignition
			if o.kind == "junkyard":
				assert_between(w, 55.0, 90.0)
				junk_faults += b.faults.size()
			else:
				assert_between(w, 10.0, 45.0)
	assert_gt(junk_faults, 30)
	Session.career.car_offers.clear()
	Session.career.end_day()
	assert_eq(Session.career.car_offers.size(), 4)


func test_buying_and_selling():
	var c := Session.career
	var o: Dictionary = c.car_offers[0].duplicate(true)
	var money := c.money
	assert_eq(Session.buy_car(0), "")
	assert_eq(c.money, money - int(o.price))
	assert_eq(c.cars[0], o.car)
	assert_eq(c.car_offers.size(), 3)
	assert_string_contains(Session.buy_car(0), "No free garage place")
	c.tools.append("bay_3")
	assert_eq(Session.buy_car(0), "")
	money = c.money
	var worth := Career.car_sell_price(CarSave.parse(c.cars[0]))
	assert_eq(Session.sell_car(0), "")
	assert_eq(c.money, money + worth)
	assert_eq(c.cars.size(), 1)
	assert_ne(Session.sell_car(9), "")
	c.money = 10
	assert_string_contains(Session.buy_car(0), "Not enough money")


func test_no_trading_during_a_race_night():
	Session.career.cars = [_car("kanzai_shiro")] as Array[Dictionary]
	assert_eq(Session.career.start_night("test", "harlan_dragway"), "")
	for why in [Session.drive_car(0), Session.sell_car(0), Session.buy_car(0)]:
		assert_string_contains(why, "tonight")
