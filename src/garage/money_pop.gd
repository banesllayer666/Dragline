class_name MoneyPop
extends Node2D
## "+$250" rising from the header and fading whenever money changes.

const LIFE_S := 1.3

var amount := 0
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE_S:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var k := _t / LIFE_S
	var c := Color("7aff8a") if amount > 0 else Color("ff6a6a")
	var at := Vector2(0, -10.0 * (1.0 - pow(1.0 - k, 2.0)))
	var text := ("+" if amount > 0 else "") + Career.fmt_money(amount)
	var font := PixelSkin.font("strong")
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_RIGHT, 120, 10, 3, Color(0.05, 0.05, 0.08, 1.0 - k * k))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_RIGHT, 120, 10, Color(c, 1.0 - k * k))
