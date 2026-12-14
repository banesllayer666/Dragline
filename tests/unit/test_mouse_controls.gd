extends GutTest

var race: Node
var changed_to: Array[String] = []


func before_each():
	Session.reset_to_stock()
	Session.event = null
	race = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	race.scene_changer = func(path: String): changed_to.append(path)
	changed_to.clear()


func _has_mouse_button(action: String, button: int) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventMouseButton and e.button_index == button:
			return true
	return false


func test_mouse_buttons_mapped():
	assert_true(_has_mouse_button("throttle", MOUSE_BUTTON_LEFT))
	assert_true(_has_mouse_button("transbrake", MOUSE_BUTTON_RIGHT))
	assert_true(_has_mouse_button("nos", MOUSE_BUTTON_MIDDLE))


func _wheel(button: int) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = pressed
		e.position = Vector2(240, 135)
		Input.parse_input_event(e)
	Input.flush_buffered_events()


func test_wheel_notch_shifts_once():
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	assert_true(race.read_input().shift_up)
	assert_false(race.read_input().shift_up)
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	var i: RunInput = race.read_input()
	assert_true(i.shift_down)
	assert_false(i.shift_up)
	assert_false(race.read_input().shift_down)


func test_hud_buttons_call_race():
	var first = race.run
	race.buttons["restart"].pressed.emit()
	assert_ne(race.run, first)
	race.buttons["tree"].pressed.emit()
	assert_eq(race.tree_type, ChristmasTree.TreeType.FULL)
	race.buttons["garage"].pressed.emit()
	assert_eq(changed_to, ["res://src/garage/garage.tscn"] as Array[String])


func test_race_buttons_never_take_focus():
	# Space is the transbrake; a focused button would also "click" on Space.
	for b in race.buttons.values():
		assert_eq(b.focus_mode, Control.FOCUS_NONE)
