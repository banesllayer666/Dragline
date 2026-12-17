class_name DriverView
extends Node2D
## The player's painted portrait (about 56 pixels tall), in their colours.

var look := DriverLook.new()
## Times _draw ran (tests check drawing works headless).
var draw_count := 0


func _draw() -> void:
	draw_count += 1
	var tex := People.your_face(look)
	if tex != null:
		draw_texture(tex, Vector2.ZERO)
