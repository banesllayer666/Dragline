class_name Lesson
extends Control
## The first run, step by step: what to do now, and why. Some steps wait for you to read (the car stands still), the others
## for you to do it. It only watches the run.

signal done
signal again

## [what it waits for ("read" or a condition), text]. {throttle} etc. become the keys.
const STEPS: Array = [
	["read", "Welcome to the strip. A drag race is short: from a standstill to the line, 402 metres away. You'll do one run alone, step by step."],
	["warm", "First warm the tyres. Hold THROTTLE ({throttle}) and TRANSBRAKE ({transbrake}) together until the thermometer beside the lights is in the green. Cold tyres slip, and too hot ones are greasy."],
	["staged", "Now roll to the line: hold THROTTLE ({throttle}) alone until both white lamps on the lights are lit."],
	["tree", "You are staged. Let go of THROTTLE, then hold TRANSBRAKE ({transbrake}). It keeps the car where it is."],
	["running", "Full THROTTLE ({throttle}) now, with TRANSBRAKE held. Let go of TRANSBRAKE when the lamps turn green, not before!"],
	["second", "Go! Keep THROTTLE down. Shift up ({shift_up}) when the red lamp lights."],
	["finished", "Again at every red lamp, all the way to the line."],
	["read", "That is your timeslip. R/T is how fast you reacted to green. 18 m is your launch. 402 m is the whole run: lower is better. The km/h under it are your speed at the line."],
	["read", "In a real race somebody stands beside you, and whoever is first over the line wins. {view} puts you in the driver's seat. Esc opens the menu, also to give up a race."],
]

## The same steps when one press holds the transbrake (Settings.brake_once).
const ONCE := {
	"warm": "First warm the tyres. Press TRANSBRAKE ({transbrake}) once, then hold THROTTLE ({throttle}) until the thermometer beside the lights is in the green. Cold tyres slip, and too hot ones are greasy.",
	"staged": "Press TRANSBRAKE ({transbrake}) again to let go of the car. Now roll to the line: hold THROTTLE ({throttle}) until both white lamps on the lights are lit.",
	"tree": "You are staged. Let go of THROTTLE, then press TRANSBRAKE ({transbrake}) once. It keeps the car where it is.",
	"running": "Full THROTTLE ({throttle}) now. Press TRANSBRAKE ({transbrake}) again when the lamps turn green, not before!",
}

var step := 0
var _box := PanelContainer.new()
var _text := Kit.wrapped("")
var _count := Kit.dim("", PixelSkin.SMALL)
var _row: HBoxContainer


func _init() -> void:
	theme = PixelSkin.theme()
	size = Vector2(480, 270)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.position = Vector2(60, 46)
	_box.custom_minimum_size = Vector2(232, 0)
	add_child(_box)
	var col := VBoxContainer.new()
	_box.add_child(col)
	col.add_child(_count)
	_text.custom_minimum_size.x = 220
	col.add_child(_text)
	_row = Kit.row(col)
	_show()


func waits_for() -> String:
	return STEPS[step][0] if step < STEPS.size() else ""


## The car stands still while there is something to read.
func is_reading() -> bool:
	return waits_for() == "read" and step < 7


func advance(run: DragRun) -> void:
	if run == null:
		return
	var p := run.phase
	if p == DragRun.Phase.FINISHED and step < 7:
		step = 7
		_show()
		return
	var met := false
	match waits_for():
		"warm":
			met = run.car.tyre_state() >= 0 or p != DragRun.Phase.STAGING
		"staged":
			met = p != DragRun.Phase.STAGING
		"tree":
			met = p == DragRun.Phase.TREE or p == DragRun.Phase.RUNNING
		"running":
			met = p == DragRun.Phase.RUNNING
		"second":
			met = run.car.gear >= 2 and not run.car.is_shifting
	if met:
		next()


func next() -> void:
	step += 1
	Sound.play("good", 1.0, -6.0)
	_show()


func _show() -> void:
	if step >= STEPS.size():
		visible = false
		done.emit()
		return
	var keys := {}
	for a in ["throttle", "transbrake", "shift_up", "view"]:
		keys[a] = KeyBinds.hint(a)
	_count.text = "Step %d of %d" % [step + 1, STEPS.size()]
	_text.text = Lang.t(ONCE.get(STEPS[step][0], STEPS[step][1]) if Settings.brake_once else STEPS[step][1]).format(keys)
	Kit.clear(_row)
	if STEPS[step][0] == "read":
		var last := step == STEPS.size() - 1
		var b := Kit.button(_row, "To the garage" if last else "Go on", next, true)
		b.focus_mode = Control.FOCUS_NONE
		if last:
			Kit.button(_row, "One more run", func(): again.emit()).focus_mode = Control.FOCUS_NONE
	_box.reset_size.call_deferred()


func restart() -> void:
	step = 1
	visible = true
	_show()


func _input(event: InputEvent) -> void:
	if visible and waits_for() == "read" and (event.is_action_pressed("ui_accept") and not event.is_echo()):
		get_viewport().set_input_as_handled()
		next()
