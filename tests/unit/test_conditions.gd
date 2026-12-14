extends GutTest

const STOCK := "res://data/cars/vortek_stinger_gt.tres"


func _night(air: float, hum: float, alt: float, track: float) -> Conditions:
	var c := Conditions.standard()
	c.air_c = air
	c.humidity_pct = hum
	c.altitude_m = alt
	c.track_c = track
	return c


func _et(spec: CarSpec) -> float:
	return BotDriver.run_quarter(CarSim.new(spec), BotDriver.new()).et


func test_standard_is_neutral():
	var c := Conditions.standard()
	assert_almost_eq(c.air_density_ratio(), 1.0, 1e-9)
	assert_almost_eq(c.power_factor(0.0), 1.0, 1e-9)
	assert_almost_eq(c.power_factor(15.0), 1.0, 1e-9)
	assert_almost_eq(c.grip_factor(), 1.0, 1e-9)
	var spec: CarSpec = load(STOCK)
	assert_eq(_et(c.apply(spec)), _et(spec))


func test_hot_humid_high_less_power():
	var c := _night(35.0, 90.0, 1500.0, 40.0)
	assert_lt(c.air_density_ratio(), 0.85)
	assert_lt(c.power_factor(0.0), c.power_factor(15.0))
	assert_lt(c.power_factor(15.0), 1.0)


func test_cold_dense_more_power():
	var c := _night(5.0, 20.0, 0.0, 35.0)
	assert_gt(c.air_density_ratio(), 1.04)
	assert_gt(c.power_factor(0.0), 1.04)


func test_grip_rules():
	assert_almost_eq(_night(20, 50, 0, 25).grip_factor(), 0.97, 1e-6)
	assert_almost_eq(_night(20, 50, 0, 0).grip_factor(), 0.85, 1e-6)
	assert_almost_eq(_night(20, 50, 0, 60).grip_factor(), 0.94, 1e-6)
	assert_almost_eq(Conditions.standard().street().grip_factor(), 0.88, 1e-6)
	var wet := Conditions.standard().street()
	wet.wet = true
	assert_almost_eq(wet.grip_factor(), 0.88 * 0.55, 1e-6)


func test_roll_ranges_and_determinism():
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var wet := 0
	for i in 1000:
		var c := Conditions.roll(rng)
		assert_between(c.air_c, 5.0, 35.0)
		assert_between(c.humidity_pct, 20.0, 90.0)
		assert_between(c.track_c - c.air_c, 0.0, 15.0)
		assert_true(c.prepped)
		if c.wet:
			wet += 1
	assert_between(wet, 100, 200)
	var a := RandomNumberGenerator.new()
	a.seed = 4
	var b := RandomNumberGenerator.new()
	b.seed = 4
	assert_eq(Conditions.roll(a).to_dict(), Conditions.roll(b).to_dict())


func test_dict_roundtrip_and_bad():
	var c := _night(12.5, 33.0, 200.0, 20.0)
	c.wet = true
	c.prepped = false
	var back := Conditions.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.to_dict(), c.to_dict())
	assert_null(Conditions.from_dict({"air_c": "hot"}))
	assert_null(Conditions.from_dict(null))


func test_summary():
	assert_eq(Conditions.standard().summary(), "20°C 50% 0m, track 35°C, prepped, dry")


func test_hot_night_slower_quarter():
	var spec: CarSpec = load(STOCK)
	assert_gt(_et(_night(35.0, 90.0, 0.0, 40.0).apply(spec)), _et(spec) + 0.05)


func test_apply_does_not_touch_original():
	var spec: CarSpec = load(STOCK)
	var grip := spec.tyre_grip
	_night(35.0, 90.0, 1500.0, 10.0).apply(spec)
	assert_eq(spec.tyre_grip, grip)
