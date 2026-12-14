extends GutTest

const DT := 1.0 / 120.0

var spec: CarSpec
var car: CarSim


func before_each():
	spec = load("res://data/cars/vortek_stinger_gt.tres")
	car = CarSim.new(spec)


func _ticks(c: CarSim, input: RunInput, n: int) -> void:
	for i in n:
		c.step(input, DT)


## Transbrake for 1 s, then full throttle without shifting until rpm >= target.
func _launch_until_rpm(c: CarSim, rpm: float) -> void:
	_ticks(c, RunInput.make(1.0, true), 120)
	var guard := 0
	while c.engine_rpm < rpm and guard < 2400:
		c.step(RunInput.make(1.0, false), DT)
		guard += 1


## Drives with the bot until the car is settled in `gear` (shift finished + 0.3 s).
func _bot_into_gear(c: CarSim, gear: int) -> void:
	var bot := BotDriver.new()
	_ticks(c, RunInput.make(1.0, true), 120)
	var guard := 0
	while (c.gear < gear or c.is_shifting) and guard < 3600:
		c.step(bot.input_for(c), DT)
		guard += 1
	_ticks(c, RunInput.make(1.0, false), 36)


func test_transbrake_revs_to_launch_rpm_without_moving():
	_ticks(car, RunInput.make(1.0, true), 240)
	assert_almost_eq(car.engine_rpm, spec.launch_rpm, 1.0)
	assert_eq(car.speed_mps, 0.0)
	assert_eq(car.distance_m, 0.0)


func test_full_quarter_with_bot_is_plausible():
	var r := BotDriver.run_quarter(car, BotDriver.new())
	gut.p("bot quarter: et=%.3f 60ft=%.3f mph=%.1f spun=%s gear=%d" % [r.et, r.sixty_ft, r.mph, r.spun, car.gear])
	assert_between(r.et, 12.0, 15.5)
	assert_gte(car.gear, 4)


func test_deterministic():
	var a := CarSim.new(spec)
	var b := CarSim.new(spec)
	var bot := BotDriver.new()
	_ticks(a, RunInput.make(1.0, true), 120)
	_ticks(b, RunInput.make(1.0, true), 120)
	for i in 2000:
		a.step(bot.input_for(a), DT)
		b.step(bot.input_for(b), DT)
	assert_eq(a.distance_m, b.distance_m)
	assert_eq(a.speed_mps, b.speed_mps)
	assert_eq(a.engine_rpm, b.engine_rpm)


func test_rev_limiter_holds():
	_ticks(car, RunInput.make(1.0, true), 120)
	var max_rpm := 0.0
	for i in 600:
		car.step(RunInput.make(1.0, false), DT)
		max_rpm = maxf(max_rpm, car.engine_rpm)
	assert_lte(max_rpm, 7000.0 + 120.0)
	assert_true(car.limiter_hit)
	assert_eq(car.gear, 1)


func test_shift_cuts_drive_for_shift_time():
	_bot_into_gear(car, 2)
	var guard := 0
	while car.engine_rpm < 6600.0 and guard < 2400:
		car.step(RunInput.make(1.0, false), DT)
		guard += 1
	assert_false(car.wheelspin, "precondition: tyres hooked before the shift")
	car.step(RunInput.make(1.0, false, true), DT)
	assert_true(car.is_shifting)
	for k in range(1, 41):
		car.step(RunInput.make(1.0, false), DT)
		var elapsed := k * DT
		if elapsed < 0.249:
			assert_eq(car.gear, 2, "still in 2nd at %.3f s" % elapsed)
			if k >= 5:
				assert_lte(car.accel_mps2, 1e-3, "no drive during shift at %.3f s" % elapsed)
		elif elapsed >= 0.26:
			assert_eq(car.gear, 3, "in 3rd at %.3f s" % elapsed)


func test_shift_ignored_while_shifting():
	_launch_until_rpm(car, 6600.0)
	car.step(RunInput.make(1.0, false, true), DT)
	car.step(RunInput.make(1.0, false, true), DT)
	_ticks(car, RunInput.make(1.0, false), 40)
	assert_eq(car.gear, 2)
	assert_eq(car.shift_log.size(), 1)


func test_up_and_down_same_tick_only_up():
	_bot_into_gear(car, 2)
	assert_eq(car.gear, 2)
	car.step(RunInput.make(1.0, false, true, true), DT)
	_ticks(car, RunInput.make(1.0, false), 40)
	assert_eq(car.gear, 3)


func test_downshift_refused_over_limiter():
	_launch_until_rpm(car, 6600.0)
	car.step(RunInput.make(1.0, false, true), DT)
	_ticks(car, RunInput.make(1.0, false), 40)
	assert_eq(car.gear, 2)
	var guard := 0
	while car.engine_rpm < 6600.0 and guard < 2400:
		car.step(RunInput.make(1.0, false), DT)
		guard += 1
	car.step(RunInput.make(1.0, false, false, true), DT)
	_ticks(car, RunInput.make(1.0, false), 40)
	assert_eq(car.gear, 2)
	assert_eq(car.shift_log.size(), 1)


func test_shift_quality_early():
	_launch_until_rpm(car, 5000.0)
	car.step(RunInput.make(1.0, false, true), DT)
	assert_eq(car.shift_log[-1].quality, "early")


func test_shift_quality_perfect():
	_launch_until_rpm(car, 6600.0)
	car.step(RunInput.make(1.0, false, true), DT)
	assert_eq(car.shift_log[-1].quality, "perfect")
	assert_eq(car.shift_log[-1].from_gear, 1)
	assert_eq(car.shift_log[-1].to_gear, 2)


