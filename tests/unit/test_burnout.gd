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
	assert_almost_eq(run.car.tyre_c, 35.0 + CarSim.BURNOUT_C_PER_S, 0.5, "from the track's temperature up")
	assert_eq(run.car.tyre_state(), 0, "a second is right for a street tyre on a normal night")
	_steps(run, RunInput.make(1.0, true), 2.0)
	assert_eq(run.car.tyre_state(), 1, "and three are too much")
	assert_almost_eq(run.burnout_s, 3.0, 0.02)
	assert_eq(run.front_m, DragRun.START_FRONT_M, "the car doesn't move in the burnout")
	assert_eq(run.phase, DragRun.Phase.STAGING)


func test_heat_fades():
	var car := CarSim.new(load(STOCK))
	car.tyre_c = 100.0
	for i in 45 * 120:
		car.step(RunInput.make(0.0, false), DT)
	assert_between(car.tyre_c, 65.0, 72.0, "half way back in 45 seconds")


func test_warm_tyres_better_sixty_ft():
	var spec: CarSpec = load(STOCK).duplicate()
	spec.tyre_grip = 1.0  # spins at launch
	var cold := BotDriver.run_quarter(CarSim.new(spec), BotDriver.new())
	var warm_car := CarSim.new(spec)
	warm_car.tyre_c = spec.tyre_opt_c
	var warm := BotDriver.run_quarter(warm_car, BotDriver.new())
	assert_lt(warm.sixty_ft, cold.sixty_ft - 0.02)
	var hot_car := CarSim.new(spec)
	hot_car.tyre_c = spec.tyre_opt_c + 50.0
	var hot := BotDriver.run_quarter(hot_car, BotDriver.new())
	assert_gt(hot.sixty_ft, cold.sixty_ft + 0.02, "greasy tyres are worse than cold ones")


func test_the_window_belongs_to_the_tyre_and_the_night():
	var need := func(tyre: String, track: float) -> float:
		var b := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))
		b.install(PartCatalog.get_part(tyre))
		var night := Conditions.standard()
		night.track_c = track
		var car := CarSim.new(night.apply(b.to_spec()))
		var t := 0.0
		while car.tyre_state() < 0 and t < 10.0:
			car.burnout(DT)
			t += DT
		return t
	assert_gt(need.call("et_slick", 35.0), need.call("drag_radial", 35.0) + 0.5, "slicks want a longer burnout")
	assert_gt(need.call("drag_radial", 12.0), need.call("drag_radial", 35.0) + 1.0, "so does a cold night")
	assert_gt(need.call("street_radial", 35.0), 0.4)


func test_burnout_only_before_beams():
	var run := DragRun.new(load(STOCK), ChristmasTree.TreeType.PRO, 1)
	var guard := 0
	while run.phase == DragRun.Phase.STAGING and guard < 1200:
		run.step(RunInput.make(1.0, false), DT)
		guard += 1
	assert_eq(run.phase, DragRun.Phase.STAGED)
	_steps(run, RunInput.make(1.0, true), 1.0)
	assert_almost_eq(run.car.tyre_c, 35.0, 0.01)
	assert_eq(run.burnout_s, 0.0)
