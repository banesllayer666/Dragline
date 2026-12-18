class_name TimeslipPanel
extends Node2D
## End-of-run timeslip, printed like a paper slip.

const C_PAPER := Color("f4efe1")
const C_INK := Color("1c1c24")
const C_RED := Color("c0392b")
const ORIGIN := Vector2(300, 18)
const SIZE := Vector2(168, 212)
const TOP_PAD := 12.0
const LINE_H := 10.0
const DESCENT := 3.0
const FOOTER_LINES := 2

var _lines: Array[String] = []
var _red := false
var _portrait: DriverView = null
const PRINT_STEPS := 8
var _printing: Tween = null


## `footer`: the last line, "" = the keys of a run alone.
func show_slip(run: DragRun, footer := "") -> void:
	_show_portrait()
	var s := run.timeslip
	_lines.clear()
	_red = false
	if run.disqualified_reason != "":
		_lines.append("DISQUALIFIED")
		_lines.append(run.disqualified_reason)
	elif s != null:
		_red = s.red_light()
		_lines.append("REDLINE RACEWAY")
		_lines.append(run.car.spec.display_name)
		_lines.append("")
		_lines.append("R/T      %s" % rt_text(s))
		_lines.append("18 m     %s" % _fmt(s.sixty_ft_s()))
		_lines.append("100 m    %s" % _fmt(s.three_thirty_ft_s()))
		_lines.append("201 m    %s" % _fmt(s.eighth_et_s()))
		_lines.append("   km/h  %s" % _fmt_mph(s.eighth_mph()))
		if s.finish_m > Timeslip.EIGHTH_M:
			_lines.append("305 m    %s" % _fmt(s.thousand_ft_s()))
			_lines.append("402 m    %s" % _fmt(s.quarter_et_s()))
			_lines.append("   km/h  %s" % _fmt_mph(s.quarter_mph()))
		if s.finish_m > Timeslip.QUARTER_M:
			_lines.append("805 m    %s" % _fmt(s.half_et_s()))
			_lines.append("   km/h  %s" % _fmt_mph(s.half_mph()))
		if s.finish_m > Timeslip.HALF_M:
			_lines.append("1609 m   %s" % _fmt(s.et_s()))
			_lines.append("   km/h  %s" % _fmt_mph(s.mph()))
		_lines.append("")
		var notes := run.data_log.events.size()
		_append_shifts(run.car.shift_log, notes + 1 if notes > 0 else 0)
	_append_notes(run.data_log.events)
	_lines.append("")
	_lines.append("%s - again  %s - tree  %s - garage" % [KeyBinds.hint("restart"), KeyBinds.hint("toggle_tree"), KeyBinds.hint("garage")] if footer == "" else footer)
	visible = true
	_print()
	queue_redraw()


## The slip comes down in jerks, as from a printer.
func _print() -> void:
	if not is_inside_tree():
		return
	if _printing != null:
		_printing.kill()
	position.y = -SIZE.y - ORIGIN.y
	_printing = create_tween()
	for i in PRINT_STEPS:
		_printing.tween_property(self, "position:y", position.y * (1.0 - float(i + 1) / PRINT_STEPS), 0.045)
		_printing.tween_interval(0.018)


