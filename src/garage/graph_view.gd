class_name GraphView
extends Control
## Minimal line graph. Each series is scaled to its own max so different units share one box.
## series: {"x": PackedFloat32Array, "y": PackedFloat32Array, "color": Color, "label": String}
## markers: x positions drawn as vertical ticks (e.g. shift points).

const C_BG := Color("0e1016")
const C_AXIS := Color("2c3240")
const C_TEXT := Color("a9b0bf")

## What the bottom axis counts ("rpm", "s").
var x_unit := ""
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
	var plot := Rect2(6, 16, size.x - 12, size.y - 29)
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
	_draw_grid(plot, x_min, x_max, to_x)
	for m in _markers:
		draw_line(Vector2(to_x.call(m), plot.end.y), Vector2(to_x.call(m), plot.end.y - 6), C_TEXT)
	var font := PixelSkin.font("strong")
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
			draw_polyline(pts, s.color, 1.0, true)
		var text := "%s: %.0f at most" % [Lang.t(s.label), y_max]
		text = Lang.t(text)
		draw_string(font, Vector2(label_x, 11), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, s.color)
		label_x += font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 14


## Four to eight round steps along the bottom, each with its figure.
func _draw_grid(plot: Rect2, x_min: float, x_max: float, to_x: Callable) -> void:
	var step := 1.0
	for s in [0.5, 1.0, 2.0, 5.0, 10.0, 20.0, 50.0, 100.0, 500.0, 1000.0, 2000.0]:
		step = s
		if (x_max - x_min) / s <= 9.0:
			break
	var font := PixelSkin.font()
	for k in 5:
		var y := plot.position.y + plot.size.y * k / 4.0
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), C_AXIS, 0.5)
	var x := ceilf(x_min / step) * step
	while x <= x_max:
		var at: float = to_x.call(x)
		draw_line(Vector2(at, plot.position.y), Vector2(at, plot.end.y), C_AXIS, 0.5)
		var text := ("%.1f" % x if step < 1.0 else "%d" % int(x)) + (" " + x_unit if x + step > x_max else "")
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
		draw_string(font, Vector2(clampf(at - w / 2.0, 2.0, size.x - w - 2.0), plot.end.y + 9), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, C_TEXT)
		x += step
