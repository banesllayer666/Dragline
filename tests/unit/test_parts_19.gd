extends GutTest
## Every part has a reason to be bought, by its price or what it does; brands only where they change something; and the dyno
## finds the best mixture and ignition in an hour.


func after_each():
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _p(id: String) -> Part:
	return PartCatalog.get_part(id)


func test_no_brands_where_they_change_nothing():
	for slot in PartLine.ONE_MAKER:
		assert_eq(PartLine.for_slot(slot, "kessler"), PartLine.STANDARD, slot)
	assert_eq(PartLine.for_slot("tyres", "kessler"), "kessler")
	var b := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))
	b.install(_p("titanium_exhaust"), "apex")
	assert_eq(PartLine.part_name(_p("titanium_exhaust"), b.line_of("exhaust")), "Apex Titanium system", "what was bought keeps its name")


func test_every_beaten_part_has_a_reason():
	var ti := _p("titanium_exhaust")
	var zoom := _p("open_zoomies")
	assert_lt(float(ti.effects.exhaust_open), float(_p("long_headers").effects.exhaust_open), "titanium: strong and the quietest")
	assert_lt(float(ti.effects.exhaust_open), float(zoom.effects.exhaust_open))
	assert_eq(ti.required_tool, "lift", "and it needs no welder")
	var cent := _p("centrifugal")
	assert_between(cent.price, _p("t51_turbo").price, _p("t61_turbo").price, "between the small and the middle turbo")
	assert_lt(float(cent.effects.spool_rpm), float(_p("t61_turbo").effects.spool_rpm), "boost sooner than the T61")
	assert_gt(float(cent.effects.boost_max_psi), float(_p("t51_turbo").effects.boost_max_psi), "more than the T51")
	var ecu := _p("race_ecu")
	assert_gte(float(ecu.effects.torque_mult), float(_p("sport_chip").effects.torque_mult), "as much as the chip")
	assert_false(ecu.effects.has("knock_margin"), "without the chip's knocking")
	assert_true(ecu.effects.get("boost_by_gear", false) and ecu.effects.get("timing_by_gear", false), "and both boxes in one")
	var carbon := _p("wheelie_carbon")
	assert_lt(float(carbon.effects.mass_kg), float(_p("wheelie_chromoly").effects.mass_kg))
	assert_lt(carbon.price - _p("wheelie_chromoly").price, 500, "a little more for a little lighter")
	assert_lt(int(Fuel.of(Fuel.RACE).price), int(Fuel.of(Fuel.METHANOL).price), "race fuel: no bigger pump, and not the dearest")
	assert_lt(float(Fuel.of(Fuel.RACE).flow), float(Fuel.of(Fuel.E85).flow))


func test_cooling_has_a_job_in_a_long_night():
	var b := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))
	for id in ["t76_turbo", "race_fuel", "forged_54"]:
		b.install(_p(id))
	b.tune.boost_psi = 18.0
	b.apply_clamp()
	var hot := EngineHeat.final_loss(b)
	b.install(_p("race_cooling"))
	assert_gt(hot, 0.02, "a strong engine loses power in the third round")
	assert_lt(EngineHeat.final_loss(b), hot * 0.6, "a cooling pack keeps most of it")


func test_the_dyno_finds_mixture_and_ignition_in_an_hour():
	Session.start_career("normal", 3)
	var c := Session.career
	var g: Node = load("res://src/garage/garage.tscn").instantiate()
	g.scene_changer = func(_p): pass
	add_child_autofree(g)
	await wait_process_frames(2)
	Session.build.tune.afr = 14.5
	Session.build.tune.ignition_adv_deg = -4.0
	var money := c.money
	var hours := c.hours_left
	assert_eq(g.dyno_tune(), "")
	assert_almost_eq(Session.build.tune.afr, Session.build.best_afr(), 0.05)
	assert_almost_eq(Session.build.tune.ignition_adv_deg, Session.build.best_adv(), 0.5)
	assert_eq(c.money, money - Career.DYNO_RENT, "rented")
	assert_almost_eq(c.hours_left, hours - Career.DYNO_HOURS, 0.001)
	assert_eq(c.records.books.get("Parts and tools", [0, 0])[1], Career.DYNO_RENT)
	c.tools.append("dyno")
	money = c.money
	assert_eq(g.dyno_tune(), "")
	assert_eq(c.money, money, "your own costs nothing but the hour")
