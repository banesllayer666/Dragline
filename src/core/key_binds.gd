class_name KeyBinds
extends RefCounted
## Which keys, mouse buttons and gamepad controls do what in a race. Each action has four places: two keys, a mouse
## button and a gamepad control. The project's input map holds the defaults; the player's own are put over it.

## action -> what the player calls it, in the order of the CONTROLS screen.
const ACTIONS := {"throttle": "Throttle", "transbrake": "Transbrake", "shift_up": "Shift up", "shift_down": "Shift down",
	"nos": "Nitrous", "restart": "Restart / next", "toggle_tree": "Change tree", "garage": "Back to garage", "meet": "Back to the meet", "view": "Driver's seat", "pit": "Pit stop", "menu": "Menu"}
const SLOTS: PackedStringArray = ["key1", "key2", "mouse", "pad"]
const SLOT_NAMES := {"key1": "Key", "key2": "Key 2", "mouse": "Mouse", "pad": "Gamepad"}
## The wheel gives single notches, so it can shift gears but not be held.
const WHEEL := [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
const WHEEL_ACTIONS: PackedStringArray = ["shift_up", "shift_down"]
const AXIS_MIN := 0.6
const MOUSE_NAMES := {1: "Left", 2: "Right", 3: "Middle", 4: "Wheel up", 5: "Wheel dn", 8: "Side 1", 9: "Side 2"}
const PAD_NAMES := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 5: "Guide", 6: "Start", 7: "L stick", 8: "R stick", 9: "LB", 10: "RB",
	11: "D-up", 12: "D-down", 13: "D-left", 14: "D-right"}
const AXIS_NAMES := {"0-": "LS left", "0+": "LS right", "1-": "LS up", "1+": "LS down", "2-": "RS left", "2+": "RS right", "3-": "RS up",
	"3+": "RS down", "4+": "LT", "5+": "RT"}

## action -> {slot: code}: a physical key code, a mouse button, or "b<button>" / "a<axis><+|->". Missing = empty.
static var _binds := {}


static func _ensure() -> void:
	if _binds.is_empty():
		_binds = defaults()


## What the project's input map says.
static func defaults() -> Dictionary:
	var out := {}
	for a in ACTIONS:
		out[a] = {}
		var set = ProjectSettings.get_setting("input/" + a)
		for e in (set.events if set is Dictionary else []):
			var c = code_of(e)
			if a == "menu" and e is InputEventKey:  # Esc can't be given to anything else, and always opens it
				c = int(e.physical_keycode)
			if c == null:
				continue
			for s in _slots_for(e):
				if not out[a].has(s):
					out[a][s] = c
					break
	out.shift_up["mouse"] = MOUSE_BUTTON_WHEEL_UP
	out.shift_down["mouse"] = MOUSE_BUTTON_WHEEL_DOWN
	return out


static func code(action: String, slot: String):
	_ensure()
	return _binds.get(action, {}).get(slot)


## Puts `event` on `action`. Returns what the player should know: "" or who lost that control, or why it can't be.
static func bind(action: String, slot: String, event: InputEvent) -> String:
	_ensure()
	if not ACTIONS.has(action) or not SLOTS.has(slot):
		return "No such control"
	var c = code_of(event)
	if c == null or not _slots_for(event).has(slot):
		return {"mouse": "Press a mouse button there", "pad": "Press a gamepad button there"}.get(slot, "Press a key there")
	if slot == "mouse" and WHEEL.has(c) and not WHEEL_ACTIONS.has(action):
		return "The wheel can only shift gears"
	var lost := ""
	for a in _binds:
		for s in _binds[a].keys():
			if _kind(s) == _kind(slot) and _binds[a][s] == c and not (a == action and s == slot):
				_binds[a].erase(s)
				if a != action:
					lost = "%s was %s%s" % [name_of(slot, c), ACTIONS[a], "" if has_any(a) else " - it has no control now!"]
	_binds[action][slot] = c
	apply()
	return lost


static func clear(action: String, slot: String) -> void:
	_ensure()
	_binds.get(action, {}).erase(slot)
	apply()


static func reset() -> void:
	_binds = defaults()
	apply()


static func has_any(action: String) -> bool:
	_ensure()
	return not _binds[action].is_empty()


## The action a wheel direction shifts, or "".
static func wheel_action(button: int) -> String:
	_ensure()
	for a in WHEEL_ACTIONS:
		if _binds[a].get("mouse") == button:
			return a
	return ""


## Puts the controls into the engine's input map (the wheel is read by the race screen itself).
static func apply() -> void:
	_ensure()
	for a in ACTIONS:
		InputMap.action_erase_events(a)
		for s in SLOTS:
			var e := event_for(s, _binds[a].get(s))
			if e != null and not (e is InputEventMouseButton and WHEEL.has(e.button_index)):
				InputMap.action_add_event(a, e)


