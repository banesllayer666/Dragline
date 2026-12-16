class_name TrackView
extends Node2D
## The drag strip in the venue's own surface (Surface): road, verge, edge, beams, distance boards. Drawn once.

## Long enough for the parachute stop from any stage-1 trap speed.
const TRACK_END_M := 650.0
const FENCE_SPACING_M := 8.0
const BOARDS := [[18.288, "60'"], [100.584, "330'"], [201.168, "1/8"], [304.8, "1000'"], [402.336, "1/4"]]
const C_LINE := Color("e8e8e8")
const C_BOARD := Color("1c2a3c")
const C_BOARD_TEXT := Color("f2d24b")
const C_OUTLINE := Color("141018")
const C_RUBBER := Color(0.06, 0.06, 0.08, 0.45)

## Where the checkered line is drawn (the venue's distance).
var finish_m := Timeslip.QUARTER_M
var venue_id := "":
	set(v):
		venue_id = v
		_surface = Surface.of(v)
		_road = Surface.road_tile(v)
		queue_redraw()
var px_per_m := 24.0
var ground_y := 214.0
var lane_count := 1
var lane_spacing := 0.0
## Times _draw ran (tests check drawing works headless).
var draw_count := 0
var _surface := Surface.PLAIN
var _road: Texture2D = Surface.road_tile("")


func _init() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


func set_lanes(n: int, spacing: float) -> void:
	lane_count = maxi(n, 1)
	lane_spacing = spacing
	queue_redraw()


## Ground line of the top (furthest) lane.
func top_y() -> float:
	return ground_y - (lane_count - 1) * lane_spacing


func _draw() -> void:
	draw_count += 1
	var top := top_y()
	var strip_h := ground_y + 32.0 - (top - 28.0)
	var x0 := -60.0 * px_per_m
	var x1 := TRACK_END_M * px_per_m
	var line := Color(_surface.line)
	draw_rect(Rect2(x0, top - 40, x1 - x0, 12), Color(_surface.verge))
	_draw_tufts(x0, x1, top)
	_draw_edge(x0, x1, top)
	draw_texture_rect(_road, Rect2(x0, top - 28, x1 - x0, strip_h), true)
	draw_rect(Rect2(x0, top - 28, x1 - x0, 1), line.darkened(0.25))
	# The near side of the road, in shadow.
	draw_rect(Rect2(x0, ground_y + 8, x1 - x0, 24), Color(0, 0, 0, 0.22))
	_dashes(x0, x1, ground_y + 13, 3.0, 6.0, 2, line)
	for lane in range(1, lane_count):
		_dashes(x0, x1, ground_y - (lane - 0.5) * lane_spacing, 2.0, 5.0, 1, line.darkened(0.35))
	for lane in lane_count:
		_draw_rubber(ground_y - lane * lane_spacing)
	_draw_start(top, strip_h, line)
	_draw_boards(top)
	_draw_finish(top, strip_h)


func _dashes(x0: float, x1: float, y: float, on_m: float, every_m: float, h: float, c: Color) -> void:
	var x := x0
	while x < x1:
		draw_rect(Rect2(x, y, on_m * px_per_m, h), c)
		x += every_m * px_per_m


## Lighter and darker flecks on the verge, the same every time.
func _draw_tufts(x0: float, x1: float, top: float) -> void:
	var c := Color(_surface.verge)
	var x := x0
	var k := 0
	while x < x1:
		draw_rect(Rect2(x, top - 39 + (k * 7) % 9, 3 + k % 3, 1), c.lightened(0.12) if k % 2 else c.darkened(0.2))
		x += 9 + (k * 5) % 11
		k += 1


## What runs along the far side: a painted wall, a steel rail, a post fence, a kerb or nothing.
func _draw_edge(x0: float, x1: float, top: float) -> void:
	var c := Color(_surface.post)
	var w := x1 - x0
	match _surface.edge:
		"wall":
			draw_rect(Rect2(x0, top - 52, w, 14), C_OUTLINE)
			draw_rect(Rect2(x0, top - 51, w, 12), c)
			draw_rect(Rect2(x0, top - 51, w, 2), c.lightened(0.25))
			draw_rect(Rect2(x0, top - 42, w, 3), c.darkened(0.3))
			var x := x0
			while x < x1:
				draw_rect(Rect2(x, top - 51, 1, 12), c.darkened(0.4))
				x += 4.0 * px_per_m
		"rail":
			_posts(x0, x1, top - 50, 12, 4.0, c.darkened(0.35))
			draw_rect(Rect2(x0, top - 51, w, 7), C_OUTLINE)
			draw_rect(Rect2(x0, top - 50, w, 5), c)
			draw_rect(Rect2(x0, top - 48, w, 1), c.darkened(0.35))
			draw_rect(Rect2(x0, top - 50, w, 1), c.lightened(0.3))
		"fence":
			_posts(x0, x1, top - 54, 16, FENCE_SPACING_M / 2.0, c)
			draw_rect(Rect2(x0, top - 51, w, 1), c.darkened(0.15))
			draw_rect(Rect2(x0, top - 45, w, 1), c.darkened(0.3))
		"kerb":
			var x := x0
			var k := 0
			while x < x1:
				draw_rect(Rect2(x, top - 32, 24, 4), c if k % 2 else Color("c8c8cc"))
				x += 24
				k += 1
			draw_rect(Rect2(x0, top - 29, w, 1), C_OUTLINE)


