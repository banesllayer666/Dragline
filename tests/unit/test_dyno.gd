extends GutTest

const MODEL := "res://data/cars/models/vortek_stinger_gt.tres"


func _stock_spec() -> CarSpec:
	return CarBuild.stock(load(MODEL)).to_spec()


func _value_at(d: Dictionary, key: String, rpm: float) -> float:
	var i := Array(d.rpm).find(rpm)
	assert_gte(i, 0, "rpm %d sampled" % rpm)
	return d[key][i]


func test_stock_dyno():
	var d := Dyno.run(_stock_spec())
	assert_almost_eq(d.peak_torque_nm, 410.0, 0.01)
	assert_eq(d.peak_torque_rpm, 4000.0)
	assert_between(d.peak_hp, 300.0, 320.0)
	assert_between(d.peak_hp_rpm, 6000.0, 7000.0)


func test_turbo_adds_power_above_spool():
	var b := CarBuild.stock(load(MODEL))
	b.install(PartCatalog.get_part("t61_turbo"))
	b.install(PartCatalog.get_part("race_fuel"))
	b.tune.boost_psi = 12.0
	b.apply_clamp()
	var stock := Dyno.run(_stock_spec())
	var turbo := Dyno.run(b.to_spec())
	assert_almost_eq(_value_at(turbo, "power_hp", 2500.0), _value_at(stock, "power_hp", 2500.0), 0.5)
	assert_gt(_value_at(turbo, "power_hp", 6000.0), _value_at(stock, "power_hp", 6000.0) * 1.4)
	assert_almost_eq(_value_at(turbo, "boost_psi", 6000.0), 12.0, 1e-4)


func test_nos_on_dyno():
	var spec := _stock_spec()
	var plain := Dyno.run(spec)
	var nos := Dyno.run(spec, true)
	assert_almost_eq(_value_at(nos, "power_hp", 5000.0), _value_at(plain, "power_hp", 5000.0) + 75.0, 0.5)
	assert_almost_eq(_value_at(nos, "power_hp", 2500.0), _value_at(plain, "power_hp", 2500.0), 1e-4, "below nos_min_rpm")


func test_sweep_bounds():
	var spec := _stock_spec()
	var d := Dyno.run(spec)
	assert_eq(d.rpm[0], spec.idle_rpm)
	assert_lte(d.rpm[d.rpm.size() - 1], spec.rev_limiter_rpm)
	assert_eq(d.rpm.size(), d.torque_nm.size())
	assert_eq(d.rpm.size(), d.power_hp.size())
	assert_eq(d.rpm.size(), d.boost_psi.size())
