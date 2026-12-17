class_name MishapSigns
extends Node2D
## The warning lamp by the dials, and the sign at the edge of the picture with the shape of what is ahead.

const C_LAMP := Color("ff4040")
const C_SIGN := Color("ffd23c")

var what := ""
var animal := ""
var from_seat := false
var seat_left := false
var _t := 0.0


func advance(dt: float) -> void:
	_t += dt
	queue_redraw()


func _draw() -> void:
	var lit := Settings.calm or fmod(_t, 0.5) < 0.32
	if what != "":
		var at := Vector2(398.0 if not seat_left else 4.0, 228.0) if from_seat else Vector2(398, 219)
		draw_rect(Rect2(at, Vector2(77, 14)), Color("0c0c14"))
		draw_rect(Rect2(at + Vector2.ONE, Vector2(75, 12)), Color("1a1c26"))
		# A triangle: the round red lamp beside it means "shift".
		var c := at + Vector2(9, 7)
		if lit:
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(8, 6), c + Vector2(-8, 6)]), Color(C_LAMP, 0.3))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(6, 5), c + Vector2(-6, 5)]), C_LAMP if lit else C_LAMP.darkened(0.6))
		draw_rect(Rect2(c.x - 0.5, c.y - 1.5, 1, 3), Color("0c0c14"))
		draw_rect(Rect2(c.x - 0.5, c.y + 2.5, 1, 1), Color("0c0c14"))
		draw_string(PixelSkin.font("strong"), at + Vector2(18, 10), Lang.t(what), HORIZONTAL_ALIGNMENT_LEFT, 56, 8, Color("f0f0f0") if lit else Color("8a8f9e"))
	if animal != "":
		var c := Vector2(436, 128)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -32), c + Vector2(34, 26), c + Vector2(-34, 26)]), Color("0c0c14"))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -28), c + Vector2(30, 24), c + Vector2(-30, 24)]), C_SIGN if lit else C_SIGN.darkened(0.35))
		var tex := RoadAnimal.shadow(animal, Color("0c0c14"))
		var k := minf(34.0 / tex.get_width(), 30.0 / tex.get_height())  # a cat as easy to see as a deer
		draw_texture_rect(tex, Rect2((c + Vector2(-tex.get_width() * k / 2.0, 21.0 - tex.get_height() * k)).round(), tex.get_size() * k), false)