func _posts(x0: float, x1: float, y: float, h: float, every_m: float, c: Color) -> void:
	var x := x0
	while x < x1:
		draw_rect(Rect2(x - 1, y, 4, h), C_OUTLINE)
		draw_rect(Rect2(x, y + 1, 2, h - 1), c)
		x += every_m * px_per_m


## Burnout and launch marks, fading out over the first 30 m.
func _draw_rubber(y: float) -> void:
	for k in 10:
		var x := (-7.0 + k * 3.6) * px_per_m
		var c := C_RUBBER
		c.a *= 1.0 - k / 10.0
		draw_rect(Rect2(x, y - 2, 3.6 * px_per_m, 2), c)
		draw_rect(Rect2(x, y + 2, 3.6 * px_per_m, 1), Color(c, c.a * 0.6))


## The start line, the timing beams in every lane and the starting lights on their pole.
func _draw_start(top: float, strip_h: float, line: Color) -> void:
	draw_rect(Rect2(0, top - 28, 3, strip_h), line)
	for lane in lane_count:
		var y := ground_y - lane * lane_spacing
		for beam_m in [DragRun.PRE_STAGE_M, DragRun.STAGE_M]:
			var bx: float = beam_m * px_per_m
			draw_rect(Rect2(bx - 2, y - 5, 4, 6), C_OUTLINE)
			draw_rect(Rect2(bx - 1, y - 4, 2, 4), Color("ff4a3a"))
	var tx := 3.0 * px_per_m
	draw_rect(Rect2(tx - 1, top - 60, 4, 34), C_OUTLINE)
	draw_rect(Rect2(tx, top - 60, 2, 33), Color("8a8f9e"))
	draw_rect(Rect2(tx - 5, top - 96, 12, 40), C_OUTLINE)
	draw_rect(Rect2(tx - 4, top - 95, 10, 38), Color("2a2a34"))
	for i in 6:
		var c: Color = [Color("6a6450"), Color("7a5818"), Color("7a5818"), Color("7a5818"), Color("1f5a2c"), Color("6a1c1c")][i]
		draw_rect(Rect2(tx - 3, top - 93 + i * 6, 3, 4), c)
		draw_rect(Rect2(tx + 2, top - 93 + i * 6, 3, 4), c)


func _draw_boards(top: float) -> void:
	var font := PixelSkin.font("strong")
	for b in BOARDS:
		if b[0] > finish_m + 1.0:
			continue
		var bx: float = b[0] * px_per_m
		for leg in [-12, 10]:
			draw_rect(Rect2(bx + leg, top - 72, 3, 34), C_OUTLINE)
		draw_rect(Rect2(bx - 19, top - 88, 38, 17), C_OUTLINE)
		draw_rect(Rect2(bx - 18, top - 87, 36, 15), C_BOARD_TEXT.darkened(0.35))
		draw_rect(Rect2(bx - 17, top - 86, 34, 13), C_BOARD)
		draw_string(font, Vector2(bx - 17, top - 76), b[1], HORIZONTAL_ALIGNMENT_CENTER, 34, 10, C_BOARD_TEXT)


## A chequered band across the road and a chequered banner over it.
func _draw_finish(top: float, strip_h: float) -> void:
	var fx := finish_m * px_per_m
	for i in int(strip_h / 4.0):
		for k in 3:
			draw_rect(Rect2(fx + k * 4, top - 28 + i * 4, 4, 4), C_LINE if (i + k) % 2 == 0 else Color("1a1a20"))
	for k in 12:
		for j in 2:
			draw_rect(Rect2(fx - 18 + k * 4, top - 104 + j * 4, 4, 4), C_LINE if (k + j) % 2 == 0 else Color("1a1a20"))
	draw_rect(Rect2(fx - 19, top - 105, 1, 67), C_OUTLINE)
	draw_rect(Rect2(fx + 30, top - 105, 1, 67), C_OUTLINE)
