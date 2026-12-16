class_name GraphView
extends Control
## Minimal line graph. Each series is scaled to its own max so different units share one box.
## series: {"x": PackedFloat32Array, "y": PackedFloat32Array, "color": Color, "label": String}
## markers: x positions drawn as vertical ticks (e.g. shift points).

const C_BG := Color("101018")
const C_AXIS := Color("5a5a6a")
const C_TEXT := Color("d0d0d8")

var _series: Array[Dictionary] = []
var _markers := PackedFloat32Array()
var _bands: Array[Dictionary] = []  ## {"x0", "x1", "color"}


## How much of the curves is drawn, left to right (0..1).
var reveal := 1.0:
	set(v):
		reveal = v
		queue_redraw()


## Draws the curves from left to right, as the rollers speed up.
func sweep(seconds := 0.7) -> void:
	reveal = 0.0
	create_tween().tween_property(self, "reveal", 1.0, seconds)


func set_series(series: Array[Dictionary], markers := PackedFloat32Array(), bands: Array[Dictionary] = []) -> void:
	_series = series
	_markers = markers
	_bands = bands
	queue_redraw()


func series_count() -> int:
	return _series.size()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, C_BG)
	if _series.is_empty():
		return
	var plot := Rect2(4, 12, size.x - 8, size.y - 18)
	var x_min := INF
	var x_max := -INF
	for s in _series:
		for x in s.x:
			x_min = minf(x_min, x)
			x_max = maxf(x_max, x)
	if x_max <= x_min:
		return
	var to_x := func(x: float) -> float: return plot.position.x + (x - x_min) / (x_max - x_min) * plot.size.x
	for b in _bands:
		draw_rect(Rect2(to_x.call(b.x0), plot.position.y, maxf(1.0, to_x.call(b.x1) - to_x.call(b.x0)), plot.size.y), b.color)
	draw_rect(plot, C_AXIS, false)
	for m in _markers:
		draw_line(Vector2(to_x.call(m), plot.end.y), Vector2(to_x.call(m), plot.end.y - 6), C_TEXT)
	var font := ThemeDB.fallback_font
	var label_x := 6.0
	for s in _series:
		var y_max := 0.0
		for y in s.y:
			y_max = maxf(y_max, y)
		if y_max <= 0.0:
			y_max = 1.0
		var pts := PackedVector2Array()
		for i in int(ceilf(s.x.size() * reveal)):
			pts.append(Vector2(to_x.call(s.x[i]), plot.end.y - s.y[i] / y_max * plot.size.y))
		if pts.size() >= 2:
			draw_polyline(pts, s.color, 1.0)
		var text := "%s %.0f" % [s.label, y_max]
		draw_string(font, Vector2(label_x, 9), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, s.color)
		label_x += font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 10
