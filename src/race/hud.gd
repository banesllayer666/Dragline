class_name Hud
extends Node2D
## Staging bulbs, tree, tach with shift light, gear, speed, NOS bottle, hints. 480×270 screen.

const C_AMBER := Color("ffb020")
const C_GREEN := Color("3cff6a")
const C_RED := Color("ff3030")
const C_STAGE := Color("fff3c0")
const C_TEXT := Color("f0f0f0")
const C_TACH := Color("4ad0ff")
const C_REDLINE := Color("ff4040")
const TACH_MAX_RPM := 7500.0
const FONT_SIZE := 10
const TACH_SEGMENTS := 44

var run: DragRun
## Speed shown on the dash; the race scene sets it (it keeps slowing under the brakes).
var display_speed_mps := 0.0
## Engine revs as shown (they fall after the finish); negative = the car's own.
var revs := -1.0
## Set in multi-car races: all lanes, and which one is the human (empty for a solo pass).
var lanes: Array[DragRun] = []
var human_lane := 0
## Shown when a contracted driver is racing your car.
var watch_text := ""
## The race is seen from the driver's seat: the car's own dials do the dashboard's work.
var from_seat := false
## The first races: say when to shift. Not while a driver of yours is at the wheel.
var coach := false
var from_ai := false
## Seconds left to line up once a rival is ready (-1 = nobody waits).
var stage_left_s := -1.0
## The timeslip is out: it says the rest.
var slip_out := false
## Somebody else says what to do (Lesson).
var taught := false
## Who is in which lane, until you leave; what to do when somebody has the break; and the metres each lane starts ahead.
var lane_text := ""
var start_hint := ""
var ahead: Array[float] = []
## Perfect shifts in a row on this run (ShiftRow.of), how long ago the last one was, and whether you are the one who shifts.
var row := {"now": 0, "best": 0, "good": 0, "of": 0}
var row_age := 9.0
var yours := true


## The human's place by distance covered (1 = leading), or 0 outside a multi-car race.
func current_place() -> int:
	if lanes.size() < 2:
		return 0
	var mine := _front(human_lane)
	var place := 1
	for i in lanes.size():
		if i != human_lane and _front(i) > mine:
			place += 1
	return place


func _front(i: int) -> float:
	return lanes[i].front_m + (ahead[i] if i < ahead.size() else 0.0)


func _draw() -> void:
	if run == null:
		return
	var font := PixelSkin.font("strong")
	if run.tree_type == ChristmasTree.TreeType.FLAG:
		_draw_flag(font)
	else:
		_draw_tree(font)
	if run.phase < DragRun.Phase.RUNNING:
		_draw_tyres(font)
	if from_seat:
		_draw_corner()
	else:
		_draw_dash(font)
	if lanes.size() > 1 and run.phase != DragRun.Phase.FINISHED:
		_caption(font, 54, "%d of %d" % [current_place(), lanes.size()], C_TEXT)
	if watch_text != "":
		_caption(font, 70, watch_text, C_TEXT)
	if lane_text != "" and run.phase < DragRun.Phase.RUNNING:
		_caption(font, 86 if watch_text != "" else 70, lane_text, C_TEXT)
	if yours and int(row.now) > 0 and not slip_out:
		_draw_row(font)
	var hint := _hint() if not slip_out and not taught else ""
	if hint != "":
		_caption(font, 37, hint, C_TEXT)  # clear of the buttons
	if run.car.shift_log.size() > 0 and hint == "":
		var last: Dictionary = run.car.shift_log[-1]
		if run.car.time_s - last.time_s < 1.5:
			_caption(font, 37, "Gear %d: %s" % [last.to_gear, {"perfect": "perfect shift", "early": "too early", "late": "too late", "over_rev": "over-revved"}.get(last.quality, last.quality)],
				_quality_color(last.quality))


const ROW_POP_S := 0.18


## How tall the number of good shifts is: a moment bigger when it goes up, unless the player wants less of that.
func row_size() -> int:
	return row_size_at_rest() + (6 if row_age < ROW_POP_S and not Settings.calm else 0)


static func row_size_at_rest() -> int:
	return 16


## Perfect shifts in a row, under the buttons: the number, and a tick for each on a plate.
func _draw_row(font: Font) -> void:
	var n := int(row.now)
	var words := Lang.t("in a row" if n > 1 else "good shift")
	var wide := maxf(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x, n * 9.0 - 2.0)
	var r := Rect2(474.0 - wide - 30.0, 24, wide + 30.0, 25)
	_plate(r, Color("1a1c26"))
	draw_string(PixelSkin.font("head"), Vector2(r.position.x + 1, r.position.y + 12.5 + row_size() * 0.36), str(n), HORIZONTAL_ALIGNMENT_CENTER, 22, row_size(), C_GREEN)
	draw_string(font, Vector2(r.position.x + 25, r.position.y + 10), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, C_TEXT)
	for i in n:
		var at := Vector2(r.position.x + 25 + i * 9, r.position.y + 14)
		for p in [[0, 3], [1, 4], [2, 5], [3, 4], [4, 3], [5, 2], [6, 1]]:
			draw_rect(Rect2(at + Vector2(p[0], p[1]), Vector2(1, 2)), C_GREEN)


