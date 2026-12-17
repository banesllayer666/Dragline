extends GutTest
## Rebinding the race controls: the input map follows, clashes move over, saves survive nonsense, the screen works.

const FILE := "user://test_settings.json"


func after_each():
	KeyBinds.reset()
	Settings.shake = true
	for f in [FILE, Settings.PATH]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _key(k: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	return e


func _mouse(b: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = true
	return e


func test_defaults_are_the_projects():
	assert_eq(KeyBinds.hint("throttle"), "W")
	assert_eq(KeyBinds.hint("transbrake"), "Space")
	assert_eq(KeyBinds.name_of("pad", KeyBinds.code("throttle", "pad")), "RT")
	for a in KeyBinds.ACTIONS:
		assert_true(KeyBinds.has_any(a), a)
		var before := InputMap.action_get_events(a).size()
		KeyBinds.reset()
		assert_eq(InputMap.action_get_events(a).size(), before, "%s keeps every standard control" % a)


func test_a_new_key_works_and_the_old_one_stops():
	assert_eq(KeyBinds.bind("throttle", "key1", _key(KEY_J)), "")
	assert_true(InputMap.event_is_action(_key(KEY_J), "throttle"))
	assert_false(InputMap.event_is_action(_key(KEY_W), "throttle"))
	assert_true(InputMap.event_is_action(_key(KEY_UP), "throttle"), "the second key stays")


func test_a_used_key_moves_over_and_says_so():
	var msg := KeyBinds.bind("nos", "key1", _key(KEY_E))
	assert_string_contains(msg, "Shift up")
	assert_false(InputMap.event_is_action(_key(KEY_E), "shift_up"))
	assert_true(InputMap.event_is_action(_key(KEY_E), "nos"))
	assert_string_contains(KeyBinds.bind("nos", "key1", _key(KEY_R)), "Restart")
	KeyBinds.clear("garage", "pad")
	assert_string_contains(KeyBinds.bind("nos", "key1", _key(KEY_G)), "no control now")


func test_wrong_presses_are_refused():
	assert_ne(KeyBinds.bind("throttle", "key1", _mouse(MOUSE_BUTTON_LEFT)), "")
	assert_ne(KeyBinds.bind("throttle", "mouse", _key(KEY_J)), "")
	assert_ne(KeyBinds.bind("throttle", "mouse", _mouse(MOUSE_BUTTON_WHEEL_UP)), "", "the wheel can't be held")
	assert_eq(KeyBinds.hint("throttle"), "W")


func test_the_wheel_can_be_turned_round():
	KeyBinds.bind("shift_down", "mouse", _mouse(MOUSE_BUTTON_WHEEL_UP))
	KeyBinds.bind("shift_up", "mouse", _mouse(MOUSE_BUTTON_WHEEL_DOWN))
	Session.event = null
	var race: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	race.scene_changer = func(_p): pass
	race._input(_mouse(MOUSE_BUTTON_WHEEL_UP))
	var i: RunInput = race.read_input()
	assert_true(i.shift_down)
	assert_false(i.shift_up)


func test_gamepad_stick_and_button():
	var m := InputEventJoypadMotion.new()
	m.axis = JOY_AXIS_TRIGGER_LEFT
	m.axis_value = 0.9
	assert_eq(KeyBinds.bind("transbrake", "pad", m), "")
	assert_eq(KeyBinds.name_of("pad", KeyBinds.code("transbrake", "pad")), "LT")
	m.axis_value = 0.2
	assert_ne(KeyBinds.bind("nos", "pad", m), "", "a stick at rest is no press")


func test_saved_and_loaded():
	KeyBinds.bind("throttle", "key1", _key(KEY_J))
	KeyBinds.clear("throttle", "mouse")
	Settings.shake = false
	assert_eq(Settings.save(FILE), OK)
	KeyBinds.reset()
	Settings.load_from(FILE)
	assert_eq(KeyBinds.hint("throttle"), "J")
	assert_null(KeyBinds.code("throttle", "mouse"), "emptied stays empty")
	assert_false(Settings.shake)
	assert_true(InputMap.event_is_action(_key(KEY_J), "throttle"))


func test_nonsense_in_the_file_is_left_out():
	KeyBinds.from_dict({"throttle": {"key1": "W", "key2": -5, "mouse": 4, "pad": "zzz"}, "nos": 7, "garage": {"pad": "b3", "key1": NAN}})
	assert_false(KeyBinds.has_any("throttle"))
	assert_eq(KeyBinds.hint("nos"), "N", "an unusable action keeps its standard controls")
	assert_eq(KeyBinds.hint("garage"), "Y")
	KeyBinds.from_dict("x")
	assert_eq(KeyBinds.hint("throttle"), "W")


func test_the_screen_takes_a_press():
	var s: ControlsScreen = add_child_autofree(ControlsScreen.new())
	s.boxes["throttle/key1"].pressed.emit()
	assert_eq(s.waiting, ["throttle", "key1"])
	s._input(_mouse(MOUSE_BUTTON_LEFT))
	assert_eq(s.waiting, ["throttle", "key1"], "wrong kind: still waiting")
	s._input(_key(KEY_K))
	assert_eq(s.waiting, [])
	assert_eq(s.boxes["throttle/key1"].text, "K")
	assert_true(FileAccess.file_exists(Settings.PATH))
	s.ask("throttle", "key1")
	s._input(_key(KEY_ESCAPE))
	assert_eq(KeyBinds.hint("throttle"), "K")
	s.ask("throttle", "key1")
	s._input(_key(KEY_DELETE))
	assert_eq(s.boxes["throttle/key1"].text, "-")
	s.boxes.Defaults.pressed.emit()
	assert_eq(s.boxes["throttle/key1"].text, "W")


func test_hints_name_the_players_keys():
	KeyBinds.bind("restart", "key1", _key(KEY_P))
	Session.event = null
	var race: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	race.scene_changer = func(_p): pass
	assert_eq(race.buttons.restart.text, "P restart")
	race.run.disqualify("Forfeit")
	race.timeslip_panel.show_slip(race.run)
	assert_true(race.timeslip_panel.lines().has("P - again  T - tree  G - garage"))


func test_title_opens_the_screen_and_it_fits():
	var t: Node = add_child_autofree(load("res://src/menu/title.tscn").instantiate())
	t.buttons.controls.pressed.emit()
	await wait_process_frames(3)
	var all: SettingsScreen = t.find_children("*", "SettingsScreen", true, false)[0]
	for b in all.boxes.values():
		assert_true(Rect2(70, 26, 340, 218).encloses(b.get_global_rect()), str(b))
	all.show_page("keys")
	await wait_process_frames(2)
	var s: ControlsScreen = t.find_children("*", "ControlsScreen", true, false)[0] if not t.find_children("*", "ControlsScreen", true, false).is_empty() else null
	assert_not_null(s)
	for b in s.boxes.values():
		assert_true(Rect2(30, 12, 420, 246).encloses(b.get_global_rect()), b.text)
	s.close()
	await wait_process_frames(2)
	assert_false(is_instance_valid(s))
