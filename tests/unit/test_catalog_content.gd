extends GutTest

const MODEL := "res://data/cars/models/vortek_stinger_gt.tres"
const DT := 1.0 / 120.0

const BOLT_ONS := ["forged_54", "ported_heads", "race_heads", "long_runner", "perf_ignition",
	"t61_turbo", "roots_blower", "stroker_58"]
const ENGINE_UPGRADES := ["forged_54", "stroker_58", "street_cam", "race_cam", "ported_heads",
	"race_heads", "long_runner", "single_plane", "perf_ignition"]
const EXTREME := ["stroker_58", "race_cam", "race_heads", "single_plane", "race_fuel", "t76_turbo",
	"nos_triple", "drag_4spd", "spool_diff", "twin_disc", "ladder_bar", "drag_struts",
	"wheelie_bars", "et_slick"]


func _stock() -> CarBuild:
	return CarBuild.stock(load(MODEL))


## Installs `id` and, for power adders, dials in the part's full boost.
func _with(build: CarBuild, id: String) -> CarBuild:
	var p := PartCatalog.get_part(id)
	assert_eq(build.install(p), "", "install %s" % id)
	if p.slot == "power_adder":
		build.tune.boost_psi = float(p.effects.boost_max_psi)
		build.apply_clamp()
	return build


## Bot pass on a build; asserts the car state stays finite and sane every tick.
func _run_clean(spec: CarSpec, label: String) -> Dictionary:
	var car := CarSim.new(spec)
	var bot := BotDriver.new(1)
	for i in 120:
		car.step(RunInput.make(1.0, true), DT)
	var t := 0.0
	var ok := true
	while car.distance_m < 402.336 and t < 30.0:
		car.step(bot.input_for(car), DT)
		t += DT
		if not (is_finite(car.speed_mps) and is_finite(car.engine_rpm) and car.accel_mps2 > -60.0 and car.accel_mps2 < 60.0):
			ok = false
			break
	assert_true(ok, "%s stays finite and stable (t=%.2f accel=%.1f)" % [label, t, car.accel_mps2])
	return {"et": t, "mph": car.speed_mps * 2.236936}


func test_catalog_complete():
	var all := PartCatalog.all()
	assert_eq(all.size(), Boot.PARTS)
	for m in CarCatalog.all():
		for slot in Part.SLOTS:
			if m.is_electric() and CarModel.NOT_ELECTRIC.has(slot):
				continue
			assert_gte(PartCatalog.for_car(slot, m).size(), 5, "%s: choices for %s" % [m.id, slot])
	for p in all:
		assert_true(p.resource_path.ends_with("/%s/%s.tres" % [p.slot, p.id]), p.resource_path)


func test_part_descriptions_display_fields():
	for p in PartCatalog.all():
		assert_ne(p.display_name, "", p.id)
		assert_gte(p.price, 0, p.id)
		assert_between(p.quality, 1, 3, p.id)
		assert_true(["", "lift", "welder", "engine_hoist"].has(p.required_tool), p.id)


func test_engine_upgrades_add_peak_power():
	var stock_peak := CarBuild.peak_hp(_stock().to_spec())
	for id in ENGINE_UPGRADES:
		var b := _with(_stock(), id)
		b.tune.rev_limiter_rpm = 9000.0
		b.apply_clamp()
		assert_gt(CarBuild.peak_hp(b.to_spec()), stock_peak, id)


func test_power_parts_on_drag_radials_are_not_slower():
	# On street radials extra torque just spins the tyres; on drag radials it has to pay off.
	var base_et: float = BotDriver.run_quarter(CarSim.new(_with(_stock(), "drag_radial").to_spec()), BotDriver.new()).et
	for id in BOLT_ONS:
		var b := _with(_with(_stock(), "drag_radial"), id)
		var et: float = BotDriver.run_quarter(CarSim.new(b.to_spec()), BotDriver.new()).et
		assert_lte(et, base_et + 0.01, "%s: %.3f vs drag-radial base %.3f" % [id, et, base_et])


func test_grippier_tyres_pay_off_with_power():
	var ets := {}
	for tyre in ["street_radial", "drag_radial", "et_slick"]:
		var b := _with(_with(_with(_stock(), "t76_turbo"), "race_fuel"), tyre)
		ets[tyre] = BotDriver.run_quarter(CarSim.new(b.to_spec()), BotDriver.new()).et
	gut.p("T76 on tyres: %s" % ets)
	assert_lt(ets.drag_radial, ets.street_radial)
	assert_lt(ets.et_slick, ets.drag_radial)


func test_every_part_and_extreme_build_runs_clean():
	for p in PartCatalog.all():
		var car := CarCatalog.all().filter(func(m): return p.fits_car(m))
		assert_false(car.is_empty(), p.id + " fits something")
		_run_clean(_with(CarBuild.stock(car[0]), p.id).to_spec(), p.id)
	var b := _stock()
	for id in EXTREME:
		_with(b, id)
	b.tune.nos_jets_hp = PackedFloat32Array([150.0, 150.0, 150.0])
	b.tune.nos_stage_from_gear = PackedInt32Array([1, 2, 3])
	b.tune.rev_limiter_rpm = 7800.0
	b.tune.shift_light_rpm = 7500.0
	b.apply_clamp()
	var r := _run_clean(b.to_spec(), "extreme build")
	gut.p("extreme build: %.3f @ %.1f" % [r.et, r.mph])
	assert_lt(r.et, 11.5)
