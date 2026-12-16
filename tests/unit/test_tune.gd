extends GutTest

var build: CarBuild


func before_each():
	build = CarBuild.stock(load("res://data/cars/models/vortek_stinger_gt.tres"))


func _part(id: String) -> Part:
	var p := PartCatalog.get_part(id)
	assert_not_null(p, "part %s exists" % id)
	return p


func _spec_with(field: String, value) -> CarSpec:
	build.tune.set(field, value)
	return build.to_spec()


func test_stock_tune_is_neutral():
	var base: CarSpec = load("res://data/cars/vortek_stinger_gt.tres")
	var s := build.to_spec()
	assert_eq(s.torque_curve, base.torque_curve)
	assert_eq(s.nos_hp, 75.0)
	assert_eq(s.launch_rpm, 5500.0)
	assert_eq(s.tyre_grip, 1.45)
	assert_eq(s.weight_transfer_mult, 1.0)


func test_afr_best_power_at_12_5():
	var best := _spec_with("afr", 12.5).torque_at(5000.0)
	var stock := _spec_with("afr", 12.8).torque_at(5000.0)
	var lean := _spec_with("afr", 14.5).torque_at(5000.0)
	assert_gt(best, stock)
	assert_gt(stock, lean)
	assert_almost_eq(stock, 400.0, 1e-3)


func test_ignition_advance_peaks_then_falls():
	var five := _spec_with("ignition_adv_deg", 5.0).torque_at(5000.0)
	var zero := _spec_with("ignition_adv_deg", 0.0).torque_at(5000.0)
	var retard := _spec_with("ignition_adv_deg", -6.0).torque_at(5000.0)
	assert_gt(five, zero)
	assert_gt(zero, retard)


func test_clamp_after_part_change():
	build.install(_part("t61_turbo"))
	build.tune.boost_psi = 12.0
	build.apply_clamp()
	assert_eq(build.tune.boost_psi, 12.0)
	assert_eq(build.to_spec().boost_psi, 12.0)
	build.remove("power_adder")
	assert_eq(build.tune.boost_psi, 0.0)

	build.install(_part("race_cam"))
	build.tune.rev_limiter_rpm = 7600.0
	build.tune.shift_light_rpm = 7400.0
	build.tune.launch_rpm = 7300.0
	build.apply_clamp()
	assert_eq(build.tune.rev_limiter_rpm, 7200.0, "short block caps it at 7200")
	build.install(_part("stock_cams"))
	assert_eq(build.tune.rev_limiter_rpm, 7000.0)
	assert_lte(build.tune.shift_light_rpm, 7000.0)
	assert_lte(build.tune.launch_rpm, 7000.0)

	build.install(_part("drag_4spd"))
	assert_eq(build.tune.gear_ratios.size(), 4)
	build.install(_part("stock_5spd"))
	assert_eq(build.tune.gear_ratios.size(), 5)
	assert_eq(build.to_spec().gear_count(), 5)


func test_gear_ratios_forced_descending():
	build.tune.gear_ratios = PackedFloat32Array([3.0, 2.0, 2.2, 1.0, 0.7])
	build.apply_clamp()
	var r := build.tune.gear_ratios
	for i in range(1, r.size()):
		assert_lt(r[i], r[i - 1])
	assert_lte(r[2], 1.95 + 1e-5)


func test_final_drive_within_diff_range():
	build.tune.final_drive = 5.0
	build.apply_clamp()
	assert_almost_eq(build.tune.final_drive, 4.10, 1e-5)
	assert_almost_eq(build.to_spec().final_drive, 4.10, 1e-5)


func test_tyre_pressure_off_optimum_loses_grip():
	var opt := _spec_with("tyre_pressure_psi", 0.0)
	var high := _spec_with("tyre_pressure_psi", 30.0)
	assert_lt(high.tyre_grip, opt.tyre_grip)
	assert_gt(high.tyre_radius_m, opt.tyre_radius_m)
	assert_eq(opt.tyre_grip, 1.45)


func test_ballast_moves_weight_rear():
	var s := _spec_with("ballast_kg", 100.0)
	assert_almost_eq(s.mass_kg, 1500.0, 1e-4)
	assert_almost_eq(s.rear_weight_fraction, (1400.0 * 0.48 + 100.0) / 1500.0, 1e-5)


func test_shocks_scale_weight_transfer():
	build.tune.front_shock = 10
	build.tune.rear_shock = 10
	assert_almost_eq(build.to_spec().weight_transfer_mult, 1.1, 1e-5)


func test_nos_stages_per_gear():
	build.install(_part("nos_dual"))
	build.tune.nos_jets_hp = PackedFloat32Array([70.0, 80.0])
	build.tune.nos_stage_from_gear = PackedInt32Array([1, 3])
	build.apply_clamp()
	var s := build.to_spec()
	assert_eq(s.nos_hp_by_gear, PackedFloat32Array([70, 70, 150, 150, 150]))
	assert_eq(s.nos_capacity_s, 8.5)


func test_nos_jets_clamped_to_kit():
	build.tune.nos_jets_hp = PackedFloat32Array([400.0, 50.0])
	build.apply_clamp()
	assert_eq(build.tune.nos_jets_hp, PackedFloat32Array([100.0]))


func test_no_nos_kit_no_nos():
	build.remove("nos")
	assert_eq(build.tune.nos_jets_hp.size(), 0)
	assert_eq(build.to_spec().nos_hp_for_gear(3), 0.0)


func test_fuel_system_caps_power():
	build.install(_part("t76_turbo"))
	build.tune.boost_psi = 22.0
	build.apply_clamp()
	var s := build.to_spec()
	var peak := 0.0
	var rpm := s.idle_rpm
	while rpm <= s.rev_limiter_rpm:
		peak = maxf(peak, s.engine_torque_at(rpm) * rpm / 7120.9)
		rpm += 50.0
	assert_between(peak, 420.0, 500.0, "past the pump's limit little comes through")


func test_to_spec_never_mutates_stored_tune():
	build.tune.boost_psi = 30.0  # no turbo installed
	build.to_spec()
	assert_eq(build.tune.boost_psi, 30.0)
	assert_eq(build.to_spec().boost_psi, 0.0)
