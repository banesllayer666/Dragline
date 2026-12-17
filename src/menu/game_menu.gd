class_name GameMenu
extends Control
## The menu over the game (Esc): go on, settings, glossary, and whatever else the place it was opened in allows
## (leave the race, the main menu).

signal closed

var buttons := {}
var _col: VBoxContainer
var _front: Control = null


## `extra`: [[id, text, what it does (Callable), risky: bool], ...], under the usual ones.
static func open(over: Node, title: String, go_on: String, extra: Array) -> GameMenu:
	var m := GameMenu.new()
	over.add_child(m)
	m._fill(title, go_on, extra)
	return m


func _init() -> void:
	theme = PixelSkin.theme()
	size = Vector2(480, 270)
	z_index = 60
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.04, 0.07, 0.72)
	dim.size = size
	add_child(dim)


func _fill(title: String, go_on: String, extra: Array) -> void:
	var plate := PanelContainer.new()
	plate.custom_minimum_size = Vector2(190, 0)
	add_child(plate)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 5)
	plate.add_child(_col)
	var head := Kit.text(title, PixelSkin.C_ACCENT, PixelSkin.TITLE, "head")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_col.add_child(head)
	_add("go_on", go_on, close, true)
	_add("settings", "Settings", _show.bind(SettingsScreen))
	_add("glossary", "Glossary: how everything works", _show.bind(Glossary))
	for e in extra:
		var b := _add(e[0], e[1], func():
			e[2].call()
			close())
		if e.size() > 3 and e[3]:
			b.add_theme_color_override("font_color", PixelSkin.C_BAD)
	plate.modulate.a = 0.0
	_settle.call_deferred(plate)
	buttons.go_on.grab_focus.call_deferred()
	Sound.play("open")


func _settle(plate: Control) -> void:
	plate.reset_size()
	var to := ((size - plate.size) / 2.0).round()
	plate.position = to - Vector2(0, 10)
	var t := create_tween().set_parallel()
	t.tween_property(plate, "position:y", to.y, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(plate, "modulate:a", 1.0, 0.1)


func _add(id: String, text: String, what: Callable, first := false) -> Button:
	var b := Kit.button(_col, text, what, first)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons[id] = b
	return b


func _show(screen: GDScript) -> void:
	if _front != null:
		return
	_front = screen.new()
	add_child(_front)
	_front.closed.connect(func():
		_front = null
		buttons.go_on.grab_focus.call_deferred())


func close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if _front == null and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
