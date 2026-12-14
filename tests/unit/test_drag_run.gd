extends GutTest

const DT := 1.0 / 120.0

var spec: CarSpec


func before_each():
	spec = load("res://data/cars/vortek_stinger_gt.tres")


func _new_run(seed := 1, tree_type := ChristmasTree.TreeType.PRO) -> DragRun:
	return DragRun.new(spec, tree_type, seed)


## Creeps (throttle, no transbrake) until staged, then stops creeping.
func _stage(run: DragRun) -> void:
	var guard := 0
	while run.phase == DragRun.Phase.STAGING and guard < 1200:
		run.step(RunInput.make(1.0, false), DT)
		guard += 1


## Stage, arm the tree, hold the transbrake until `release_offset_s` relative to green,
## then drive with the bot until finished (or 30 s).
func _full_run(run: DragRun, release_offset_s := 0.0, bot := BotDriver.new()) -> void:
	_stage(run)
	run.step(RunInput.make(1.0, true), DT)
	assert_eq(run.phase, DragRun.Phase.TREE)
	var release_at := run.tree.green_time_s() + release_offset_s
	while run.time_s < release_at:
		run.step(RunInput.make(1.0, true), DT)
	var guard := 0
	while run.phase != DragRun.Phase.FINISHED and guard < 3600:
		run.step(bot.input_for(run.car), DT)
		guard += 1


func test_starts_behind_the_beams():
	var run := _new_run()
	assert_eq(run.phase, DragRun.Phase.STAGING)
	assert_eq(run.front_m, -1.5)
	assert_false(run.pre_stage_lit())
	assert_false(run.stage_lit())
	assert_null(run.tree)
	assert_null(run.timeslip)


func test_creeping_lights_prestage_then_stage():
	var run := _new_run()
	var pre_tick := -1
	var stage_tick := -1
	var tick := 0
	while run.phase == DragRun.Phase.STAGING and tick < 1200:
		run.step(RunInput.make(1.0, false), DT)
		tick += 1
		if pre_tick < 0 and run.pre_stage_lit():
			pre_tick = tick
		if stage_tick < 0 and run.stage_lit():
			stage_tick = tick
	assert_gt(pre_tick, 0)
	assert_gt(stage_tick, pre_tick)
	assert_eq(run.phase, DragRun.Phase.STAGED)


func test_no_creep_while_transbrake_held():
	var run := _new_run()
	for i in 120:
		run.step(RunInput.make(1.0, true), DT)
	assert_eq(run.front_m, -1.5)
	assert_eq(run.phase, DragRun.Phase.STAGING)


func test_rolling_through_disqualifies():
	var run := _new_run()
	var guard := 0
	while run.phase != DragRun.Phase.FINISHED and guard < 1200:
		run.step(RunInput.make(1.0, false), DT)
		guard += 1
	assert_eq(run.phase, DragRun.Phase.FINISHED)
	assert_eq(run.disqualified_reason, "Rolled through the beams")


func test_tree_delay_is_seeded():
	var delays: Array[float] = []
	for s in range(1, 21):
		var run := _new_run(s)
		_stage(run)
		run.step(RunInput.make(0.0, true), DT)
		var delay := run.tree.start_time_s - run.time_s
		assert_between(delay, 0.6, 1.2)
		delays.append(run.tree.start_time_s)
	var again := _new_run(7)
	_stage(again)
	again.step(RunInput.make(0.0, true), DT)
	assert_eq(again.tree.start_time_s, delays[6])


func test_perfect_launch_reaction_time():
	var run := _new_run()
	_full_run(run, 0.0)
	gut.p("RT on green release: %.3f" % run.timeslip.reaction_time_s())
	assert_between(run.timeslip.reaction_time_s(), 0.660, 0.710)
	assert_false(run.timeslip.red_light())


func test_early_release_is_red_light():
	var run := _new_run()
	_full_run(run, -0.5)
	assert_true(run.timeslip.red_light())
	assert_eq(run.phase, DragRun.Phase.FINISHED)


func test_bot_run_finishes_with_full_slip():
	var run := _new_run()
	_full_run(run, 0.0)
	assert_eq(run.phase, DragRun.Phase.FINISHED)
	assert_eq(run.disqualified_reason, "")
	assert_between(run.timeslip.quarter_et_s(), 12.0, 15.5)
	assert_gt(run.timeslip.quarter_mph(), 0.0)
	assert_gt(run.timeslip.sixty_ft_s(), 0.0)
	assert_gt(run.timeslip.eighth_mph(), 0.0)
	assert_true(run.timeslip.is_complete())


func test_full_tree_reference_is_last_amber():
	var run := _new_run(3, ChristmasTree.TreeType.FULL)
	_full_run(run, 0.0)
	assert_almost_eq(run.tree.green_time_s() - run.tree.reference_time_s(), 0.5, 1e-6)
	assert_false(run.timeslip.red_light())
	assert_gt(run.timeslip.reaction_time_s(), 0.5)


func test_transbrake_ignored_after_launch():
	var run := _new_run()
	_stage(run)
	run.step(RunInput.make(1.0, true), DT)
	while run.time_s < run.tree.green_time_s():
		run.step(RunInput.make(1.0, true), DT)
	for i in 240:
		run.step(RunInput.make(1.0, false), DT)
	assert_eq(run.phase, DragRun.Phase.RUNNING)
	var speed_before := run.car.speed_mps
	for i in 60:
		run.step(RunInput.make(1.0, true), DT)
	assert_gt(run.car.speed_mps, speed_before)


func test_whole_run_deterministic():
	var a := _new_run(42)
	var b := _new_run(42)
	_full_run(a, 0.0)
	_full_run(b, 0.0)
	assert_eq(a.timeslip.quarter_et_s(), b.timeslip.quarter_et_s())
	assert_eq(a.timeslip.quarter_mph(), b.timeslip.quarter_mph())
	assert_eq(a.timeslip.reaction_time_s(), b.timeslip.reaction_time_s())
