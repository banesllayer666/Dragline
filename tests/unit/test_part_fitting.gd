extends GutTest
## Engine parts fit one engine family, some rear-axle parts one kind of axle, everything else every car.


func after_each():
	Session.career = null
	Session.reset_to_stock()


func _stock(id: String) -> CarBuild:
	return CarBuild.stock(CarCatalog.get_model(id))


func _part(id: String) -> Part:
	return PartCatalog.get_part(id)


func test_engine_parts_fit_their_own_family():
	assert_eq(_stock("vortek_stinger_gt").install(_part("race_cam")), "")
	assert_string_contains(_stock("kanzai_shiro").install(_part("race_cam")), "Made for the Vortek engine")
	assert_eq(_stock("kanzai_shiro").install(_part("k6_cams_3")), "")
	assert_string_contains(_stock("corvara_zenit").install(_part("k6_cams_3")), "exotic engine")
	for slot in ["short_block", "cams", "heads", "intake"]:
		for p in PartCatalog.all():
			if p.slot == slot:
				assert_eq(p.engine_families.size(), 1, p.id)


func test_axle_parts_need_the_right_axle():
	assert_eq(_stock("vortek_hopper").install(_part("ladder_bar")), "")
	assert_string_contains(_stock("kanzai_raijin").install(_part("ladder_bar")), "live rear axle")
	assert_eq(_stock("kanzai_raijin").install(_part("drag_irs")), "")
	assert_string_contains(_stock("vortek_hopper").install(_part("drag_irs")), "independent rear suspension")


func test_bolt_ons_fit_everything():
	for id in ["t61_turbo", "nos_dual", "et_slick", "six_speed", "wheelie_bars", "race_fuel", "twin_disc"]:
		for m in CarCatalog.all():
			assert_eq(_part(id).fits_car(m), not (m.is_electric() and CarModel.NOT_ELECTRIC.has(_part(id).slot)), "%s on %s" % [id, m.id])


func test_dearer_parts_of_a_family_make_more_torque():
	for m in ["vortek_stinger_gt", "kanzai_shiro", "brennwald_kurz", "corvara_zenit"]:
		for slot in ["short_block", "heads", "cams", "intake"]:
			var list := PartCatalog.for_car(slot, CarCatalog.get_model(m))
			assert_gt(float(list[-1].effects.get("torque_mult", 1.0)), float(list[0].effects.get("torque_mult", 1.0)) + 0.04, "%s %s" % [m, slot])


## Cars saved before engine families had V8 parts in everything.
func test_an_old_save_gets_its_own_familys_parts():
	var b := _stock("kanzai_shiro")
	var d := CarSave.to_dict(b, Livery.new())
	d.parts.merge({"short_block": "stock_short_block", "cams": "race_cam", "heads": "race_heads", "intake": "stock_intake", "suspension_rear": "ladder_bar"}, true)
	d.wear = {"cams": 40.0}
	var got := CarSave.parse(d)
	assert_not_null(got)
	if got != null:
		assert_eq(got.parts.short_block.id, "k6_short_block")
		assert_gt(got.parts.cams.price, 0, "an upgrade stays an upgrade")
		for slot in got.parts:
			assert_true(got.parts[slot].fits_car(got.model), slot)
		assert_eq(got.wear.cams, 40.0)


func test_a_rivals_own_car_keeps_its_upgrades():
	var b := AiProfile.get_profile("sho_hayama").own_car()
	assert_eq(b.model.engine_family, "kanzai_i6")
	assert_gt(b.parts.heads.price, 0)


func test_the_market_sells_parts_for_the_cars_you_own():
	Session.start_career("normal", 4)
	Session.career.cars = [CarSave.to_dict(_stock("kanzai_shiro"), Livery.new())] as Array[Dictionary]
	var families := {}
	for day in 40:
		Session.career.roll_used_offers()
		for o in Session.career.used_offers:
			for f in _part(o.part).engine_families:
				families[f] = true
	assert_true(families.has("vortek_v8") and families.has("kanzai_i6"), str(families))
	assert_false(families.has("exotic_v12"))