## From the seat: only gear, speed and nitrous, small in the corner, for the dials that are hard to read.
func _draw_corner() -> void:
	var car := run.car
	var left := 4.0 if CockpitData.of(CarCatalog.id_for_name(car.spec.display_name)).x > 240.0 else 398.0
	_plate(Rect2(left, 246, 78, 20), Color("1a1c26"))
	draw_string(PixelSkin.font("head"), Vector2(left + 5, 262), "-" if car.is_shifting else str(car.gear), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PixelSkin.C_ACCENT)
	draw_string(PixelSkin.font("head"), Vector2(left + 18, 261), "%d km/h" % int(display_speed_mps * 3.6), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, C_TEXT)
	if car.spec.nos_capacity_s > 0.0:
		draw_rect(Rect2(left + 58, 251, 15, 10), Color("0c0c14"))
		draw_rect(Rect2(left + 59, 252, 13.0 * car.nos_remaining_s / car.spec.nos_capacity_s, 8), _nos_color())


## A line of text in the middle of the screen, on a plate so any backdrop leaves it readable.
func _caption(font: Font, y: float, text: String, colour: Color) -> void:
	text = Lang.t(text)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 14.0
	draw_rect(Rect2(240 - w / 2.0, y - 11, w, 15), Color(0.05, 0.055, 0.08, 0.82))
	draw_string(font, Vector2(240 - w / 2.0 + 7.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, colour)


## The starting lights on their pole: a steel box with hooded lamps, two a row as on a real one.
func _draw_tree(font: Font) -> void:
	_plate(Rect2(5, 5, 30, 118), Color("1a1c26"))
	var lit: Array[String] = []
	if run.tree != null:
		lit = run.tree.lit_lights(run.time_s)
	for x in [14, 26]:
		_lamp(Vector2(x, 15), C_STAGE, run.pre_stage_lit(), 3.0)
		_lamp(Vector2(x, 27), C_STAGE, run.stage_lit(), 3.0)
		for i in 3:
			_lamp(Vector2(x, 43 + i * 15), C_AMBER, lit.has("amber%d" % (i + 1)), 4.0)
		_lamp(Vector2(x, 89), C_GREEN, lit.has("green"), 4.0)
		_lamp(Vector2(x, 106), C_RED, run.timeslip != null and run.timeslip.red_light(), 4.0)
	draw_rect(Rect2(9, 34, 22, 1), Color("3a4056"))
	_plate(Rect2(5, 124, 30, 11), Color("1a1c26"))
	draw_string(font, Vector2(6, 132), tree_label(), HORIZONTAL_ALIGNMENT_CENTER, 28, 8, PixelSkin.C_ACCENT)


const THERMO_TOP_C := 130.0
const C_COLD := Color("5ab4ff")


## The thermometer of the driven tyres beside the lights, with what they like in green.
func _draw_tyres(font: Font) -> void:
	var car := run.car
	var x := 37.0 if run.tree_type != ChristmasTree.TreeType.FLAG else 51.0
	_plate(Rect2(x, 5, 20, 106), Color("1a1c26"))  # short enough to leave the names over the cars free
	var tube := Rect2(x + 4, 16, 6, 80)
	draw_rect(tube.grow(1), Color("0c0c14"))
	draw_rect(tube, Color("141a28"))
	var at := func(c: float) -> float: return tube.end.y - clampf(c / THERMO_TOP_C, 0.0, 1.0) * tube.size.y
	var low: float = at.call(car.spec.tyre_opt_c - car.spec.tyre_window_c)
	var high: float = at.call(car.spec.tyre_opt_c + car.spec.tyre_window_c)
	draw_rect(Rect2(tube.position.x, high, tube.size.x, low - high), Color(C_GREEN, 0.35))
	draw_rect(Rect2(tube.end.x + 2, high, 3, low - high), C_GREEN)
	draw_rect(Rect2(tube.end.x + 2, tube.position.y, 3, maxf(0.0, high - tube.position.y)), Color(C_RED, 0.55))
	var colour: Color = [C_COLD, C_GREEN, C_RED][car.tyre_state() + 1]
	var top: float = at.call(car.tyre_c)
	draw_rect(Rect2(tube.position.x + 1, top, tube.size.x - 2, tube.end.y - top), colour)
	draw_rect(Rect2(tube.position.x - 1, roundf(top), tube.size.x + 2, 1), C_TEXT)
	draw_string(font, Vector2(x + 1, 13), Lang.t("TYRES"), HORIZONTAL_ALIGNMENT_CENTER, 18, 6, PixelSkin.C_ACCENT)
	draw_string(font, Vector2(x + 1, 107), "%d°" % roundi(car.tyre_c), HORIZONTAL_ALIGNMENT_CENTER, 19, 8, colour)


## No lights down here: the staging lamps, and the flag that is up until it isn't.
func _draw_flag(font: Font) -> void:
	_plate(Rect2(5, 5, 44, 92), Color("1a1c26"))
	for x in [20, 34]:
		_lamp(Vector2(x, 15), C_STAGE, run.pre_stage_lit(), 3.0)
		_lamp(Vector2(x, 27), C_STAGE, run.stage_lit(), 3.0)
	draw_rect(Rect2(9, 34, 36, 1), Color("3a4056"))
	if start_hint != "":  # nobody holds a flag: they watch each other
		_plate(Rect2(5, 98, 44, 11), Color("1a1c26"))
		draw_string(font, Vector2(6, 106), Lang.t("BREAK"), HORIZONTAL_ALIGNMENT_CENTER, 42, 8, PixelSkin.C_ACCENT)
		return
	var down := run.tree != null and run.time_s >= run.tree.green_time_s()
	var up := run.tree != null and not down
	var red := run.timeslip != null and run.timeslip.red_light()
	var c := C_RED if red else (C_GREEN if down else (C_TEXT if up else C_TEXT.darkened(0.6)))
	var hand := Vector2(13, 80)
	var tip := hand + (Vector2(26, 2) if down else Vector2(3, -40))
	draw_line(hand, tip, Color("c8a060"), 2.0)
	for i in 5:
		for k in 3:
			var at := tip + (Vector2(-4 - i * 4, 1 + k * 4) if down else Vector2(1 + i * 4, k * 4))
			draw_rect(Rect2(at, Vector2(4, 4)), c if (i + k) % 2 == 0 else c.darkened(0.35))
	_plate(Rect2(5, 98, 44, 11), Color("1a1c26"))
	draw_string(font, Vector2(6, 106), Lang.t("FLAG" if not down else ("TOO SOON" if red else "GO")), HORIZONTAL_ALIGNMENT_CENTER, 42, 8, PixelSkin.C_ACCENT)


## A lamp with a hood over it; lit ones glow.
func _lamp(c: Vector2, color: Color, on: bool, r: float) -> void:
	if on:
		draw_circle(c, r + 3.0, Color(color, 0.22))
	draw_circle(c, r + 1.0, Color("0c0c14"))
	draw_circle(c, r, color if on else color.darkened(0.78))
	draw_rect(Rect2(c.x - 1, c.y - r * 0.5 - 1, 2, 1), Color(1, 1, 1, 0.85) if on else Color(1, 1, 1, 0.12))
	draw_rect(Rect2(c.x - r - 1, c.y - r - 2, r * 2 + 2, 1), Color("4a5068"))


## A steel plate with a light top edge, as on the menus (PixelSkin).
func _plate(r: Rect2, face: Color) -> void:
	draw_rect(r, Color("0c0c14"))
	draw_rect(r.grow(-1), face)
	draw_rect(Rect2(r.position + Vector2.ONE, Vector2(r.size.x - 2, 1)), face.lightened(0.2))
	draw_rect(Rect2(r.position.x + 1, r.end.y - 2, r.size.x - 2, 1), face.darkened(0.4))


## The dashboard: a segmented rev counter, shift lamp, gear window, speed, and the NOS bottle.
func _draw_dash(font: Font) -> void:
	var car := run.car
	_plate(Rect2(5, 234, 470, 33), Color("1a1c26"))
	_plate(Rect2(10, 238, 226, 15), Color("0e1018"))
	var red_at := car.spec.shift_light_rpm / TACH_MAX_RPM
	var rpm := revs if revs >= 0.0 else car.engine_rpm
	var now := clampf(rpm / TACH_MAX_RPM, 0.0, 1.0)
	for i in TACH_SEGMENTS:
		var at := (i + 0.5) / TACH_SEGMENTS
		var c := C_REDLINE if at >= red_at else (C_AMBER if at >= red_at - 0.1 else C_TACH)
		draw_rect(Rect2(13 + i * 5, 241, 4, 9), c if at <= now else c.darkened(0.8))
	for k in range(0, 5):
		draw_string(font, Vector2(9 + k * 1000.0 / TACH_MAX_RPM * 220.0, 263), str(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, PixelSkin.C_DIM)
	draw_string(font, Vector2(150, 263), "%5d RPM" % int(rpm), HORIZONTAL_ALIGNMENT_RIGHT, 84, 8, C_TEXT)
	_lamp(Vector2(247, 248), C_RED, car.shift_light_on(), 6.0)
	_plate(Rect2(260, 238, 22, 25), Color("0e1018"))
	draw_string(font, Vector2(260, 257), "-" if car.is_shifting else str(car.gear), HORIZONTAL_ALIGNMENT_CENTER, 22, 16, PixelSkin.C_ACCENT)
	_plate(Rect2(287, 238, 88, 25), Color("0e1018"))
	draw_string(font, Vector2(290, 257), str(int(display_speed_mps * 3.6)), HORIZONTAL_ALIGNMENT_RIGHT, 48, 16, C_TEXT)
	draw_string(font, Vector2(342, 257), "km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, PixelSkin.C_DIM)
	var cap := maxf(car.spec.nos_capacity_s, 0.001)
	draw_string(font, Vector2(382, 247), "NOS", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, _nos_color())
	draw_rect(Rect2(402, 239, 62, 9), Color("0c0c14"))  # the bottle, lying down
	draw_rect(Rect2(464, 241, 4, 5), Color("8a8f9e"))
	draw_rect(Rect2(403, 240, 60, 7), Color("141a28"))
	draw_rect(Rect2(403, 240, 60 * car.nos_remaining_s / cap, 7), _nos_color())
	draw_rect(Rect2(403, 241, 60 * car.nos_remaining_s / cap, 1), Color(1, 1, 1, 0.35))
	if run.phase == DragRun.Phase.RUNNING:
		if car.wheelspin:
			draw_string(font, Vector2(382, 262), Lang.t("SPIN"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, C_AMBER)
		if car.twist > 1.04:
			draw_string(font, Vector2(414, 262), Lang.t("BODY TWISTS"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, C_RED)


func _nos_color() -> Color:
	return Color("5ab4ff") if run.car.nos_active else Color("2a6a9a")


func _hint() -> String:
	match run.phase:
		DragRun.Phase.STAGING:
			if run.start_left_s > 0.0:
				return "It won't start: hold THROTTLE (%s) until the engine catches%s" % [KeyBinds.hint("throttle"), "   (%d s left)" % ceili(stage_left_s) if stage_left_s >= 0.0 else ""]
			if not run.pre_stage_lit() and run.car.tyre_state() < 0:
				return "Burnout: THROTTLE (%s) + TRANSBRAKE (%s) until the tyres are in the green" % [KeyBinds.hint("throttle"), KeyBinds.hint("transbrake")]
			if run.car.tyre_state() > 0:
				return "Too hot: the tyres are greasy. Wait until they are back in the green"
			if not run.pre_stage_lit() and run.burnout_s > 0.0 and run.car.wheel_speed_mps > 4.0:
				return "The tyres are right. Let go now"
			var left := "   (%d s left)" % ceili(stage_left_s) if stage_left_s >= 0.0 else ""
			return "Hold THROTTLE (%s) to roll forward until both white lamps are lit%s" % [KeyBinds.hint("throttle"), left]
		DragRun.Phase.STAGED:
			if run.time_s < Trouble.start_waits_s(run.car.spec):
				return "Nobody starts until the track is clear"
			return "Staged! Let go, then hold TRANSBRAKE (%s)" % KeyBinds.hint("transbrake")
		DragRun.Phase.TREE:
			if start_hint != "":
				return start_hint
			if run.tree_type == ChristmasTree.TreeType.FLAG:
				return "Full THROTTLE (%s). Let go of TRANSBRAKE (%s) when the flag drops" % [KeyBinds.hint("throttle"), KeyBinds.hint("transbrake")]
			return "Full THROTTLE (%s). Let go of TRANSBRAKE (%s) on green" % [KeyBinds.hint("throttle"), KeyBinds.hint("transbrake")]
		DragRun.Phase.RUNNING:
			if coach and not from_ai and (run.car.trouble == null or not run.car.trouble.on):
				var car := run.car
				if car.gear < car.spec.gear_ratios.size() and (car.gear <= 2 or car.shift_light_on()):
					return "Shift up (%s) when the red lamp lights" % KeyBinds.hint("shift_up")
				if car.spec.nos_hp > 0.0 and car.nos_remaining_s > 0.0 and not car.nos_active:
					return "Nitrous: hold %s" % KeyBinds.hint("nos")
		DragRun.Phase.FINISHED:
			if run.disqualified_reason != "":
				if lanes.size() > 1:
					return run.disqualified_reason + "  -  waiting for the others"
				return run.disqualified_reason + "  -  %s to restart" % KeyBinds.hint("restart")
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
	return ["PRO", "FULL", "FLAG"][run.tree_type]
