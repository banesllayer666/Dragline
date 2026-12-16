extends GutTest
## Mileage and wear: what they cost in performance, durability and money; new cars, warranty and inspections.

var garage: Node


func before_each():
	Session.start_career("normal", 3)
	Session.career.money = 200000


func after_each():
	Session.career = null
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _stock() -> CarBuild:
	return CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))


func _et(b: CarBuild) -> float:
	return AiDriver.typical_et(AiProfile.get_profile("veteran"), b.to_spec(), Timeslip.QUARTER_M)


func test_neutral_car_is_the_catalogue_car():
	var b := _stock()
	assert_eq(NetProtocol.spec_to_dict(b.to_spec()), NetProtocol.spec_to_dict(b.to_spec(false)))
	for slot in b.parts:
		b.wear[slot] = 20.0
	assert_eq(CarAge.engine_factor(b), 1.0, "parts work as new up to 20 % wear")


func test_worn_and_old_cars_are_slower():
	var fresh := _stock()
	var worn := _stock()
	for slot in worn.parts:
		worn.wear[slot] = 100.0
	assert_almost_eq(CarAge.engine_factor(worn), 0.9, 0.001)
	assert_gt(_et(worn), _et(fresh) + 0.2)
	var old := _stock()
	old.km = 240000
	assert_almost_eq(CarAge.engine_factor(old), 0.96, 0.001)
	assert_gt(_et(old), _et(fresh))
	gut.p("quarter mile: fresh %.3f, old %.3f, worn out %.3f" % [_et(fresh), _et(old), _et(worn)])


func test_worn_parts_replaced_bring_it_back():
	var b := _stock()
	for slot in b.parts:
		b.wear[slot] = 100.0
	for slot in b.parts:
		b.replace_part(slot)
	assert_eq(CarAge.engine_factor(b), 1.0)


func test_new_lasts_longer_and_old_shorter():
	var worn := {}
	for km in [0, 40000, 240000]:
		var b := _stock()
		b.km = km
		var rng := RandomNumberGenerator.new()
		rng.seed = 1
		FaultModel.after_run(b, DataLog.new(), rng)
		worn[km] = b.wear.tyres
		assert_eq(b.km, km + CarAge.KM_PER_RUN)
	assert_almost_eq(worn[0], worn[40000] * 0.8, 0.001)
	assert_almost_eq(worn[240000], worn[40000] * 1.6, 0.001)


func test_saved_with_the_car_and_old_saves_are_neutral():
	var b := _stock()
	b.km = 123456
	b.warranty_day = 9
	var d: Dictionary = JSON.parse_string(JSON.stringify(CarSave.to_dict(b, Livery.new())))
	var back := CarSave.parse(d)
	assert_eq([back.km, back.warranty_day], [123456, 9])
	d.erase("km")
	assert_eq(CarSave.parse(d).km, CarAge.NEUTRAL_KM)
	d["km"] = -5
	assert_eq(CarSave.parse(d).km, 0)
	d["km"] = "far"
	assert_eq(CarSave.parse(d).km, CarAge.NEUTRAL_KM)


func test_buying_new():
	var m := CarCatalog.get_model("kanzai_shiro")
	var money := Session.career.money
	assert_eq(Session.buy_new_car("kanzai_shiro"), "")
	assert_eq(Session.career.money, money - Career.new_car_price(m))
	var b := CarSave.parse(Session.career.cars[0])
	assert_eq([b.km, b.wear.size(), b.faults.size()], [0, 0, 0])
	assert_eq(b.warranty_day, Session.career.day + Career.WARRANTY_DAYS)
	assert_ne(Session.buy_new_car("kanzai_shiro"), "", "the garage is full")
	assert_ne(Session.buy_new_car("nope"), "")


func test_no_car_can_be_flipped_for_a_profit():
	for m in CarCatalog.all():
		var b := CarBuild.brand_new(m)
		assert_gt(Career.new_car_price(m), roundi(Career.car_value(b) * 1.1), m.id + ": not even to a collector")
	for day in 15:
		Session.career.roll_car_offers()
		for i in Session.career.car_offers.size():
			Session.career.hours_left = 10.0
			assert_eq(Session.career.inspect_offer(i), "")
			var o: Dictionary = Session.career.car_offers[i]
			assert_gt(int(o.price), Career.car_sell_price(CarSave.parse(o.car)))
		Session.career.day += 1


func test_used_cars_have_miles_and_inspections_tell_the_truth():
	var c := Session.career
	var seen := 0
	for day in 12:
		c.roll_car_offers()
		for i in c.car_offers.size():
			var o: Dictionary = c.car_offers[i]
			assert_between(int(o.car.km), Career.OFFER_KM[o.kind][0], Career.OFFER_KM[o.kind][1])
			var hidden: int = o.car.faults.filter(func(f): return not f.diagnosed).size()
			var price: int = o.price
			c.hours_left = 10.0
			var money := c.money
			assert_eq(c.inspect_offer(i), "")
			assert_eq(c.money, money - Career.INSPECT_COST)
			assert_true(o.car.faults.all(func(f): return f.diagnosed))
			if hidden > 0:
				seen += 1
				assert_lt(int(o.price), price, "faults found bring the price down")
			assert_ne(c.inspect_offer(i), "", "once is enough")
		c.day += 1
	assert_gt(seen, 10)
	c.hours_left = 0.0
	c.roll_car_offers()
	assert_string_contains(c.inspect_offer(0), "hours")


func test_warranty_pays_for_factory_parts():
	garage = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	garage.scene_changer = func(_p): pass
	Session.build.warranty_day = Session.career.day + 3
	Session.build.add_fault(FaultCatalog.for_slot("ignition")[0].id, 100.0)
	assert_false(Session.under_warranty("ignition"), "the dealer wants to know what is wrong")
	Session.build.faults[0].diagnosed = true
	var money := Session.career.money
	assert_string_contains(garage.replace_part("ignition"), "warranty")
	assert_eq(Session.career.money, money)
	assert_eq(Session.build.faults.size(), 0)
	Session.build.add_fault(FaultCatalog.for_slot("ignition")[0].id, 100.0)
	Session.build.faults[0].diagnosed = true
	Session.career.day += 4
	garage.replace_part("ignition")
	assert_lt(Session.career.money, money, "the warranty has run out")


func test_the_car_tab_sells_new_and_used():
	garage = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	garage.scene_changer = func(_p): pass
	garage.select_tab("car")
	garage.inspect_car(0)
	assert_true(Session.career.car_offers[0].inspected)
	await wait_process_frames(2)
	var buys: Array = garage._cars_box.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Buy new") and not b.is_queued_for_deletion())
	assert_eq(buys.size(), 1)
	buys[0].pressed.emit()
	assert_eq(garage.cars_message, "")
	assert_eq(int(Session.career.cars[0].km), 0)


func test_the_sandbox_picks_a_condition():
	Session.enter_sandbox()
	garage = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	garage.pick_model("kanzai_shiro")
	assert_eq(Session.build.km, 0)
	garage.sandbox_condition = "worn"
	garage.pick_model("kanzai_shiro")
	assert_lt(CarAge.engine_factor(Session.build), 0.95)
