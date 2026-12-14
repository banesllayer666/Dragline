class_name TrackView
extends Node2D
## Placeholder drag strip: asphalt, beams, distance boards, fence posts. Drawn once.

## Long enough for the parachute stop from any stage-1 trap speed.
const TRACK_END_M := 650.0
const FENCE_SPACING_M := 8.0
const BOARDS := [[18.288, "60'"], [100.584, "330'"], [201.168, "1/8"], [304.8, "1000'"], [402.336, "1/4"]]
const C_ASPHALT := Color("3a3a44")
const C_ASPHALT_DARK := Color("2c2c34")
const C_LINE := Color("e8e8e8")
const C_FENCE := Color("8a8f9e")
const C_BOARD := Color("f2d24b")
const C_BOARD_TEXT := Color("1a1a1a")
const C_GRASS := Color("2f4a2a")

## Where the checkered line is drawn (the venue's distance).
var finish_m := Timeslip.QUARTER_M
var px_per_m := 24.0
var ground_y := 214.0
var lane_count := 1
var lane_spacing := 0.0


func set_lanes(n: int, spacing: float) -> void:
	lane_count = maxi(n, 1)
	lane_spacing = spacing
	queue_redraw()


## Ground line of the top (furthest) lane.
func top_y() -> float:
	return ground_y - (lane_count - 1) * lane_spacing


func _draw() -> void:
	var top := top_y()
	var strip_h := ground_y + 32.0 - (top - 28.0)
	var x0 := -60.0 * px_per_m
	var x1 := TRACK_END_M * px_per_m
	draw_rect(Rect2(x0, top - 40, x1 - x0, 12), C_GRASS)
	draw_rect(Rect2(x0, top - 28, x1 - x0, strip_h), C_ASPHALT)
	draw_rect(Rect2(x0, ground_y + 6, x1 - x0, 26), C_ASPHALT_DARK)
	var dash := -60.0
	while dash < TRACK_END_M:
		draw_rect(Rect2(dash * px_per_m, ground_y + 12, 3.0 * px_per_m, 2), C_LINE)
		dash += 6.0
	var post := -56.0
	while post < TRACK_END_M:
		draw_rect(Rect2(post * px_per_m, top - 54, 2, 16), C_FENCE)
		post += FENCE_SPACING_M
	draw_rect(Rect2(x0, top - 50, x1 - x0, 1), C_FENCE)
	# Lane dividers.
	for lane in range(1, lane_count):
		var ly := ground_y - (lane - 0.5) * lane_spacing
		var d := -60.0
		while d < TRACK_END_M:
			draw_rect(Rect2(d * px_per_m, ly, 2.0 * px_per_m, 1), C_LINE.darkened(0.4))
			d += 5.0
	# Start line and timing beams.
	draw_rect(Rect2(0, top - 28, 2, strip_h), C_LINE)
	for beam_m in [DragRun.PRE_STAGE_M, DragRun.STAGE_M]:
		var bx: float = beam_m * px_per_m
		draw_rect(Rect2(bx - 1, ground_y - 10, 2, 10), Color("c0392b"))
	# Distance boards.
	var font := ThemeDB.fallback_font
	for b in BOARDS:
		var bx: float = b[0] * px_per_m
		draw_rect(Rect2(bx - 1, top - 70, 2, 30), C_FENCE)
		draw_rect(Rect2(bx - 16, top - 84, 32, 14), C_BOARD)
		draw_string(font, Vector2(bx - 14, top - 73), b[1], HORIZONTAL_ALIGNMENT_CENTER, 28, 10, C_BOARD_TEXT)
	# Checkered finish line.
	var fx := finish_m * px_per_m
	for i in int(strip_h / 4.0):
		var c := C_LINE if i % 2 == 0 else Color.BLACK
		draw_rect(Rect2(fx, top - 28 + i * 4, 4, 4), c)