static func event_for(slot: String, c) -> InputEvent:
	if c == null:
		return null
	if slot == "mouse":
		var m := InputEventMouseButton.new()
		m.button_index = int(c)
		return m
	if slot != "pad":
		var k := InputEventKey.new()
		k.physical_keycode = int(c)
		return k
	if str(c).begins_with("b"):
		var b := InputEventJoypadButton.new()
		b.device = -1
		b.button_index = str(c).substr(1).to_int()
		return b
	var j := InputEventJoypadMotion.new()
	j.device = -1
	j.axis = str(c).substr(1, str(c).length() - 2).to_int()
	j.axis_value = -1.0 if str(c).ends_with("-") else 1.0
	return j


## The code of a press, or null for anything that can't be a control (releases, small stick movements, Esc).
static func code_of(e: InputEvent):
	if e is InputEventKey:
		var k: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
		return k if k != 0 and k != KEY_ESCAPE and k != KEY_F11 else null  # F11 is full screen
	if e is InputEventMouseButton:
		return int(e.button_index) if MOUSE_NAMES.has(int(e.button_index)) else null
	if e is InputEventJoypadButton:
		return "b%d" % e.button_index
	if e is InputEventJoypadMotion and absf(e.axis_value) >= AXIS_MIN:
		return "a%d%s" % [e.axis, "+" if e.axis_value > 0.0 else "-"]
	return null


static func _slots_for(e: InputEvent) -> Array:
	if e is InputEventKey:
		return ["key1", "key2"]
	return ["mouse"] if e is InputEventMouseButton else ["pad"]


static func _kind(slot: String) -> String:
	return "key" if slot.begins_with("key") else slot


## What to call a control on screen, short enough for a button ("-" = empty).
static func name_of(slot: String, c) -> String:
	if c == null:
		return "-"
	if slot == "mouse":
		return MOUSE_NAMES.get(int(c), "?")
	if slot == "pad":
		return PAD_NAMES.get(str(c).substr(1).to_int(), "Pad " + str(c).substr(1)) if str(c).begins_with("b") else AXIS_NAMES.get(str(c).substr(1), str(c))
	var k := int(c)
	if k == KEY_ESCAPE:
		return "Esc"
	if DisplayServer.get_name() != "headless" and not Web.on():  # a browser doesn't tell the keyboard's layout
		var local := DisplayServer.keyboard_get_keycode_from_physical(k)
		k = local if local != 0 else k
	var n := OS.get_keycode_string(k)
	return n.left(9) if n != "" else "Key %d" % k


## The last thing pressed was on a gamepad: hints name its buttons.
static var on_pad := false


static func saw(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		on_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		on_pad = false


## The first control of an action as a hint: "Space", "Left mouse", "A".
static func hint(action: String) -> String:
	_ensure()
	for s in (["pad"] + Array(SLOTS) if on_pad else Array(SLOTS)):
		var c = _binds.get(action, {}).get(s)
		if c != null:
			return name_of(s, c) + (" mouse" if s == "mouse" and int(c) <= 3 else "")
	return "?" if action != "menu" else "Esc"


static func to_dict() -> Dictionary:
	_ensure()
	return _binds.duplicate(true)


## Takes saved controls; anything that isn't one is left out. Not a dictionary = defaults.
static func from_dict(d) -> void:
	_binds = defaults()
	if d is Dictionary:
		for a in ACTIONS:
			if not (d.get(a) is Dictionary):
				continue
			_binds[a] = {}
			for s in SLOTS:
				var c = _clean(a, s, d[a].get(s))
				if c != null:
					_binds[a][s] = c
		_drop_taken(d)
	apply()


## A control an update brought gives way when the player already uses its button for something else.
static func _drop_taken(saved: Dictionary) -> void:
	for a in ACTIONS:
		if saved.get(a) is Dictionary:
			continue
		for s in _binds[a].keys():
			for b in ACTIONS:
				for t in _binds[b]:
					if b != a and _kind(t) == _kind(s) and _binds[b][t] == _binds[a].get(s):
						_binds[a].erase(s)


static func _clean(action: String, slot: String, c):
	if slot == "pad":
		if not (c is String) or c.length() < 2:
			return null
		var ok: bool = AXIS_NAMES.has(c.substr(1)) if c.begins_with("a") else (c.begins_with("b") and c.substr(1).is_valid_int() and c.substr(1).to_int() in range(0, 128))
		return c if ok else null
	if not (c is float or c is int) or not is_finite(float(c)):
		return null
	var n := int(c)
	if slot == "mouse":
		return n if MOUSE_NAMES.has(n) and (not WHEEL.has(n) or WHEEL_ACTIONS.has(action)) else null
	if n == KEY_ESCAPE and action == "menu":
		return n
	return n if n > 0 and n != KEY_ESCAPE and n != KEY_F11 and OS.get_keycode_string(n) != "" else null
