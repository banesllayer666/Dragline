extends GutTest


func test_math_works():
	assert_eq(1 + 1, 2)


func test_input_map_has_race_actions():
	for action in ["throttle", "transbrake", "shift_up", "shift_down", "nos", "restart", "toggle_tree"]:
		assert_true(InputMap.has_action(action), "missing action %s" % action)
	assert_eq(InputMap.action_get_events("throttle").size(), 3)


func test_physics_runs_at_120_hz():
	assert_eq(Engine.physics_ticks_per_second, 120)
