class_name PadStep
extends RefCounted
## A gamepad steps the number it stands on with left and right, faster when held: in the garage and in the pits. One per screen;
## call it every frame.

const REPEAT_AFTER_S := 0.4
const FAST_AFTER_S := 2.0

var _held := 0.0


## Which way the gamepads' crosses point: -1, 0 or 1.
static func way() -> int:
	var out := 0
	for pad in Input.get_connected_joypads():
		out += int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT))
	return signi(out)


## `at`: what has the focus.
func advance(at: Control, to: int, delta: float) -> void:
	if to == 0 or not (at is LineEdit) or not (at.get_parent() is SpinBox):
		_held = 0.0
		return
	var before := _held
	_held += delta
	if before == 0.0 or (_held > REPEAT_AFTER_S and int(_held * 14.0) != int(before * 14.0)):
		var sb: SpinBox = at.get_parent()
		sb.value += to * sb.step * (10.0 if _held > FAST_AFTER_S else 1.0)
