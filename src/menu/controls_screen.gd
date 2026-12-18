class_name ControlsScreen
extends Control
## The CONTROLS screen (over the title): every race action with its two keys, mouse button and gamepad control.
## Click a box and press the new control. Esc cancels, Delete empties the box.

signal closed

## "action/slot" -> Button
var boxes := {}
## The box waiting for a press: [action, slot], or [].
var waiting: Array = []
var _note: Label
var _shake: CheckBox


func _init() -> void:
	theme = PixelSkin.theme()


func _ready() -> void:
	size = Vector2(480, 270)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.04, 0.07, 0.86)
	dim.size = size
	add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(30, 4)
	panel.size = Vector2(420, 262)
	add_child(panel)
	var title := Label.new()
	title.text = "Controls and screen"
	title.add_theme_font_override("font", PixelSkin.font("head"))
	title.position = Vector2(10, 4)
	title.add_theme_font_size_override("font_size", PixelSkin.TITLE)
	title.add_theme_color_override("font_color", PixelSkin.C_ACCENT)
	panel.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.position = Vector2(10, 19)  # room for every action over the note
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 0)
	panel.add_child(grid)
	for head in ["", "Key", "Key 2", "Mouse", "Gamepad"]:
		var l := _label(head)
		l.add_theme_color_override("font_color", PixelSkin.C_DIM)
		grid.add_child(l)
	for a in KeyBinds.ACTIONS:
		var l := _label(KeyBinds.ACTIONS[a])
		l.custom_minimum_size = Vector2(92, 0)
		grid.add_child(l)
		for s in KeyBinds.SLOTS:
			var b := Button.new()
			b.custom_minimum_size = Vector2(71, 16)
			b.clip_text = true
			b.pressed.connect(ask.bind(a, s))
			grid.add_child(b)
			boxes[a + "/" + s] = b
	_note = _label("")
	_note.position = Vector2(10, 226)
	_note.size = Vector2(400, 12)
	panel.add_child(_note)
	var row := HBoxContainer.new()
	row.position = Vector2(10, 240)
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	for b_spec in [["Done", close], ["Defaults", defaults]]:
		var b := Button.new()
		b.text = b_spec[0]
		b.custom_minimum_size = Vector2(64, 17)
		b.pressed.connect(b_spec[1])
		row.add_child(b)
		boxes[b_spec[0]] = b
	_shake = CheckBox.new()
	_shake.text = "Screen shake"
	_shake.button_pressed = Settings.shake
	_shake.toggled.connect(func(on): Settings.shake = on; Settings.save())
	row.add_child(_shake)
	var calm := CheckBox.new()
	calm.text = "Less flashing"
	calm.tooltip_text = "No neon flicker, speed streaks or confetti"
	calm.button_pressed = Settings.calm
	calm.toggled.connect(func(on): Settings.calm = on; Settings.save())
	row.add_child(calm)
	var full := CheckBox.new()
	full.text = "Full screen"
	full.tooltip_text = "F11"
	full.button_pressed = Settings.fullscreen
	full.toggled.connect(Boot.set_fullscreen)
	row.add_child(full)
	boxes["Full screen"] = full
	_refresh("Click a box, then press the new control. Esc cancels, Delete empties it.")
	boxes.Done.grab_focus.call_deferred()


func note() -> String:
	return _note.text


func ask(action: String, slot: String) -> void:
	waiting = [action, slot]
	_refresh("%s: press a %s..." % [KeyBinds.ACTIONS[action], {"mouse": "mouse button", "pad": "gamepad button"}.get(slot, "key")])


func defaults() -> void:
	waiting = []
	KeyBinds.reset()
	Settings.save()
	_refresh("Back to the standard controls.")


func close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if waiting.is_empty():
		if (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B):
			get_viewport().set_input_as_handled()
			close()
		return
	if event is InputEventMouseMotion or (event is InputEventJoypadMotion and absf(event.axis_value) < KeyBinds.AXIS_MIN):
		return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	var action: String = waiting[0]
	var slot: String = waiting[1]
	if (event is InputEventKey and event.keycode == KEY_ESCAPE) or (slot != "pad" and event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B):
		waiting = []
		_refresh("Nothing changed.")
		return
	var msg := ""
	if event is InputEventKey and event.keycode == KEY_DELETE:
		KeyBinds.clear(action, slot)
		msg = "%s: emptied%s" % [KeyBinds.ACTIONS[action], "" if KeyBinds.has_any(action) else " - it has no control now!"]
	else:
		var before = KeyBinds.code(action, slot)
		msg = KeyBinds.bind(action, slot, event)
		if KeyBinds.code(action, slot) == before and msg != "":
			_refresh(msg)  # not a control for this box: keep waiting
			return
		if msg == "":
			msg = "%s is now %s." % [KeyBinds.ACTIONS[action], KeyBinds.name_of(slot, KeyBinds.code(action, slot))]
	waiting = []
	Settings.save()
	_refresh(msg)


func _refresh(text: String) -> void:
	_note.text = text
	for a in KeyBinds.ACTIONS:
		for s in KeyBinds.SLOTS:
			var b: Button = boxes[a + "/" + s]
			var asked := waiting == [a, s]
			b.text = "..." if asked else KeyBinds.name_of(s, KeyBinds.code(a, s))
			b.add_theme_color_override("font_color", PixelSkin.C_ACCENT if asked else PixelSkin.C_TEXT)


static func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l
