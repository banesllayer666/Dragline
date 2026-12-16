class_name MeetGround
extends Node2D
## The ground cars stand on: their shadows everywhere, and at a meet (`venue_id`) the venue's own tarmac with a parking
## bay under every car and the light of the lamps on it.

var venue_id := ""
var top := 128.0
## Where every car stands: {"x": its middle, "y": its wheels, "w": its length on screen}, and the bays painted for them.
var shadows: Array[Dictionary] = []
var bays: Array[Dictionary] = []


func _draw() -> void:
	if venue_id != "":
		_tarmac()
		for b in bays:
			_bay(b)
	for s in shadows:
		for k in 3:
			_ellipse(Vector2(s.x, s.y - 0.5), s.w * (0.53 - k * 0.04), s.w * (0.05 - k * 0.012), Color(0, 0, 0, 0.24))


func _tarmac() -> void:
	var s := Surface.of(venue_id)
	var road := Color(s.road)
	var h := 270.0 - top
	for i in 12:  # lighter towards you
		draw_rect(Rect2(0, top + i * h / 12.0, 480, h / 12.0 + 0.5), road.darkened(0.42 - 0.032 * i))
	draw_rect(Rect2(0, top, 480, 1.5), Color(s.seam).darkened(0.3))
	var dice := RandomNumberGenerator.new()
	dice.seed = venue_id.hash()
	for i in 240:  # stones and stains, finer far away
		var far := dice.randf()
		var y := top + 3.0 + far * far * (h - 4.0)
		var w := 1.0 + floorf(far * 2.5)
		draw_rect(Rect2(floorf(dice.randf() * 480.0), floorf(y), w, 1.0), Color(1, 1, 1, 0.035) if i % 2 else Color(0, 0, 0, 0.13))
	for i in 5:  # where lamps shine
		_ellipse(Vector2(240, 205), 250.0 - i * 42.0, 60.0 - i * 10.0, Color(1.0, 0.85, 0.6, 0.022))


## The lines round a parked car, narrower at the back.
func _bay(b: Dictionary) -> void:
	var line := Color(Color(Surface.of(venue_id).line), 0.3)
	var half: float = b.w / 2.0 + 4.0
	var deep: float = b.w * 0.17
	var slant := (float(b.x) - 240.0) * -0.07
	var front: float = b.y + 2.5
	var back := front - deep
	for side in [-1.0, 1.0]:
		var near := Vector2(b.x + side * half, front)
		var far := Vector2(b.x + side * half * 0.94 + slant, back)
		draw_colored_polygon(PackedVector2Array([near, near + Vector2(-side * 1.6, 0), far + Vector2(-side, 0), far]), line)
	draw_rect(Rect2(b.x - half, front, half * 2.0, 1.2), line)


func _ellipse(at: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		pts.append(at + Vector2(cos(i * TAU / 24.0) * rx, sin(i * TAU / 24.0) * ry))
	draw_colored_polygon(pts, col)
