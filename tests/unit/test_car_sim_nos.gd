extends GutTest

const DT := 1.0 / 120.0

var spec: CarSpec


func before_each():
	spec = load("res://data/cars/vortek_stinger_gt.tres")


func _nos_input(shift_up := false) -> RunInput:
	return RunInput.make(1.0, false, shift_up, false, true)


func test_nos_from_3rd_raises_trap_speed_and_cuts_et():
	var nos := BotDriver.run_quarter(CarSim.new(spec), BotDriver.new(3))
	var plain := BotDriver.run_quarter(CarSim.new(spec), BotDriver.new(0))
	gut.p("NOS %.3f @ %.1f vs plain %.3f @ %.1f" % [nos.et, nos.mph, plain.et, plain.mph])
	assert_gt(nos.mph, plain.mph + 3.0)
	assert_lt(nos.et, plain.et)


func test_nos_drains_and_stops():
	var car := CarSim.new(spec)
	var bot := BotDriver.new()
	for i in 120:
		car.step(RunInput.make(1.0, true), DT)
	var guard := 0
	while (car.gear < 4 or car.is_shifting) and guard < 3600:
		car.step(bot.input_for(car), DT)
		guard += 1
	var was_active := false
	for i in 1440:
		car.step(_nos_input(), DT)
		was_active = was_active or car.nos_active
	assert_true(was_active)
	assert_eq(car.nos_remaining_s, 0.0)
	assert_false(car.nos_active)


func test_nos_ignored_below_min_rpm():
	var car := CarSim.new(spec)
	for i in 10:
		car.step(_nos_input(), DT)
		assert_lt(car.engine_rpm, 3000.0)
		assert_false(car.nos_active)
	assert_eq(car.nos_remaining_s, 10.0)


func test_nos_inactive_on_transbrake_and_shifting():
	var car := CarSim.new(spec)
	for i in 120:
		car.step(RunInput.make(1.0, true, false, false, true), DT)
		assert_false(car.nos_active)
	assert_eq(car.nos_remaining_s, 10.0)
	var guard := 0
	while car.engine_rpm < 6600.0 and guard < 2400:
		car.step(_nos_input(), DT)
		guard += 1
	assert_true(car.nos_active, "precondition: NOS on before the shift")
	car.step(_nos_input(true), DT)
	for i in 20:
		car.step(_nos_input(), DT)
		assert_true(car.is_shifting)
		assert_false(car.nos_active)


func test_nos_not_active_on_limiter():
	var car := CarSim.new(spec)
	for i in 120:
		car.step(RunInput.make(1.0, true), DT)
	var limiter_ticks := 0
	for i in 360:
		var rpm_before := car.engine_rpm
		car.step(_nos_input(), DT)
		if rpm_before >= spec.rev_limiter_rpm:
			limiter_ticks += 1
			assert_false(car.nos_active, "NOS on the limiter at tick %d" % i)
	assert_gt(limiter_ticks, 0, "precondition: the run hit the limiter")
