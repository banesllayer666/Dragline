extends GutTest
## Design intent for the stage-2 catalogue, measured with the scripted bot (full throttle,
## shifts at the shift light). Change part numbers, not these ranges, unless the design changes.

const MODEL := "res://data/cars/models/vortek_stinger_gt.tres"
const STREET := ["street_cam", "ported_heads", "long_runner", "perf_ignition", "drag_radial"]
const TURBO_STREET := STREET + ["t61_turbo", "high_flow_fuel", "drag_shocks"]
const RACE := ["stroker_58", "race_cam", "race_heads", "single_plane", "race_fuel", "t76_turbo",
	"nos_triple", "drag_4spd", "spool_diff", "twin_disc", "ladder_bar", "drag_struts",
	"wheelie_bars", "et_slick"]


func _build(ids: Array) -> CarBuild:
	var b := CarBuild.stock(load(MODEL))
	for id in ids:
		var p := PartCatalog.get_part(id)
		assert_eq(b.install(p), "", id)
		if p.slot == "power_adder":
			b.tune.boost_psi = float(p.effects.boost_max_psi)
	b.apply_clamp()
	return b


func _race_build() -> CarBuild:
	var b := _build(RACE)
	b.tune.nos_jets_hp = PackedFloat32Array([150.0, 150.0, 150.0])
	b.tune.nos_stage_from_gear = PackedInt32Array([1, 2, 3])
	b.tune.rev_limiter_rpm = 7800.0
	b.tune.shift_light_rpm = 7500.0
	b.apply_clamp()
	return b


func _quarter(b: CarBuild, nos_from := 0) -> Dictionary:
	var r := BotDriver.run_quarter(CarSim.new(b.to_spec()), BotDriver.new(nos_from))
	return r


func test_report():
	var builds := {"stock": _build([]), "street": _build(STREET), "turbo street": _build(TURBO_STREET),
		"race": _race_build()}
	for k in builds:
		var r := _quarter(builds[k], 1 if k == "race" else 0)
		gut.p("%-13s %.3f @ %.1f  60ft %.3f  peak %d hp" % [k, r.et, r.mph, r.sixty_ft,
			roundi(Dyno.run(builds[k].to_spec()).peak_hp)])
	assert_true(true)


func test_stock_unchanged():
	assert_almost_eq(_quarter(_build([])).et, 13.125, 0.05)


func test_bolt_on_street_build():
	assert_between(_quarter(_build(STREET)).et, 12.0, 12.6)


func test_turbo_street_build():
	assert_between(_quarter(_build(TURBO_STREET)).et, 11.3, 12.2)


func test_full_race_build():
	var r := _quarter(_race_build(), 1)
	assert_true(is_finite(r.et))
	assert_between(r.et, 8.0, 10.0)


func test_slicks_need_pressure():
	var hot := _build(["t76_turbo", "race_fuel", "et_slick"])
	var ok_et: float = _quarter(hot).et
	hot.tune.tyre_pressure_psi = 30.0
	hot.apply_clamp()
	assert_lt(ok_et, _quarter(hot).et)


func test_gearing_matters():
	var short := _build([])
	short.tune.final_drive = 4.10
	short.apply_clamp()
	var tall := _build([])
	tall.tune.final_drive = 3.27
	tall.apply_clamp()
	assert_gt(absf(_quarter(short).sixty_ft - _quarter(tall).sixty_ft), 0.05)
