extends GutTest
## Regression tests for the stage-2 final review findings.

const MODEL := "res://data/cars/models/vortek_stinger_gt.tres"
const SAVE := "user://test_review_fixes.json"
const DT := 1.0 / 120.0


func _stock() -> CarBuild:
	return CarBuild.stock(load(MODEL))


func after_each():
	for p in [SAVE, SAVE + ".bad"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	Session.save_path = Session.DEFAULT_SAVE
	Session.load_warning = ""
	Session.reset_to_stock()


func test_same_size_gearbox_swap_applies_new_ratios():
	var b := _stock()
	b.install(PartCatalog.get_part("close_ratio_5"))
	assert_almost_eq(b.to_spec().gear_ratios[0], 2.95, 1e-5)


func test_install_order_does_not_change_the_car():
	var a := _stock()
	a.install(PartCatalog.get_part("close_ratio_5"))
	var b := _stock()
	b.install(PartCatalog.get_part("drag_4spd"))
	b.install(PartCatalog.get_part("close_ratio_5"))
	assert_eq(a.to_spec().gear_ratios, b.to_spec().gear_ratios)
	assert_eq(a.tune.to_dict(), b.tune.to_dict())


func test_nos_refit_and_upgrade_get_working_jets():
	var b := _stock()
	b.remove("nos")
	b.install(PartCatalog.get_part("nos_single"))
	assert_eq(b.tune.nos_jets_hp, PackedFloat32Array([75.0]))
	b.install(PartCatalog.get_part("nos_triple"))
	assert_eq(b.tune.nos_jets_hp, PackedFloat32Array([75.0, 75.0, 75.0]))
	assert_eq(b.tune.nos_stage_from_gear, PackedInt32Array([1, 2, 3]))


func test_new_tyres_start_at_their_optimum_pressure():
	var b := _stock()
	b.tune.tyre_pressure_psi = 18.0
	b.install(PartCatalog.get_part("et_slick"))
	assert_eq(b.tune.tyre_pressure_psi, 0.0)
	assert_almost_eq(b.to_spec().tyre_grip, 2.02, 1e-5)


func test_ratios_never_below_floor():
	var b := _stock()
	b.tune.gear_ratios = PackedFloat32Array([0.5, 0.5, 0.5, 0.5, 0.5])
	b.apply_clamp()
	for r in b.tune.gear_ratios:
		assert_gte(r, 0.5 - 1e-5)
	for i in range(1, 5):
		assert_lt(b.tune.gear_ratios[i], b.tune.gear_ratios[i - 1])


func test_tyre_pressure_below_minimum_means_optimum():
	var b := _stock()
	b.tune.tyre_pressure_psi = 7.5
	b.apply_clamp()
	assert_eq(b.tune.tyre_pressure_psi, 0.0)
	b.tune.tyre_pressure_psi = 0.5
	b.apply_clamp()
	assert_eq(b.tune.tyre_pressure_psi, 0.0)


func test_fuel_cap_holds_with_a_raised_limiter():
	var b := _stock()
	for id in ["forged_54", "race_cam", "race_heads", "single_plane", "t76_turbo"]:
		b.install(PartCatalog.get_part(id))
	b.tune.boost_psi = 22.0
	b.tune.rev_limiter_rpm = 7600.0
	b.apply_clamp()
	var held: float = Dyno.run(b.to_spec()).peak_hp
	b.install(PartCatalog.get_part("methanol_fuel"))
	assert_lt(held, Dyno.run(b.to_spec()).peak_hp * 0.75, "starved")


func _wheelie_car() -> CarSim:
	var s: CarSpec = load("res://data/cars/vortek_stinger_gt.tres").duplicate()
	s.tyre_grip = 2.0
	s.cg_height_m = 0.9
	s.boost_psi = 15.0
	return CarSim.new(s)


func test_wheelie_state_does_not_flicker():
	var car := _wheelie_car()
	var bot := BotDriver.new(1)
	for i in 120:
		car.step(RunInput.make(1.0, true), DT)
	var nos_toggles := 0
	var was := false
	var nos_was := false
	var ticks := 0
	var stretch := 0
	var shortest := 1 << 30
	while car.distance_m < 402.336 and car.time_s < 40.0:
		car.step(bot.input_for(car), DT)
		if car.wheelie:
			stretch += 1
		elif was:
			shortest = mini(shortest, stretch)
			stretch = 0
		if car.nos_active != nos_was and not car.is_shifting:
			nos_toggles += 1
		was = car.wheelie
		nos_was = car.nos_active
		if car.wheelie:
			ticks += 1
	assert_gt(ticks, 0, "precondition: it wheelies")
	# Each lift lasts at least WHEELIE_MIN_S (30 ticks): the driver pedals it, no tick-to-tick flicker.
	assert_gte(shortest, 29, "shortest wheelie %d ticks" % shortest)
	assert_lt(nos_toggles, 20, "NOS toggled %d times" % nos_toggles)


func test_rejected_save_is_kept_aside():
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "model": "vortek_stinger_gt", "parts": {"intake": "gone"}, "tune": {}}))
	f.close()
	assert_false(Session.load_build(SAVE))
	assert_true(FileAccess.file_exists(SAVE + ".bad"))
	assert_false(FileAccess.file_exists(SAVE))
	assert_ne(Session.load_warning, "")


func test_wrongly_typed_version_or_model_is_rejected_quietly():
	for d in [{"version": "1"}, {"version": 1, "model": 7, "parts": {}, "tune": {}}]:
		assert_false(Session.build_from_dict(d))


func test_garage_shows_load_warning_and_takes_focus():
	Session.load_warning = "Saved build couldn't be loaded - using stock"
	Session.loaded_from_disk = true
	var g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	assert_true(g.summary_lines().has("! Saved build couldn't be loaded - using stock"))
	await wait_process_frames(2)
	assert_not_null(g.get_viewport().gui_get_focus_owner(), "a gamepad can drive the garage")


func test_log_tab_shows_afr_and_wheelies():
	var log := DataLog.new()
	for i in 10:
		log.t_s.append(i / 20.0); log.rpm.append(3000 + i * 100); log.speed_mph.append(i)
		log.boost_psi.append(0.0); log.afr.append(12.8); log.distance_m.append(i)
		log.gear.append(1); log.wheelspin.append(false); log.nos.append(false); log.wheelie.append(i > 4)
	Session.last_log = log
	Session.loaded_from_disk = true
	var g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.select_tab("log")
	assert_true(g.log_message().contains("AFR 12.8"), g.log_message())
	assert_true(g.log_message().contains("wheelie"), g.log_message())
	Session.last_log = null
