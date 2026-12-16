extends GutTest
## The stage-14 roster: every car is complete, has a place in the lists, and costs about what it can do.


func after_each():
	Session.career = null
	Session.event = null
	Session.reset_to_stock()


func test_at_least_thirty_cars_of_every_kind():
	var models := CarCatalog.all()
	assert_gte(models.size(), 30)
	var listed := 0
	for kind in CarCatalog.CATEGORIES:
		var n := CarCatalog.in_category(kind).size()
		assert_gt(n, 1, kind)
		listed += n
	assert_eq(listed, models.size(), "every car is in a list")
	var names := {}
	for m in models:
		names[m.display_name] = true
		assert_gt(m.price, 0, m.id)
		for slot in m.stock_parts:
			var p := PartCatalog.get_part(m.stock_parts[slot])
			assert_not_null(p, "%s %s" % [m.id, slot])
			if p != null:
				assert_eq(p.slot, slot, m.id)
				assert_true(p.fits(m.engine_family), m.id + " " + slot)
	assert_eq(names.size(), models.size(), "names are how lanes find their car")


func test_dearer_kinds_are_quicker():
	var mean := {}
	for kind in CarCatalog.CATEGORIES:
		var total := 0.0
		for m in CarCatalog.in_category(kind):
			var et: float = BotDriver.run_quarter(CarSim.new(CarBuild.stock(m).to_spec()), BotDriver.new(0)).et
			assert_between(et, 8.0, 17.5, m.id)
			total += et
		mean[kind] = total / CarCatalog.in_category(kind).size()
	assert_lt(mean.Supercar, mean.Sports - 1.0)
	assert_lt(mean.Hypercar, mean.Supercar - 0.2)
	assert_lt(mean.Modern, mean.Classic - 1.0)


func test_every_rival_drives_a_real_model_and_hands_over_that_one():
	var seen := {}
	for rid in ["harlan", "sundown", "minato", "alpenfeld"]:
		for p in AiProfile.for_region(rid):
			assert_not_null(CarCatalog.get_model(p.car), p.id)
			assert_lt(CarCatalog.get_model(p.car_id()).price, 20000, "a pink slip isn't a jackpot: " + p.id)
			assert_eq(p.own_car().model.id, p.car_id())
			assert_eq(p.build().model.id, "vortek_stinger_gt", "race pace is unchanged")
			seen[p.car_id()] = true
	assert_gt(seen.size(), 12)
	Session.start_career("normal", 3)
	Session.career.take_rival_car(AiProfile.get_profile("sho_hayama"))
	assert_eq(Session.career.cars[-1].model, "kanzai_raijin")


func test_race_lanes_show_the_rivals_car():
	Session.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build),
		RaceEvent.ai_entrant(AiProfile.get_profile("wildcard")), 1)
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	await wait_physics_frames(2)
	var others: Array = scene.lane_views.filter(func(v): return v != scene.car_view)
	assert_eq(others[0].model_id, "vortek_hopper")


func test_the_market_is_mostly_cars_you_can_afford():
	Session.start_career("normal", 5)
	var cheap := 0
	var all := 0
	for day in 60:
		Session.career.roll_car_offers()
		for o in Session.career.car_offers:
			all += 1
			cheap += int(CarCatalog.get_model(o.car.model).price <= 10000)
	assert_gt(float(cheap) / all, 0.6)
	assert_lt(cheap, all, "dear ones turn up too")


func test_every_car_has_a_picture_in_its_paint():
	var red := Livery.new()
	for m in CarCatalog.all():
		var tex := CarThumb.texture(m.id, red)
		assert_not_null(tex, m.id)
		if tex == null:
			continue
		assert_between(tex.get_width(), 70, 145, m.id)
		var img := tex.get_image()
		var painted := 0
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				painted += int(c.a > 0.5 and c.r > 0.3 and c.g < c.r * 0.4)
		assert_gt(painted, 250, m.id + " takes paint")
	assert_null(CarThumb.texture("nope"))
