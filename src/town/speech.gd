class_name Speech
extends Control
## A speech bubble over somebody's head: who speaks, and the words coming out one by one. A click (or the same person again)
## shows the rest at once; it goes away by itself.

const WIDE := 150.0
const LETTERS_A_SECOND := 48.0
const STAYS_S := 5.5

var who := ""
var words := ""
var _at := Vector2.ZERO
var _t := 0.0
var _box := PanelContainer.new()
var _name := Kit.strong("", PixelSkin.C_ACCENT, PixelSkin.SMALL)
var _text := Kit.wrapped("")


func _init() -> void:
	size = Vector2(480, 270)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var skin := PixelSkin.flat_box(Color("f2ecd8"), 6)
	skin.border_color = Color("1a1c26")
	skin.set_border_width_all(1)
	_box.add_theme_stylebox_override("panel", skin)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.custom_minimum_size.x = WIDE
	add_child(_box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	_box.add_child(col)
	_name.add_theme_color_override("font_color", Color("a0521c"))
	_text.add_theme_color_override("font_color", Color("1c1a22"))
	_text.custom_minimum_size.x = WIDE - 12.0
	col.add_child(_name)
	col.add_child(_text)


## `head`: the top of the speaker's head.
func say(p_who: String, p_words: String, head: Vector2) -> void:
	if visible and p_words == words and not is_done():
		_t = 999.0 / LETTERS_A_SECOND
		return
	who = p_who
	words = p_words
	_at = head
	_t = 0.0
	_name.text = p_who
	_text.text = p_words
	_text.visible_ratio = 0.0
	visible = true
	_box.reset_size()
	_place.call_deferred()
	Sound.play("open", 1.4, -4.0)


func is_done() -> bool:
	return _text.visible_ratio >= 1.0


func hush() -> void:
	visible = false


func _place() -> void:
	_box.reset_size()
	var x := clampf(_at.x - _box.size.x * 0.4, 4.0, 476.0 - _box.size.x)
	_box.position = Vector2(x, maxf(24.0, _at.y - _box.size.y - 11.0)).round()
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var letters := maxf(1.0, _text.get_total_character_count())
	_text.visible_ratio = clampf(_t * LETTERS_A_SECOND / letters, 0.0, 1.0)
	if _t > letters / LETTERS_A_SECOND + STAYS_S:
		visible = false


func _draw() -> void:
	var foot := _box.position.y + _box.size.y + 1.0
	var x := clampf(_at.x, _box.position.x + 8.0, _box.position.x + _box.size.x - 8.0)
	draw_colored_polygon(PackedVector2Array([Vector2(x - 5, foot - 1), Vector2(x + 5, foot - 1), Vector2(x, foot + 6)]), Color("1a1c26"))
	draw_colored_polygon(PackedVector2Array([Vector2(x - 4, foot - 2), Vector2(x + 4, foot - 2), Vector2(x, foot + 4)]), Color("f2ecd8"))