func _draw() -> void:
	var paper := Rect2(ORIGIN, Vector2(SIZE.x, clampf(text_bottom_y() - ORIGIN.y + 7.0, 60.0, SIZE.y)))
	draw_rect(Rect2(paper.position + Vector2(1.5, 1.5), paper.size), Color(0, 0, 0, 0.45))
	draw_rect(paper, C_PAPER)
	var text := PixelSkin.font()
	var strong := PixelSkin.font("strong")
	var y := ORIGIN.y + TOP_PAD
	for i in _lines.size():
		var line := _lines[i]
		var color := C_RED if (line.ends_with("RED") or line == "DISQUALIFIED") else C_INK
		var gap := line.find("  ")
		if i == 0:
			draw_string(PixelSkin.font("head"), Vector2(ORIGIN.x + 8, y + 1), line, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 40, 12, color)
		elif gap > 0 and line.substr(gap).strip_edges() != "" and not line.contains(" - "):
			var value := Lang.t(line.substr(gap).strip_edges())
			var w := strong.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			draw_string(strong, Vector2(paper.end.x - 8 - w, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, color)
			draw_string(text, Vector2(ORIGIN.x + 8, y), Lang.t(line.left(gap)), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 20 - w, 9, color.lightened(0.15))
		else:
			draw_string(strong if i == _lines.size() - 1 else text, Vector2(ORIGIN.x + 8, y), Lang.t(line), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 12, 9, color)
		y += LINE_H


static func _fmt(v: float) -> String:
	return "-" if v < 0.0 else "%.3f" % v


static func _fmt_mph(v: float) -> String:
	return "-" if v < 0.0 else "%.1f" % Units.kmh(v)


## Reaction time for the slip; negative (jump start) values are shown, "-" only before leaving.
static func rt_text(s: Timeslip) -> String:
	if not s.has_left():
		return "-"
	return "%.3f%s" % [s.reaction_time_s(), "  RED" if s.red_light() else ""]


func lines() -> Array[String]:
	return _lines


## Baseline of the last line plus descent, in screen pixels.
func text_bottom_y() -> float:
	return ORIGIN.y + TOP_PAD + (_lines.size() - 1) * LINE_H + DESCENT


static func max_lines() -> int:
	return int((SIZE.y - TOP_PAD - DESCENT) / LINE_H) + 1


## Lists the shifts, keeping the last ones and summarising the rest so the slip never overflows.
## `reserved`: lines needed after the shifts (fault notes).
func _append_shifts(log: Array[Dictionary], reserved := 0) -> void:
	var room := max_lines() - _lines.size() - FOOTER_LINES - reserved
	var shown := log
	var hidden := 0
	if log.size() > room:
		hidden = log.size() - (room - 1)
		shown = log.slice(hidden)
		_lines.append("+%d more shifts" % hidden)
	for entry in shown:
		_lines.append("%d>%d @%5d %s" % [entry.from_gear, entry.to_gear, int(entry.rpm), entry.quality])


## Results of a multi-car race (or final standings): title, finishing order, the human's slip, footer.
func show_results(title: String, order_lines: Array[String], slip: Timeslip, footer: String,
		notes: Array[Dictionary] = []) -> void:
	_show_portrait()
	_lines.clear()
	_red = false
	_lines.append(Lang.t(title).to_upper())  # translated first: the capitals are no line of the language file
	_lines.append("")
	_lines.append_array(order_lines)
	if slip != null and slip.is_complete():
		_lines.append("")
		_lines.append("You, reaction %s  %s at %s km/h" % [rt_text(slip), _fmt(slip.et_s()), _fmt_mph(slip.mph())] if not slip.red_light() \
			else "You: %s  %s at %s km/h" % [rt_text(slip), _fmt(slip.et_s()), _fmt_mph(slip.mph())])
	_append_notes(notes)
	_lines.append("")
	_lines.append(footer)
	visible = true
	_print()
	queue_redraw()


## Fault clues from the run ("Misfire above 5,200 rpm", ...).
func _append_notes(events: Array[Dictionary]) -> void:
	if events.is_empty():
		return
	_lines.append("Notes:")
	for e in events:
		_lines.append(" " + str(e.text))


## The driver's portrait in the slip's top-right corner.
func _show_portrait() -> void:
	if _portrait == null:
		_portrait = DriverView.new()
		_portrait.position = ORIGIN + Vector2(SIZE.x - 34, 4)
		_portrait.scale = Vector2.ONE * 0.52
		add_child(_portrait)
	_portrait.look = Session.driver_look
	_portrait.queue_redraw()
