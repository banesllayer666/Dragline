class_name EventCard
extends Control
## This morning's event on a card in the middle of the garage: what happened, the answers, then how it went.
## Nothing behind it can be clicked until it is dealt with.

signal answered(choice: int)
signal closed

const WIDTH := 300.0

var buttons: Array[Button] = []
var _panel: PanelContainer
var _text: Label
var _row: VBoxContainer


func _init(e: Dictionary, refusals: Array) -> void:
	var def: Dictionary = DayEvents.ALL[e.id]
	theme = PixelSkin.theme()
	size = Vector2(480, 270)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.06, 0.72)
	dim.size = size
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_panel = PanelContainer.new()
	_panel.position = Vector2((480.0 - WIDTH) / 2.0, 60)
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	_panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var icon := TextureRect.new()
	icon.texture = Icons.get_icon(def.icon)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(26, 24)
	head.add_child(icon)
	var title := Label.new()
	title.text = def.title
	title.add_theme_font_override("font", PixelSkin.font("head"))
	title.add_theme_font_size_override("font_size", PixelSkin.TITLE)
	title.add_theme_color_override("font_color", PixelSkin.C_ACCENT)
	head.add_child(title)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(WIDTH - 12, 0)
	_text.text = DayEvents.text(e)
	box.add_child(_text)
	_row = VBoxContainer.new()
	box.add_child(_row)
	for i in def.choices.size():
		var c: Array = def.choices[i]
		var why: String = refusals[i]
		var b := _button(c[0] + ("  (%s)" % (why if why != "" else c[1]) if why != "" or c[1] != "" else ""), func(): answered.emit(i))
		b.disabled = why != ""


func _ready() -> void:
	_pop()


## How the answer went; one button closes the card.
func show_result(text: String) -> void:
	_text.text = text
	for b in buttons:
		_row.remove_child(b)  # at once, so the card shrinks to what is left
		b.queue_free()
	buttons.clear()
	_button("OK", func(): closed.emit(); queue_free())
	_panel.reset_size.call_deferred()
	_pop()


func text() -> String:
	return _text.text


func _button(label: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.pressed.connect(action)
	_row.add_child(b)
	buttons.append(b)
	return b


## Looked up when it runs: a quick answer may have changed the buttons by then.
func _focus_first() -> void:
	for b in buttons:
		if not b.disabled and b.is_inside_tree():
			b.grab_focus()
			return


## The card drops in, and the first answer that can be given is ready for the keyboard.
func _pop() -> void:
	_focus_first.call_deferred()
	modulate.a = 0.0
	var y := _panel.position.y
	_panel.position.y = y - 10.0
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "modulate:a", 1.0, 0.12)
	t.tween_property(_panel, "position:y", y, 0.22)
