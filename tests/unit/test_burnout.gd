extends GutTest

const DT := 1.0 / 120.0
const STOCK := "res://data/cars/vortek_stinger_gt.tres"


func _steps(run: DragRun, input: RunInput, seconds: float) -> void:
	for i in roundi(seconds * 120.0):
		run.step(input, DT)


func test_burnout_heats_tyres():
	var run := DragRun.new(load(STOCK), ChristmasTree.TreeType.PRO, 1)
	_steps(run, RunInput.make(1.0, true), 1.0)
	assert_true(run.car.wheelspin, "tyres spin in the burnout")
	assert_almost_eq(run.car.tyre_heat, 0.5, 0.02)
	_steps(run, RunInput.make(1.0, true), 1.5)
	assert_almost_eq(run.car.tyre_heat, 1.0, 1e-6)
	assert_almost_eq(run.burnout_s, 2.5, 0.02)
	assert_eq(run.front_m, DragRun.START_FRONT_M, "the car doesn't move in the burnout")
	assert_eq(run.phase, DragRun.Phase.STAGING)


func test_heat_fades():
	var car := CarSim.new(load(STOCK))
	car.tyre_heat = 1.0
	for i in 45 * 120:
		car.step(RunInput.make(0.0, false), DT)
	assert_almost_eq(car.tyre_heat, 0.5, 0.01)


func test_warm_tyres_better_sixty_ft():
	var spec: CarSpec = load(STOCK).duplicate()
	spec.tyre_grip = 1.0  # spins at launch
	var cold := BotDriver.run_quarter(CarSim.new(spec), BotDriver.new())
	var warm_car := CarSim.new(spec)
	warm_car.tyre_heat = 1.0
	var warm := BotDriver.run_quarter(warm_car, BotDriver.new())
	assert_lt(warm.sixty_ft, cold.sixty_ft - 0.02)


func test_burnout_only_before_beams():
	var run := DragRun.new(load(STOCK), ChristmasTree.TreeType.PRO, 1)
	var guard := 0
	while run.phase == DragRun.Phase.STAGING and guard < 1200:
		run.step(RunInput.make(1.0, false), DT)
		guard += 1
	assert_eq(run.phase, DragRun.Phase.STAGED)
	_steps(run, RunInput.make(1.0, true), 1.0)
	assert_eq(run.car.tyre_heat, 0.0)
	assert_eq(run.burnout_s, 0.0)
