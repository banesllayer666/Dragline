class_name DriverView
extends Node2D
## A small pixel portrait of the driver (24×28 px): suit, face, hair, helmet under the arm.

const C_OUTLINE := Color("141018")

var look := DriverLook.new()
## Times _draw ran (tests check drawing works headless).
var draw_count := 0


func _draw() -> void:
	draw_count += 1
	var skin := Color(look.skin)
	var hair := Color(look.hair_color)
	var suit := Color(look.suit)
	draw_rect(Rect2(1, 17, 22, 11), C_OUTLINE)
	draw_rect(Rect2(2, 18, 20, 10), suit)
	draw_rect(Rect2(10, 18, 4, 4), suit.lightened(0.3))
	draw_rect(Rect2(5, 4, 14, 14), C_OUTLINE)
	draw_rect(Rect2(6, 5, 12, 12), skin)
	draw_rect(Rect2(8, 9, 2, 2), C_OUTLINE)
	draw_rect(Rect2(14, 9, 2, 2), C_OUTLINE)
	draw_rect(Rect2(10, 13, 4, 1), skin.darkened(0.35))
	match look.hair_style:
		"short":
			draw_rect(Rect2(6, 4, 12, 3), hair)
		"long":
			draw_rect(Rect2(6, 4, 12, 3), hair)
			draw_rect(Rect2(4, 5, 2, 12), hair)
			draw_rect(Rect2(18, 5, 2, 12), hair)
		"mohawk":
			draw_rect(Rect2(10, 0, 4, 6), hair)
		"cap":
			draw_rect(Rect2(5, 3, 14, 4), Color(look.helmet))
			draw_rect(Rect2(17, 5, 5, 2), Color(look.helmet).darkened(0.3))
	draw_circle(Vector2(20, 24), 4.0, C_OUTLINE)
	draw_circle(Vector2(20, 24), 3.0, Color(look.helmet))
