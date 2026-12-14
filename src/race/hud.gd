class_name Hud
extends Node2D
## Staging bulbs, tree, tach with shift light, gear, speed, NOS bottle, hints. 480×270 screen.

const C_PANEL := Color(0, 0, 0, 0.55)
const C_DIM := Color("3a3a3a")
const C_AMBER := Color("ffb020")
const C_GREEN := Color("3cff6a")
const C_RED := Color("ff3030")
const C_STAGE := Color("fff3c0")
const C_TEXT := Color("f0f0f0")
const C_TACH := Color("4ad0ff")
const C_REDLINE := Color("ff4040")
const TACH_MAX_RPM := 7500.0
const FONT_SIZE := 10

var run: DragRun
## Speed shown on the dash; the race scene sets it (it keeps slowing under the parachute).
var display_speed_mps := 0.0
## Set in multi-car races: all lanes, and which one is the human (empty for a solo pass).
var lanes: Array[DragRun] = []
var human_lane := 0
## Shown when a contracted driver is racing your car.
var watch_text := ""


## The human's place by distance covered (1 = leading), or 0 outside a multi-car race.
func current_place() -> int:
	if lanes.size() < 2:
		return 0
	var mine := lanes[human_lane].front_m
	var place := 1
	for i in lanes.size():
		if i != human_lane and lanes[i].front_m > mine:
			place += 1
	return place


func _draw() -> void:
	if run == null:
		return
	var font := ThemeDB.fallback_font
	_draw_tree(font)
	_draw_dash(font)
	if lanes.size() > 1:
		draw_string(font, Vector2(0, 54), "Position %d / %d" % [current_place(), lanes.size()],
			HORIZONTAL_ALIGNMENT_CENTER, 480, FONT_SIZE, C_TEXT)
	if watch_text != "":
		draw_string(font, Vector2(0, 66), watch_text, HORIZONTAL_ALIGNMENT_CENTER, 480, FONT_SIZE, C_TEXT)
	var hint := _hint()
	if hint != "":
		draw_string(font, Vector2(0, 22), hint, HORIZONTAL_ALIGNMENT_CENTER, 480, FONT_SIZE, C_TEXT)
	if run.car.shift_log.size() > 0:
		var last: Dictionary = run.car.shift_log[-1]
		if run.car.time_s - last.time_s < 1.5:
			draw_string(font, Vector2(0, 40), "%d>%d %s" % [last.from_gear, last.to_gear, last.quality.to_upper()],
				HORIZONTAL_ALIGNMENT_CENTER, 480, FONT_SIZE, _quality_color(last.quality))


func _draw_tree(font: Font) -> void:
	draw_rect(Rect2(6, 6, 28, 116), C_PANEL)
	var lit: Array[String] = []
	if run.tree != null:
		lit = run.tree.lit_lights(run.time_s)
	_bulb(Vector2(20, 16), C_STAGE if run.pre_stage_lit() else C_DIM, 4)
	_bulb(Vector2(20, 28), C_STAGE if run.stage_lit() else C_DIM, 4)
	for i in 3:
		var name := "amber%d" % (i + 1)
		_bulb(Vector2(20, 44 + i * 14), C_AMBER if lit.has(name) else C_DIM, 5)
	_bulb(Vector2(20, 90), C_GREEN if lit.has("green") else C_DIM, 5)
	var red := run.timeslip != null and run.timeslip.red_light()
	_bulb(Vector2(20, 106), C_RED if red else C_DIM, 5)
	draw_string(font, Vector2(6, 132), tree_label(), HORIZONTAL_ALIGNMENT_CENTER, 28, 8, C_TEXT)


func _draw_dash(font: Font) -> void:
	var car := run.car
	draw_rect(Rect2(6, 236, 468, 30), C_PANEL)
	var w := 220.0
	draw_rect(Rect2(12, 242, w, 10), C_DIM)
	var fill := clampf(car.engine_rpm / TACH_MAX_RPM, 0.0, 1.0) * w
	draw_rect(Rect2(12, 242, fill, 10), C_REDLINE if car.engine_rpm >= car.spec.shift_light_rpm else C_TACH)
	var red_x := 12 + car.spec.shift_light_rpm / TACH_MAX_RPM * w
	draw_rect(Rect2(red_x, 240, 1, 14), C_REDLINE)
	draw_string(font, Vector2(12, 263), "%5d RPM" % int(car.engine_rpm), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, C_TEXT)
	_bulb(Vector2(244, 247), C_RED if car.shift_light_on() else C_DIM, 5)
	var gear_txt := "-" if car.is_shifting else str(car.gear)
	draw_string(font, Vector2(258, 256), "G %s" % gear_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_TEXT)
	draw_string(font, Vector2(300, 256), "%3d MPH" % int(display_speed_mps * Timeslip.MPS_TO_MPH),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_TEXT)
	draw_string(font, Vector2(390, 250), "NOS", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, _nos_color())
	var cap := maxf(car.spec.nos_capacity_s, 0.001)
	draw_rect(Rect2(412, 244, 56, 6), C_DIM)
	draw_rect(Rect2(412, 244, 56 * car.nos_remaining_s / cap, 6), _nos_color())
	if car.wheelspin and run.phase == DragRun.Phase.RUNNING:
		draw_string(font, Vector2(390, 262), "SPIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, C_AMBER)


func _nos_color() -> Color:
	return Color("5ab4ff") if run.car.nos_active else Color("2a6a9a")


func _bulb(c: Vector2, color: Color, r: float) -> void:
	draw_circle(c, r + 1, Color.BLACK)
	draw_circle(c, r, color)


func _hint() -> String:
	match run.phase:
		DragRun.Phase.STAGING:
			if not run.pre_stage_lit() and run.car.tyre_heat < 0.5:
				return "Burnout: THROTTLE + TRANSBRAKE - then THROTTLE to creep in"
			return "Hold THROTTLE to creep into the beams"
		DragRun.Phase.STAGED:
			return "Staged! Hold TRANSBRAKE (Space) to arm the tree"
		DragRun.Phase.TREE:
			return "Rev it... release TRANSBRAKE on green"
		DragRun.Phase.FINISHED:
			if run.disqualified_reason != "":
				if lanes.size() > 1:
					return run.disqualified_reason + "  -  waiting for the others"
				return run.disqualified_reason + "  -  R to restart"
	return ""


func _quality_color(q: String) -> Color:
	match q:
		"perfect":
			return C_GREEN
		"early", "late":
			return C_AMBER
		"over_rev":
			return C_RED
	return C_TEXT


func tree_label() -> String:
	if run == null:
		return ""
	return "PRO" if run.tree_type == ChristmasTree.TreeType.PRO else "FULL"
