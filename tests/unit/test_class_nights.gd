extends GutTest
## Class nights: two nights a week the strip's bracket is for one kind of car, known in advance, at the full purse.

var c: Career


func before_each():
	ClassNights.enabled = true
	Session.start_career("normal", 11)
	c = Session.career
	c.money = 9000
	c.conditions = Conditions.standard()


func after_each():
	ClassNights.enabled = false
	Session.career = null
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func test_two_nights_a_week_known_in_advance_and_every_kind_comes():
	var seen := {}
	for d in range(1, 57):
		var id := ClassNights.on_day(c, d)
		if id != "":
			seen[id] = true
			assert_true(Career.WEEKDAYS[(d - 1) % 7] in ClassNights.DAYS, "day %d" % d)
	assert_eq(seen.size(), ClassNights.ORDER.size(), "every class comes up in eight weeks")
	assert_eq(ClassNights.coming(c).size(), 4, "this week and the next")
	assert_string_contains(ClassNights.line(c), "Class nights")
	c.world.region = "finals"
	assert_eq(ClassNights.on_day(c, 2), "", "not in the finals")


func test_what_fits():
	var b := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))
	assert_true(ClassNights.fits("street", b))
	assert_false(ClassNights.fits("front", b))
	assert_false(ClassNights.fits("light", b))
	assert_true(ClassNights.fits("front", CarBuild.stock(CarCatalog.get_model("brennwald_kurz"))))
	assert_true(ClassNights.fits("light", CarBuild.stock(CarCatalog.get_model("kanzai_mame"))))
	assert_true(ClassNights.fits("classic", CarBuild.stock(CarCatalog.get_model("vortek_rattler"))))
	for id in ClassNights.ORDER:
		assert_gt(ClassNights.models(id).size(), 3, id)


func _class_day(id: String) -> int:
	for d in range(1, 60):
		if ClassNights.on_day(c, d) == id:
			return d
	return -1


func test_a_car_that_does_not_fit_is_told_what_would():
	c.day = _class_day("front")
	var v := WorldData.venue("harlan_dragway")
	var offers := c.car_offers.duplicate()
	c.car_offers.clear()  # which used cars are on offer depends on the cars in the game: none, so the dealership is named
	var no := c.start_night("bracket", v.id)
	assert_string_contains(no, "front-wheel drive")
	assert_string_contains(no, "dealership")
	c.car_offers = offers
	c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("brennwald_kurz")), Livery.new()))
	assert_string_contains(ClassNights.refusal(c, Session.build, v), "Your Brennwald Kurz fits")
	c.day = _class_day("street")
	assert_eq(ClassNights.refusal(c, Session.build, v), "")


func test_full_purse_and_no_tiring():
	var v := WorldData.venue("harlan_dragway")
	c.bracket_wins = [1, 1, 1] as Array[int]
	c.day = _class_day("street")
	c.bracket_wins = [c.day - 1, c.day - 1, c.day - 1] as Array[int]
	assert_eq(RaceTerms.prize(c, "bracket", v), Career.payout("bracket", 1, 8), "the full purse")
	assert_eq(c.start_night("bracket", v.id), "")
	assert_eq(c.night.get("cls"), "street")
	c.finish_night(1, 8, 3)
	assert_eq(c.bracket_wins.size(), 3, "it doesn't count against the nightly bracket")


func test_the_rivals_come_in_cars_that_fit_at_fitting_times():
	var you := RaceEvent.human_entrant("You", Session.build)
	for id in ClassNights.ORDER:
		var field := ClassNights.field(c, id, "minato", you, func(p): return RaceEvent.ai_entrant(p))
		assert_eq(field.size(), 8)
		for e in field.slice(1):
			var m := CarCatalog.get_model(e.profile.car_id())
			assert_true(ClassNights.fits(id, CarBuild.stock(m)), "%s in a %s" % [id, m.id])
		var quickest: Dictionary = field[1]
		var want := ClassNights.time_of(id, "minato", 7, 8)
		assert_almost_eq(AiDriver.typical_et(quickest.profile, quickest.build.to_spec()), want, 0.12, id)


func test_pacers_are_as_quick_as_they_say():
	for x in ClassNights.PACERS:
		var p := AiProfile.get_profile(x[0])
		assert_almost_eq(AiDriver.typical_et(p, p.build().to_spec()), float(x[1]), 0.03, x[0])


func test_the_race_page_says_it():
	var g: Node = load("res://src/garage/garage.tscn").instantiate()
	g.scene_changer = func(_p): pass
	add_child_autofree(g)
	c.day = _class_day("light")
	Session.venue_id = "harlan_dragway"
	g.open_window("race")
	await wait_process_frames(2)
	var texts: Array = g.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
	assert_true(texts.any(func(t): return t.begins_with("Class night: Under 1,100 kg")), str(texts))
	assert_true(texts.any(func(t): return t.contains("Class nights at the strip")), "the calendar")
