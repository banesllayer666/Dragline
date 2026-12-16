class_name TitleFx
extends Node2D
## Life on the title picture: the neon tube flickers, the starting lights run their countdown, stars twinkle and the
## parked car's headlight breathes. Places are measured on res://art/ui/title.png at 480×270.

const NEON := [[Vector2(205, 76), Vector2(295, 62)], [Vector2(304, 61), Vector2(417, 48)], [Vector2(418, 48), Vector2(480, 84)]]
const LAMP_X := [434.0, 456.0]
const STAGE_Y := [115.0, 126.0]
const AMBER_Y := [136.0, 149.0, 162.0]
const GREEN_Y := 187.0
const HEADLIGHT := Vector2(126, 190)
const CYCLE_S := 7.0

var _t := 0.0
var _dim := 1.0
var _next_flicker := 2.0
var _flicker_left := 0.0
var _dice := RandomNumberGenerator.new()
## Times _draw ran (tests check drawing works headless).
var draw_count := 0


func _process(delta: float) -> void:
	_t += delta
	_next_flicker -= delta
	_flicker_left = maxf(0.0, _flicker_left - delta)
	if _next_flicker <= 0.0:
		_next_flicker = _dice.randf_range(2.5, 7.0)
		_flicker_left = _dice.randf_range(0.15, 0.5)
	_dim = _dice.randf_range(0.1, 0.8) if _flicker_left > 0.0 and not Settings.calm else 1.0
	queue_redraw()


## The lamps lit `t` seconds into a countdown: "stage", "amber1".."amber3", "green".
static func lamps(t: float) -> Array:
	var out := []
	if t > 0.8 and t < 6.2:
		out.append("stage")
	for i in 3:
		if t > 2.5 + i * 0.5 and t < 3.0 + i * 0.5:
			out.append("amber%d" % (i + 1))
	if t > 4.0 and t < 6.2:
		out.append("green")
	return out


func _draw() -> void:
	draw_count += 1
	# The picture shows the tube lit: a flicker paints darkness over it, a steady tube gets a soft glow.
	for seg in NEON:
		if _dim < 1.0:
			draw_line(seg[0], seg[1], Color(0.16, 0.05, 0.07, 0.85 * (1.0 - _dim)), 4.0)
		else:
			draw_line(seg[0], seg[1], Color(1.0, 0.25, 0.25, 0.10 + 0.05 * sin(_t * 3.0)), 8.0)
	var on := lamps(fmod(_t, CYCLE_S))
	for x in LAMP_X:
		for y in STAGE_Y:
			_lamp(Vector2(x, y), Color("fff3c0"), on.has("stage"))
		for i in 3:
			_lamp(Vector2(x, AMBER_Y[i]), Color("ffb020"), on.has("amber%d" % (i + 1)))
		_lamp(Vector2(x, GREEN_Y), Color("3cff6a"), on.has("green"))
	for i in 14:
		var at := Vector2((i * 97 + 31) % 470, (i * 41 + 7) % 44)
		draw_rect(Rect2(at, Vector2.ONE), Color(1, 1, 1, 0.35 + 0.35 * sin(_t * (1.0 + i % 4 * 0.6) + i * 2.0)))
	for r in [9.0, 5.0]:
		draw_circle(HEADLIGHT, r, Color(1.0, 0.85, 0.5, 0.10 + 0.04 * sin(_t * 1.7)))


func _lamp(at: Vector2, c: Color, on: bool) -> void:
	if on:
		draw_circle(at, 8.0, Color(c, 0.25))
		draw_circle(at, 4.0, c)
