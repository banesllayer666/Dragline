extends GutTest


func test_math_works():
	assert_eq(1 + 1, 2)


func test_input_map_has_race_actions():
	for action in ["throttle", "transbrake", "shift_up", "shift_down", "nos", "restart", "toggle_tree"]:
		assert_true(InputMap.has_action(action), "missing action %s" % action)
	assert_eq(InputMap.action_get_events("throttle").size(), 4)  # W, Up, trigger, left mouse


func test_physics_runs_at_120_hz():
	assert_eq(Engine.physics_ticks_per_second, 120)


func test_throttle_deadzone_keeps_trigger_linear():
	assert_lte(InputMap.action_get_deadzone("throttle"), 0.051)


func test_pixel_snapping_on():
	assert_true(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel", false))
