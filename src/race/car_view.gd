class_name CarView
extends Node2D
## Placeholder pixel car (~108×36 px), side-on, facing right.
## Origin = front bumper at ground level.

const C_OUTLINE := Color("141018")
const C_WINDOW := Color("9cd3f0")
const C_GLINT := Color("e8f6ff")
const C_TYRE := Color("1e1e22")
const C_RIM := Color("8a6a4a")
const C_SMOKE := Color(0.85, 0.85, 0.85, 0.7)
const C_NOS := Color("5ab4ff")
const WHEEL_R := 9.0
const FRONT_WHEEL_X := -22.0
const REAR_WHEEL_X := -86.0

## Paint; highlight and shadow tones are derived from it.
var body_color := Color("c8282d")
## Driver name drawn above the car (empty = none).
var label := ""
var wheel_angle := 0.0
var spinning := false
var nos_on := false
var _smoke_t := 0.0


func update_state(wheel_speed_mps: float, p_spinning: bool, p_nos: bool, dt: float, px_per_m: float) -> void:
	wheel_angle = fmod(wheel_angle + wheel_speed_mps * px_per_m / WHEEL_R * dt, TAU)
	spinning = p_spinning
	nos_on = p_nos
	_smoke_t += dt
	queue_redraw()


func _draw() -> void:
	# Outline pass (1 px bigger), then fills.
	draw_rect(Rect2(-109, -25, 110, 17), C_OUTLINE)
	draw_rect(Rect2(-79, -36, 50, 12), C_OUTLINE)
	var hi := body_color.lightened(0.25)
	var shadow := body_color.darkened(0.3)
	draw_rect(Rect2(-108, -24, 108, 15), body_color)
	draw_rect(Rect2(-108, -24, 108, 3), hi)
	draw_rect(Rect2(-108, -12, 108, 3), shadow)
	draw_rect(Rect2(-78, -35, 48, 11), body_color)
	draw_rect(Rect2(-74, -33, 18, 8), C_WINDOW)
	draw_rect(Rect2(-54, -33, 20, 8), C_WINDOW)
	draw_line(Vector2(-70, -26), Vector2(-64, -32), C_GLINT)
	draw_rect(Rect2(-112, -28, 10, 3), C_OUTLINE)  # rear wing
	draw_rect(Rect2(-2, -20, 3, 4), Color("ffe08a"))  # headlight
	for wx in [FRONT_WHEEL_X, REAR_WHEEL_X]:
		var c := Vector2(wx, -WHEEL_R)
		draw_circle(c, WHEEL_R + 1, C_OUTLINE)
		draw_circle(c, WHEEL_R, C_TYRE)
		draw_circle(c, 4.5, C_RIM)
		draw_line(c, c + Vector2(cos(wheel_angle), sin(wheel_angle)) * 4.5, C_OUTLINE, 2.0)
	if spinning:
		for i in 3:
			var off := fmod(_smoke_t * 40.0 + i * 7.0, 21.0)
			draw_circle(Vector2(REAR_WHEEL_X - 10 - off, -6 - off * 0.4), 4 + off * 0.2, C_SMOKE)
	if nos_on:
		draw_rect(Rect2(-118, -14, 8, 3), C_NOS)
		draw_rect(Rect2(-114, -15, 4, 5), Color.WHITE)
	if label != "":
		# Keep the tag ~8 px on screen whatever the car scale.
		var fs := int(round(8.0 / maxf(scale.y, 0.01)))
		draw_string(ThemeDB.fallback_font, Vector2(-108, -40), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
