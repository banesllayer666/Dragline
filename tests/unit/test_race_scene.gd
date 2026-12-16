extends GutTest
## Headless tests of the playable race scene, driven through the real input map.

const ACTIONS := ["throttle", "transbrake", "shift_up", "shift_down", "nos", "restart", "toggle_tree"]

var scene: Node


func before_each():
	scene = add_child_autofree(load("res://src/race/race.tscn").instantiate())


func after_each():
	for a in ACTIONS:
		Input.action_release(a)
	Engine.time_scale = 1.0


func test_scene_runs_physics_frames():
	await wait_physics_frames(30)
	assert_not_null(scene.run)
	assert_eq(scene.run.phase, DragRun.Phase.STAGING)
	assert_gt(scene.run.time_s, 0.0)


func test_restart_resets_run():
	scene.start_new_run(7)
	var first = scene.run
	scene.start_new_run(7)
	assert_ne(scene.run, first)
	assert_eq(scene.run.phase, DragRun.Phase.STAGING)
	assert_eq(scene.run.front_m, -1.5)


func test_read_input_maps_actions():
	Input.action_press("throttle", 0.5)
	Input.action_press("transbrake")
	Input.action_press("nos")
	var i: RunInput = scene.read_input()
	assert_almost_eq(i.throttle, 0.5, 0.01)
	assert_true(i.transbrake)
	assert_true(i.nos)
	assert_false(i.shift_down)


func test_toggle_tree_switches_and_restarts():
	var first = scene.run
	Input.action_press("toggle_tree")
	await wait_physics_frames(2)
	Input.action_release("toggle_tree")
	assert_eq(scene.tree_type, ChristmasTree.TreeType.FULL)
	assert_ne(scene.run, first)


## A whole pass played through the input map, the way a keyboard player would.
func test_scripted_keyboard_run_shows_timeslip():
	Engine.time_scale = 4.0
	var run: DragRun = scene.run
	Input.action_press("throttle")
	var guard := 0
	while run.phase == DragRun.Phase.STAGING and guard < 3000:
		await wait_physics_frames(1)
		guard += 1
	Input.action_release("throttle")
	assert_eq(run.phase, DragRun.Phase.STAGED)
	Input.action_press("transbrake")
	Input.action_press("throttle")
	await wait_physics_frames(2)
	assert_eq(run.phase, DragRun.Phase.TREE)
	while run.time_s < run.tree.green_time_s() and guard < 6000:
		await wait_physics_frames(1)
		guard += 1
	Input.action_release("transbrake")
	var shift_held := false
	while run.phase != DragRun.Phase.FINISHED and guard < 12000:
		if shift_held:
			Input.action_release("shift_up")
			shift_held = false
		elif run.car.shift_light_on() and run.car.engine_rpm >= run.car.spec.shift_light_rpm \
				and not run.car.is_shifting:
			Input.action_press("shift_up")
			shift_held = true
		if run.car.gear >= 3:
			Input.action_press("nos")
		await wait_physics_frames(1)
		guard += 1
	Input.action_release("throttle")
	Input.action_release("nos")
	assert_eq(run.phase, DragRun.Phase.FINISHED)
	assert_true(run.timeslip.is_complete())
	assert_gte(run.car.shift_log.size(), 3)
	assert_true(scene.timeslip_panel.visible)
	gut.p("keyboard run: RT %.3f  1/4 %.3f @ %.1f" % [run.timeslip.reaction_time_s(),
		run.timeslip.quarter_et_s(), run.timeslip.quarter_mph()])


func test_track_extends_past_parachute_stop():
	var v_max := 60.0  # m/s, faster than any stage-1 trap speed
	var stop_m: float = Timeslip.QUARTER_M + v_max * v_max / (2.0 * scene.CHUTE_DECEL_MPS2)
	assert_gte(TrackView.TRACK_END_M, stop_m + 20.0)


func test_hud_shows_chosen_tree_before_arming():
	assert_eq(scene.hud.tree_label(), "PRO")
	Input.action_press("toggle_tree")
	await wait_physics_frames(2)
	Input.action_release("toggle_tree")
	assert_eq(scene.run.tree_type, ChristmasTree.TreeType.FULL)
	assert_eq(scene.hud.tree_label(), "FULL")


func test_hud_speed_follows_parachute_after_finish():
	var run: DragRun = scene.run
	var bot := BotDriver.new()
	# Drive the sim directly to just before the line, then let the scene finish the pass.
	var guard := 0
	while run.phase != DragRun.Phase.TREE and guard < 2000:
		run.step(RunInput.make(1.0, run.phase == DragRun.Phase.STAGED), 1.0 / 120.0)
		guard += 1
	while run.time_s < run.tree.green_time_s():
		run.step(RunInput.make(1.0, true), 1.0 / 120.0)
	while run.front_m < 395.0 and guard < 9000:
		run.step(bot.input_for(run.car), 1.0 / 120.0)
		guard += 1
	Input.action_press("throttle")
	guard = 0
	while run.phase != DragRun.Phase.FINISHED and guard < 600:
		await wait_physics_frames(1)
		guard += 1
	assert_eq(run.phase, DragRun.Phase.FINISHED)
	var finish_speed := run.car.speed_mps
	await wait_physics_frames(60)
	assert_lt(scene.hud.display_speed_mps, finish_speed - 3.0, "HUD speed slows under the chute")


func test_finished_run_adds_wear_once():
	Engine.time_scale = 8.0
	Session.reset_to_stock()
	var bot := NetBot.new()
	scene.human_input_override = func(r: DragRun): return bot.input_for(r)
	scene.start_new_run(5)
	var run: DragRun = scene.run
	var guard := 0
	while run.phase != DragRun.Phase.FINISHED and guard < 8000:
		await wait_physics_frames(1)
		guard += 1
	await wait_physics_frames(5)
	assert_almost_eq(float(Session.build.wear.get("tyres", 0.0)), 3.3, 1.2, "one run of wear on street radials")
	var after_one: float = Session.build.wear.tyres
	await wait_physics_frames(20)
	assert_eq(Session.build.wear.tyres, after_one, "applied once")
	Session.reset_to_stock()
