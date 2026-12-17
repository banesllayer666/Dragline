class_name MeetGround
extends Node2D
## The ground cars stand on: their shadows everywhere, and at a meet ("venue_id") a parking lot on the venue's own tarmac,
## seen down the lane in the middle: five rows of bays on each side, everyone with the nose to the lane.

const ROWS: PackedFloat32Array = [258.0, 219.0, 190.0, 166.0, 146.0]
## Where everything far away comes together.
const HORIZON := 68.0
const FRONT := 258.0
const FRONT_SCALE := 1.22
const LANE := 60.0

var venue_id := ""
var top := 128.0
## Where every car stands: {"x": its middle, "y": its wheels, "w": its length on screen}.
var shadows: Array[Dictionary] = []


## How big things are at a row, against scale 1 (CarSize).
static func scale_at(y: float) -> float:
	return FRONT_SCALE * (y - HORIZON) / (FRONT - HORIZON)


## Half the lane's width there.
static func lane_at(y: float) -> float:
	return LANE * (y - HORIZON) / (FRONT - HORIZON)


## Bay "i", nearest first: left, right, left, ... {"nose": Vector2, "side": -1 left / 1 right, "scale"}.
static func bay(i: int) -> Dictionary:
	var y := ROWS[clampi(i / 2, 0, ROWS.size() - 1)]
	var side := -1.0 if i % 2 == 0 else 1.0
	return {"nose": Vector2(240.0 + side * (lane_at(y) + 4.0 * scale_at(y)), y), "side": side, "scale": scale_at(y)}


func _draw() -> void:
	if venue_id != "":
		_tarmac()
	for s in shadows:
		for k in 3:
			_ellipse(Vector2(s.x, s.y - 0.5), s.w * (0.53 - k * 0.04), s.w * (0.05 - k * 0.012), Color(0, 0, 0, 0.24))


func _tarmac() -> void:
	var s := Surface.of(venue_id)
	var road := Color(s.road)
	var h := 270.0 - top
	for i in 14:  # lighter towards you
		draw_rect(Rect2(0, top + i * h / 14.0, 480, h / 14.0 + 0.5), road.darkened(0.4 - 0.026 * i))
	draw_rect(Rect2(0, top, 480, 1.5), Color(s.seam).darkened(0.3))
	var dice := RandomNumberGenerator.new()
	dice.seed = venue_id.hash()
	for i in 280:  # stones and stains, finer far away
		var far := dice.randf()
		var y := top + 3.0 + far * far * (h - 4.0)
		var w := 1.0 + floorf(far * 2.5)
		draw_rect(Rect2(floorf(dice.randf() * 480.0), floorf(y), w, 1.0), Color(1, 1, 1, 0.035) if i % 2 else Color(0, 0, 0, 0.13))
	for i in 7:  # oil in the bays
		var b := bay(dice.randi_range(0, 9))
		_ellipse(b.nose + Vector2(b.side * dice.randf_range(20, 60) * b.scale, 2), 9.0 * b.scale, 2.2 * b.scale, Color(0, 0, 0, 0.16))
	for i in 5:  # where the lamps shine
		_ellipse(Vector2(240, 212), 260.0 - i * 44.0, 62.0 - i * 10.5, Color(1.0, 0.85, 0.6, 0.026))
	_lines(Color(Color(s.line), 0.55))


## Painted lines: one between every two bays, and an arrow or two down the lane.
func _lines(line: Color) -> void:
	for y in ROWS:
		_bay_line(y + 3.0 * scale_at(y), line)
	_bay_line(ROWS[-1] - 15.0, line)
	for y in [204.0, 158.0]:
		var k := scale_at(y)
		var pts := PackedVector2Array([Vector2(240 - 2 * k, y + 12 * k), Vector2(240 + 2 * k, y + 12 * k), Vector2(240 + 1.6 * k, y), Vector2(240 + 6 * k, y), Vector2(240, y - 7 * k), Vector2(240 - 6 * k, y), Vector2(240 - 1.6 * k, y)])
		draw_colored_polygon(pts, Color(line, line.a * 0.45))


func _bay_line(y: float, line: Color) -> void:
	var thick := maxf(0.8, 1.5 * scale_at(y))
	var edge := lane_at(y)
	draw_rect(Rect2(0, y, 240.0 - edge, thick), line)
	draw_rect(Rect2(240.0 + edge, y, 240.0 - edge, thick), line)


func _ellipse(at: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		pts.append(at + Vector2(cos(i * TAU / 24.0) * rx, sin(i * TAU / 24.0) * ry))
	draw_colored_polygon(pts, col)
