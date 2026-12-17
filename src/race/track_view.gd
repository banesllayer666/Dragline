class_name TrackView
extends Node2D
## The drag strip in the venue's own surface (Surface): road, verge, edge, beams, distance boards. Drawn once.

## Long enough for the braking from any stage-1 trap speed.
const TRACK_END_M := 650.0
const FENCE_SPACING_M := 8.0
const BOARDS := [[18.288, "18 m"], [100.584, "100 m"], [201.168, "201 m"], [304.8, "305 m"], [402.336, "402 m"], [804.672, "805 m"], [1207.008, "1207 m"], [1609.344, "1609 m"]]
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
## Somebody with a flag starts the race: no lights on a pole.
var flag_start := false
var px_per_m := 24.0
var ground_y := 214.0
var lane_count := 1
var lane_spacing := 0.0
## Times _draw ran (tests check drawing works headless).
var draw_count := 0
## How dark each lane's rubber is and where it has a bump, front lane first (empty = all alike); and who stands ahead of the
## line: [[lane, metres], ...].
var inks: Array = []
var bumps: Array = []
var stands: Array = []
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
	var x1 := maxf(TRACK_END_M, finish_m + 260.0) * px_per_m
	var line := Color(_surface.line)
	draw_rect(Rect2(x0, top - 40, x1 - x0, 12), Color(_surface.verge))
	_draw_tufts(x0, x1, top)
	if venue_id != TestGround.ID:
		_draw_people(top)
	_draw_edge(x0, x1, top)
	draw_texture_rect(_road, Rect2(x0, top - 28, x1 - x0, strip_h), true)
	draw_rect(Rect2(x0, top - 28, x1 - x0, 1), line.darkened(0.25))
	# The near side of the road, in shadow.
	draw_rect(Rect2(x0, ground_y + 8, x1 - x0, 24), Color(0, 0, 0, 0.22))
	_dashes(x0, x1, ground_y + 13, 3.0, 6.0, 2, line)
	for lane in range(1, lane_count):
		_dashes(x0, x1, ground_y - (lane - 0.5) * lane_spacing, 2.0, 5.0, 1, line.darkened(0.35))
	for lane in lane_count:
		_draw_rubber(ground_y - lane * lane_spacing, float(inks[lane]) if lane < inks.size() else 1.0)
		if lane < bumps.size() and float(bumps[lane]) > 0.0:
			_draw_bump(ground_y - lane * lane_spacing, float(bumps[lane]))
	_draw_start(top, strip_h, line)
	_draw_boards(top)
	_draw_finish(top, strip_h)


## People along the fence, thick at the start and the finish, the same ones all night.
func _draw_people(top: float) -> void:
	var k := People.TALL / 118.0 * (1.0 if lane_count <= 2 else 0.7)
	var dice := RandomNumberGenerator.new()
	dice.seed = (venue_id + "people").hash()
	var bag := []  # everybody once before anybody again
	for spot in [[-9.0, 24.0, 22], [finish_m - 16.0, finish_m + 10.0, 14], [60.0, finish_m - 30.0, 18]]:
		for i in spot[2]:
			if bag.is_empty():
				bag = range(People.CROWD).filter(func(k): return k != People.FLAG)
			var tex := People.onlooker(bag.pop_at(dice.randi_range(0, bag.size() - 1)))
			var x: float = lerpf(spot[0], spot[1], (i + dice.randf_range(0.1, 0.9)) / spot[2]) * px_per_m
			var y := top - 40.0 - dice.randf_range(0.0, 3.0)
			var flip := dice.randf() < 0.5
			if tex != null and absf(x - 3.0 * px_per_m) > 14.0:
				var size := tex.get_size() * k
				draw_texture_rect(tex, Rect2(x - size.x / 2.0, y - size.y, -size.x if flip else size.x, size.y), false, Color(0.72, 0.72, 0.8))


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


## A joint in the road that has sunk: two seams and darker tar between them.
func _draw_bump(y: float, at_m: float) -> void:
	var x := at_m * px_per_m
	draw_rect(Rect2(x, y - 8, Lanes.BUMP_LONG_M * px_per_m, 15), Color(0, 0, 0, 0.28))
	for seam in [x, x + Lanes.BUMP_LONG_M * px_per_m]:
		draw_rect(Rect2(seam, y - 8, 1, 15), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(seam + 1, y - 8, 1, 15), Color(1, 1, 1, 0.14))


## Burnout and launch marks, fading out over the first 30 m. `ink`: how many cars have left theirs in this lane.
func _draw_rubber(y: float, ink := 1.0) -> void:
	for k in 10:
		var x := (-7.0 + k * 3.6) * px_per_m
		var c := C_RUBBER
		c.a *= (1.0 - k / 10.0) * ink
		if not inks.is_empty():  # two lanes that differ: the stain round the tracks tells them apart
			draw_rect(Rect2(x, y - 7, 3.6 * px_per_m, 13), Color(c, c.a * 0.4 * ink))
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
	for s in stands:  # chalk on the road, where the one with the head start stands
		draw_rect(Rect2(s[1] * px_per_m - 1.0, ground_y - s[0] * lane_spacing - 9.0, 3, 16), Color("f2eee3"))
	if flag_start:
		var tex := People.body("crowd_12")
		if tex != null:
			var size := tex.get_size() * (People.TALL / 118.0)
			draw_texture_rect(tex, Rect2(3.0 * px_per_m - size.x / 2.0, top - 22.0 - size.y, size.x, size.y), false)
		return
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
