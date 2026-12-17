class_name WorkShow
extends Control
## Work on the car, shown for a moment: the part, the tool or bare hands, and the clock that goes on while you do it.

const LASTS_S := 1.3

var _t := 0.0
var _title := ""
var _how := ""
var _from := ""
var _to := ""
var _pic: Texture2D
var _knock := 0.0
var _sound := "ratchet"


## `how`: "with the car lift" or "by hand"; `from` and `to`: the time before and after.
static func over(parent: Node, title: String, how: String, from: String, to: String, pic: Texture2D, sound := "ratchet") -> WorkShow:
	var w := WorkShow.new()
	w._title = title
	w._how = how
	w._from = from
	w._to = to
	w._pic = pic
	w._sound = sound
	parent.add_child(w)
	return w


func _init() -> void:
	size = Vector2(480, 270)
	z_index = 55
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	_t += delta
	_knock -= delta
	if _knock <= 0.0 and _t < LASTS_S * 0.75:
		_knock = 0.34
		Sound.play(_sound, randf_range(0.92, 1.12))
	modulate.a = 1.0 - smoothstep(0.85, 1.0, _t / LASTS_S)
	queue_redraw()
	if _t >= LASTS_S:
		queue_free()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		queue_free()


func _draw() -> void:
	var k := clampf(_t / (LASTS_S * 0.85), 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.05, 0.55))
	var r := Rect2(130, 92, 220, 84)
	draw_rect(r, Color("0c0c14"))
	draw_rect(r.grow(-1), Color("1a1c26"))
	if _pic != null:
		var turn := sin(_t * 22.0) * 0.05 * (1.0 - k)
		draw_set_transform(Vector2(162, 130), turn, Vector2.ONE)
		draw_texture_rect(_pic, Rect2(-22, -22, 44, 44), false)
		draw_set_transform(Vector2.ZERO)
	var strong := PixelSkin.font("strong")
	draw_string(strong, Vector2(194, 110), Lang.t(_title), HORIZONTAL_ALIGNMENT_LEFT, 150, PixelSkin.FONT_SIZE, PixelSkin.C_TEXT)
	draw_string(PixelSkin.font(), Vector2(194, 122), Lang.t(_how), HORIZONTAL_ALIGNMENT_LEFT, 150, PixelSkin.SMALL, PixelSkin.C_DIM)
	draw_string(PixelSkin.font("head"), Vector2(194, 144), (_from if k < 0.5 else _to), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PixelSkin.C_ACCENT)
	draw_rect(Rect2(194, 154, 144, 8), Color("0c0c14"))
	draw_rect(Rect2(195, 155, 142.0 * k, 6), PixelSkin.C_GO)
