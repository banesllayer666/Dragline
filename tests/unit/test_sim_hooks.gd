extends GutTest

const DT := 1.0 / 120.0

var base: CarSpec


func before_each():
	base = load("res://data/cars/vortek_stinger_gt.tres")


func _spec() -> CarSpec:
	return base.duplicate()


func test_defaults_keep_stage1_numbers():
	var r := BotDriver.run_quarter(CarSim.new(base), BotDriver.new())
	assert_almost_eq(r.et, 13.125, 0.05)
	assert_almost_eq(r.mph, 105.6, 0.5)


func test_boost_spools_in():
	var s := _spec()
	s.boost_psi = 10.0
	s.spool_rpm = 4000.0
	assert_eq(s.boost_at(2500.0), 0.0)
	assert_almost_eq(s.boost_at(3500.0), 5.0, 1e-6)
	assert_almost_eq(s.boost_at(5000.0), 10.0, 1e-6)
	assert_almost_eq(s.engine_torque_at(5000.0), s.torque_at(5000.0) * (1.0 + 10.0 / 14.7 * 0.7), 1e-3)
	assert_eq(base.engine_torque_at(5000.0), base.torque_at(5000.0))


func test_boost_makes_it_faster():
	var s := _spec()
	s.boost_psi = 8.0
	s.spool_rpm = 3500.0
	var boosted := BotDriver.run_quarter(CarSim.new(s), BotDriver.new())
	var stock := BotDriver.run_quarter(CarSim.new(base), BotDriver.new())
	assert_gt(boosted.mph, stock.mph + 5.0)


func test_clutch_lock_rate_drops_rpm_faster():
	var soft := _spec()
	var hard := _spec()
	hard.clutch_lock_rpm_s = 6000.0
	var a := CarSim.new(soft)
	var b := CarSim.new(hard)
	for i in 120:
		a.step(RunInput.make(1.0, true), DT)
		b.step(RunInput.make(1.0, true), DT)
	for i in 6:
		a.step(RunInput.make(1.0, false), DT)
		b.step(RunInput.make(1.0, false), DT)
	assert_lt(b.engine_rpm, a.engine_rpm)


func test_weight_transfer_mult_adds_grip():
	var loose := _spec()
	loose.tyre_grip = 1.36
	var planted := loose.duplicate()
	planted.weight_transfer_mult = 1.3
	var r_loose := BotDriver.run_quarter(CarSim.new(loose), BotDriver.new())
	var r_planted := BotDriver.run_quarter(CarSim.new(planted), BotDriver.new())
	assert_lt(r_planted.sixty_ft, r_loose.sixty_ft)


func test_nos_per_gear():
	var s := _spec()
	s.nos_hp_by_gear = PackedFloat32Array([0, 0, 100, 150, 150])
	assert_eq(s.nos_hp_for_gear(4), 150.0)
	assert_eq(s.nos_hp_for_gear(1), 0.0)
	assert_eq(base.nos_hp_for_gear(3), base.nos_hp)
	var car := CarSim.new(s)
	var bot := BotDriver.new(1)
	for i in 120:
		car.step(RunInput.make(1.0, true), DT)
	var seen_2nd := false
	var seen_3rd := false
	for i in 1200:
		car.step(bot.input_for(car), DT)
		if car.gear == 2 and not car.is_shifting and car.engine_rpm > 3500.0:
			seen_2nd = true
			assert_false(car.nos_active, "no NOS jet in 2nd")
		if car.gear == 3 and not car.is_shifting and car.engine_rpm > 3500.0 and car.engine_rpm < 6900.0:
			seen_3rd = true
			assert_true(car.nos_active, "jet on in 3rd")
	assert_true(seen_2nd and seen_3rd)


func _wheelie_run(bars: bool) -> Dictionary:
	var s := _spec()
	s.tyre_grip = 2.0
	s.cg_height_m = 0.9
	s.boost_psi = 15.0
	s.wheelie_bars = bars
	var car := CarSim.new(s)
	var bot := BotDriver.new()
	for i in 120:
		car.step(RunInput.make(1.0, true), DT)
	var saw := false
	while car.distance_m < 402.336 and car.time_s < 40.0:
		car.step(bot.input_for(car), DT)
		saw = saw or car.wheelie
	return {"saw": saw, "et": car.time_s}


func test_wheelie_without_bars_and_not_with():
	var no_bars := _wheelie_run(false)
	var bars := _wheelie_run(true)
	assert_true(no_bars.saw)
	assert_false(bars.saw)
	assert_lt(bars.et, no_bars.et)