func test_shift_quality_over_rev():
	_ticks(car, RunInput.make(1.0, true), 120)
	var guard := 0
	while not car.limiter_hit and guard < 2400:
		car.step(RunInput.make(1.0, false), DT)
		guard += 1
	car.step(RunInput.make(1.0, false, true), DT)
	assert_eq(car.shift_log[-1].quality, "over_rev")


func test_shift_light():
	_launch_until_rpm(car, 6400.0)
	assert_true(car.shift_light_on())
	var fresh := CarSim.new(spec)
	assert_false(fresh.shift_light_on())


func test_half_throttle_half_torque():
	var a := CarSim.new(spec)
	var b := CarSim.new(spec)
	_bot_into_gear(a, 3)
	_bot_into_gear(b, 3)
	var va := a.speed_mps
	var vb := b.speed_mps
	_ticks(a, RunInput.make(0.5, false), 60)
	_ticks(b, RunInput.make(1.0, false), 60)
	var ratio := (a.speed_mps - va) / (b.speed_mps - vb)
	gut.p("half/full speed gain ratio: %.3f" % ratio)
	assert_between(ratio, 0.35, 0.65)


func test_low_grip_high_launch_spins():
	var low_spec: CarSpec = spec.duplicate()
	low_spec.tyre_grip = 0.6
	low_spec.launch_rpm = 7000.0
	var low := BotDriver.run_quarter(CarSim.new(low_spec), BotDriver.new())
	var normal := BotDriver.run_quarter(CarSim.new(spec), BotDriver.new())
	gut.p("60ft low-grip %.3f vs default %.3f" % [low.sixty_ft, normal.sixty_ft])
	assert_true(low.spun)
	assert_gt(low.sixty_ft, normal.sixty_ft)


func test_rpm_never_below_idle_off_transbrake():
	_ticks(car, RunInput.make(0.0, true), 60)
	for i in 240:
		car.step(RunInput.make(0.0, false), DT)
		assert_gte(car.engine_rpm, spec.idle_rpm, "coasting at tick %d" % i)
	var from_idle := CarSim.new(spec)
	for i in 120:
		from_idle.step(RunInput.make(1.0, false), DT)
		assert_gte(from_idle.engine_rpm, spec.idle_rpm, "launch off idle at tick %d" % i)


func test_downshift_accepted_when_safe():
	_bot_into_gear(car, 4)
	var shifts := car.shift_log.size()
	car.step(RunInput.make(1.0, false, false, true), DT)
	_ticks(car, RunInput.make(1.0, false), 40)
	assert_eq(car.gear, 3)
	assert_eq(car.shift_log.size(), shifts + 1)
	assert_eq(car.shift_log[-1].quality, "down")
	assert_lt(car.engine_rpm, spec.rev_limiter_rpm)


func test_up_and_down_same_tick_in_top_gear_ignored():
	_bot_into_gear(car, 5)
	var shifts := car.shift_log.size()
	car.step(RunInput.make(1.0, false, true, true), DT)
	_ticks(car, RunInput.make(1.0, false), 40)
	assert_eq(car.gear, 5)
	assert_eq(car.shift_log.size(), shifts)


## Pins the tuned starter car (Task 9). Change these numbers only on purpose, with the playtest log.
func test_starter_car_tuning_pinned():
	var r := BotDriver.run_quarter(car, BotDriver.new())
	assert_almost_eq(r.et, 13.125, 0.05)
	assert_almost_eq(r.sixty_ft, 2.11, 0.03)
	assert_almost_eq(r.mph, 105.6, 0.5)
	assert_false(r.spun, "the tuned launch hooks at full throttle")


func test_launch_rpm_matters_on_a_poor_surface():
	# Below ~1.4 grip first-gear torque breaks the tyres loose: launch rpm decides how badly.
	var soft: CarSpec = spec.duplicate()
	soft.tyre_grip = 1.36
	soft.launch_rpm = 3500.0
	var hot: CarSpec = soft.duplicate()
	hot.launch_rpm = 4500.0
	var r_soft := BotDriver.run_quarter(CarSim.new(soft), BotDriver.new())
	var r_hot := BotDriver.run_quarter(CarSim.new(hot), BotDriver.new())
	assert_true(r_hot.spun)
	assert_gt(r_hot.sixty_ft, r_soft.sixty_ft + 0.1)


func test_poorly_prepped_surface_is_slower():
	var poor: CarSpec = spec.duplicate()
	poor.tyre_grip = 1.3
	var r_poor := BotDriver.run_quarter(CarSim.new(poor), BotDriver.new())
	var r := BotDriver.run_quarter(car, BotDriver.new())
	assert_true(r_poor.spun)
	assert_gt(r_poor.et, r.et + 0.3)


func test_slip_model_stable_at_high_grip():
	var grippy: CarSpec = spec.duplicate()
	grippy.tyre_grip = 6.0
	var c := CarSim.new(grippy)
	var bot := BotDriver.new()
	for i in 120:
		c.step(RunInput.make(1.0, true), DT)
	for i in 900:
		c.step(bot.input_for(c), DT)
		assert_between(c.accel_mps2, -30.0, 30.0, "accel blew up at tick %d" % i)
	var mid: CarSpec = spec.duplicate()
	mid.tyre_grip = 3.0
	var r6 := BotDriver.run_quarter(CarSim.new(grippy), BotDriver.new())
	var r3 := BotDriver.run_quarter(CarSim.new(mid), BotDriver.new())
	assert_lte(r6.et, r3.et + 0.01, "more grip must never be slower")
