class_name CockpitView
extends Node2D
## The race from the driver's seat (480×270): the venue, the road, the lights, the rivals and the finish in perspective,
## and over them the car's own interior (CockpitData, art/cockpits) with its dials working. Only looks at the race.

const HORIZON := 98.0
const FOCUS := 250.0
const LANE_M := 3.7
const CAR_LENGTH_M := 4.4
const TREE_M := 9.0
## The speedometers' end.
const TOP_MPH := 220.0

var model_id := ""
var livery: Livery = null
var venue_id := ""
var run: DragRun = null
## The others: {"run": DragRun, "front": metres (it keeps rolling after the line), "colour": Color, "side": lanes to the right, "tall": bool}.
var others: Array[Dictionary] = []
## Where your front is, as drawn, and how fast.
var front_m := 0.0
var speed_mps := 0.0
## How the body sits (CarView.pitch), the kick of the moment (0..1) and the lit lamps.
var pitch := 0.0
var trauma := 0.0
var lit: Array[String] = []
## Times _draw ran (tests check drawing works headless).
var draw_count := 0

var _c := {}
var _shell: Texture2D
var _paint: Texture2D
var _loaded := ""
var _t := 0.0
var _rush := 0.0
var _needles := {}
var _dials: Array = []


static func has_art(id: String) -> bool:
	return ResourceLoader.exists("res://art/cockpits/%s/shell.png" % CockpitData.picture_of(id))


func advance(dt: float) -> void:
	_t += dt
	_rush = move_toward(_rush, 1.0 if run != null and run.car.nos_active else 0.0, dt * 3.0)
	if run != null:
		var car := run.car
		_needle("rpm", car.engine_rpm / 9000.0, dt)
		_needle("mph", speed_mps * Timeslip.MPS_TO_MPH / TOP_MPH, dt)
		_needle("boost", clampf(car.spec.boost_at(car.engine_rpm) / 30.0, 0.0, 1.0) if car.spec.boost_psi > 0.0 else 0.0, dt)
		_needle("nos", car.nos_remaining_s / maxf(car.spec.nos_capacity_s, 0.001), dt)
		_needle("plain", 0.45 + sin(_t * 0.7) * 0.02, dt)
	queue_redraw()


func _needle(what: String, to: float, dt: float) -> void:
	_needles[what] = lerpf(float(_needles.get(what, 0.0)), clampf(to, 0.0, 1.0), minf(1.0, dt * 14.0))


func _load() -> void:
	if _loaded == model_id:
		return
	_loaded = model_id
	_c = CockpitData.of(model_id)
	var dir := "res://art/cockpits/%s/" % CockpitData.picture_of(model_id)
	_shell = load(dir + "shell.png") if ResourceLoader.exists(dir + "shell.png") else null
	_paint = load(dir + "paint.png") if ResourceLoader.exists(dir + "paint.png") else null
	_dials = CockpitData.dials(_c)


## A point on the road on screen: `x` metres right of the middle of your lane, `z` metres ahead of your eyes, `up` metres high.
func at(x: float, z: float, up := 0.0) -> Vector2:
	var f := FOCUS * (1.0 - 0.14 * _rush)
	z = maxf(z, 0.4)
	return Vector2(240.0 + (x + (240.0 - float(_c.x)) * 0.0024) * f / z, _hy() + (float(_c.eye) - up) * f / z)


func _hy() -> float:
	return HORIZON + pitch * 190.0


func _draw() -> void:
	draw_count += 1
	if model_id == "":
		return
	_load()
	var kick := Vector2(sin(_t * 91.0), cos(_t * 77.0)) * trauma * trauma * 4.0 if Settings.shake else Vector2.ZERO
	if run != null and Settings.shake and speed_mps < 1.5:
		kick.y += sin(_t * 80.0) * 0.5 * clampf(run.car.engine_rpm / 7000.0, 0.0, 1.0)
	draw_set_transform(kick * 0.4)
	_sky()
	_road()
	_things()
	draw_set_transform(kick)
	_inside()
	draw_set_transform(Vector2.ZERO)
	if _rush > 0.0:
		for i in 4:
			draw_rect(Rect2(0, 0, 480, 270).grow(-i * 5.0), Color(0.35, 0.7, 1.0, 0.07 * _rush), false, 5.0)


# --- outside ---------------------------------------------------------------------------------

func _sky() -> void:
	var tex := ArtLibrary.backdrop(venue_id)
	var hy := _hy()
	draw_rect(Rect2(0, 0, 480, 270), BackdropView.SKY_TOP)
	if tex != null:
		var w := tex.get_width() * 2.0
		var h := tex.get_height() * 2.0
		draw_texture_rect(tex, Rect2(240.0 - w / 2.0, hy - h * BackdropView.GROUND_AT + 3.0, w, h), false)


func _road() -> void:
	var s := Surface.of(venue_id)
	var hy := _hy()
	var verge := Color(s.verge)
	var road := Color(s.road)
	draw_rect(Rect2(0, hy, 480, 270), verge.darkened(0.25))
	# Bands of ground that rush by: near ones wide, far ones thin.
	var left := -LANE_M * 1.7
	var right := LANE_M * 1.7
	var sides := 0.0
	for o in others:
		sides = maxf(sides, absf(float(o.side)))
	left -= LANE_M * maxf(0.0, sides - 1.0)
	right += LANE_M * maxf(0.0, sides - 1.0)
	for k in 26:
		var z0 := 3.0 + pow(k, 1.75)
		var from := snappedf(front_m + z0 - 4.0, 8.0) - front_m
		for j in 2:
			var a := from + j * 8.0
			if k < 25 and (a > 3.0 + pow(k + 1, 1.75) or a + 4.0 < z0):
				continue
			_strip(-40.0, left, a, a + 4.0, verge)
			_strip(right, 40.0, a, a + 4.0, verge)
	_strip(left, right, 0.5, 600.0, road)
	for k in 12:  # joints in the surface
		var z := k * 6.0 - fposmod(front_m, 6.0)
		if z > 1.0:
			_strip(left, right, z, z + 0.12 + z * 0.006, Color(Color(s.seam), 0.8))
	# Rubber from the launches, in every lane, over the first 60 m.
	for lane in _lanes():
		for side in [-0.72, 0.72]:
			var z1 := 70.0 - front_m
			if z1 > 1.0:
				_strip(lane * LANE_M + side - 0.16, lane * LANE_M + side + 0.16, 0.5, z1, Color(0.05, 0.05, 0.07, 0.45))
	var line := Color(s.line)
	for lane in _lanes():
		for edge in [-0.5, 0.5]:
			var x: float = (lane + edge) * LANE_M
			for k in 22:
				var z := k * 7.0 - fposmod(front_m, 7.0)
				if z + 3.0 > 1.0:
					_strip(x - 0.06, x + 0.06, maxf(z, 1.0), z + 3.0, line)
	_strip(left - 0.05, left + 0.12, 1.0, 500.0, line)
	_strip(right - 0.12, right + 0.05, 1.0, 500.0, line)


func _lanes() -> Array:
	var out := [0.0]
	for o in others:
		out.append(float(o.side))
	return out


func _strip(x0: float, x1: float, z0: float, z1: float, col: Color) -> void:
	z0 = maxf(z0, 0.6)
	if z1 <= z0:
		return
	var a := at(x0, z1)
	var b := at(x1, z1)
	var c := at(x1, z0)
	var d := at(x0, z0)
	if d.y - a.y < 0.25 or c.x - d.x < 0.25:
		return  # too far away to be seen
	if b.x - a.x < 0.05:
		b.x = a.x + 0.05
	draw_colored_polygon(PackedVector2Array([a, b, c, d]), col)


## What stands by the road and on it, far things first.
func _things() -> void:
	var list: Array[Dictionary] = []
	for k in 14:  # posts along both sides
		var z := k * 12.0 - fposmod(front_m, 12.0)
		if z > 2.0:
			list.append({"z": z, "what": "post"})
	var finish := (run.finish_m if run != null else Timeslip.QUARTER_M) - front_m
	if finish > 1.5:
		list.append({"z": finish, "what": "finish"})
	for b in TrackView.BOARDS:
		var z: float = b[0] - front_m
		if z > 2.0 and z < 150.0 and b[0] <= (run.finish_m if run != null else 999.0) + 1.0:
			list.append({"z": z, "what": "board", "text": b[1]})
	if TREE_M - front_m > 1.2:
		list.append({"z": TREE_M - front_m, "what": "tree"})
	for o in others:
		# Their tail seen from your seat, which is some way behind your own nose.
		var z := float(o.front) - CAR_LENGTH_M - front_m + 1.9
		if z > 0.8 and z < 220.0:
			list.append({"z": z, "what": "car", "car": o})
	list.sort_custom(func(a, b): return a.z > b.z)
	for t in list:
		match t.what:
			"post":
				_post(t.z)
			"finish":
				_finish(t.z)
			"board":
				_board(t.z, t.text)
			"tree":
				_tree(t.z)
			"car":
				_rival(t.z, t.car)


func _edge_x() -> float:
	var sides := 1.0
	for o in others:
		sides = maxf(sides, absf(float(o.side)))
	return LANE_M * (sides + 0.75)


func _post(z: float) -> void:
	var s := Surface.of(venue_id)
	for side in [-1.0, 1.0]:
		var x: float = side * (_edge_x() + 1.2)
		var foot := at(x, z)
		var top := at(x, z, 0.9)
		var w := maxf(1.0, 24.0 / z)
		draw_rect(Rect2(top.x - w / 2.0, top.y, w, foot.y - top.y), Color(s.post).darkened(0.3))
		draw_rect(Rect2(top.x - w / 2.0, top.y, w, maxf(1.0, w)), Color("ff6a4a") if side < 0.0 else Color("f0f0e0"))


func _board(z: float, text: String) -> void:
	var x := _edge_x() + 2.6
	var foot := at(x, z)
	var top := at(x, z, 3.0)
	var h := (foot.y - top.y) * 0.4
	var w := h * 1.9
	draw_rect(Rect2(foot.x - 1, top.y, maxf(1.0, w * 0.05), foot.y - top.y), Color("2a2c34"))
	draw_rect(Rect2(foot.x - w / 2.0, top.y, w, h), TrackView.C_BOARD)
	var fs := int(h * 0.7)
	if fs >= 5:
		draw_string(PixelSkin.font("strong"), Vector2(foot.x - w / 2.0, top.y + h * 0.76), text, HORIZONTAL_ALIGNMENT_CENTER, w, mini(fs, 60), TrackView.C_BOARD_TEXT)


func _finish(z: float) -> void:
	var x := _edge_x()
	var n := 20
	for i in n:
		for k in 2:
			var a := -x + 2.0 * x * i / n
			_strip(a, a + 2.0 * x / n, z + k * 0.9, z + k * 0.9 + 0.9, Color("e8e8e8") if (i + k) % 2 == 0 else Color("16161c"))
	var l := at(-x - 0.6, z, 5.2)
	var r := at(x + 0.6, z, 5.2)
	var foot := at(-x - 0.6, z)
	var w := maxf(1.0, 60.0 / z)
	draw_rect(Rect2(l.x - w / 2.0, l.y, w, foot.y - l.y), Color("8a8f9e"))
	draw_rect(Rect2(r.x - w / 2.0, r.y, w, foot.y - r.y), Color("8a8f9e"))
	var h := maxf(2.0, (foot.y - l.y) * 0.2)
	for i in 24:
		for k in 2:
			draw_rect(Rect2(l.x + (r.x - l.x) * i / 24.0, l.y + k * h / 2.0, (r.x - l.x) / 24.0 + 0.5, h / 2.0 + 0.5), Color("f0f0f0") if (i + k) % 2 == 0 else Color("16161c"))


## The starting lights between the lanes.
func _tree(z: float) -> void:
	var x := LANE_M * 0.5 * (1.0 if others.is_empty() or float(others[0].side) > 0.0 else -1.0)
	var foot := at(x, z)
	var top := at(x, z, 2.3)
	var u := (foot.y - top.y) / 2.3
	var where := WorldData.venue(venue_id)
	if where != null and where.flag_start:  # somebody with a flag instead
		var tex := People.body("crowd_12")
		if tex != null:
			var size := tex.get_size() * (1.75 * u / tex.get_height())
			draw_texture_rect(tex, Rect2(foot.x - size.x / 2.0, foot.y - size.y, size.x, size.y), false)
		return
	draw_rect(Rect2(foot.x - u * 0.05, top.y, u * 0.1, foot.y - top.y), Color("5a5e6a"))
	draw_rect(Rect2(top.x - u * 0.24, top.y - u * 0.05, u * 0.48, u * 1.65), Color("0c0c12"))
	draw_rect(Rect2(top.x - u * 0.21, top.y - u * 0.02, u * 0.42, u * 1.59), Color("1e202a"))
	var rows := [["stage", Color("fff3c0")], ["amber1", Color("ffb020")], ["amber2", Color("ffb020")], ["amber3", Color("ffb020")], ["green", Color("3cff6a")], ["red", Color("ff3030")]]
	for i in rows.size():
		var on := lit.has(rows[i][0])
		for dx in [-0.1, 0.1]:
			var p := Vector2(top.x + dx * u, top.y + u * (0.12 + i * 0.26))
			if on:
				draw_circle(p, u * 0.17, Color(rows[i][1], 0.25))
			draw_circle(p, u * 0.085, rows[i][1] if on else Color(rows[i][1]).darkened(0.78))


## A rival from behind: their own car in their paint, or a plain one when there is no picture of it.
func _rival(z: float, o: Dictionary) -> void:
	var x: float = float(o.side) * LANE_M
	var foot := at(x, z)
	var u := FOCUS * (1.0 - 0.14 * _rush) / z  # pixels a metre
	var w := 1.9 * u
	var dir := "res://art/rears/%s/" % o.get("model", "")
	if w >= 5.0 and ResourceLoader.exists(dir + "shell.png"):
		var body: Texture2D = load(dir + "paint.png")
		var rest: Texture2D = load(dir + "shell.png")
		var high := w * rest.get_height() / rest.get_width()
		var box := Rect2(foot.x - w / 2.0, foot.y - high, w, high)
		draw_rect(Rect2(box.position.x - w * 0.03, foot.y - u * 0.05, w * 1.06, u * 0.1), Color(0, 0, 0, 0.45))
		draw_texture_rect(body, box, false, o.colour)
		draw_texture_rect(rest, box, false)
		_behind(o.run, foot, w, high, u)
		return
	if w < 5.0:  # two red lights far away
		draw_rect(Rect2(foot.x - w / 2.0, foot.y - w * 0.6, w, w * 0.6), o.colour)
		draw_rect(Rect2(foot.x - w / 2.0, foot.y - w * 0.35, w, 0.6), Color("ff3a2a"))
		return
	var tall: float = 1.75 if o.get("tall", false) else 1.25
	var h := tall * u
	var l := foot.x - w / 2.0
	var col: Color = o.colour
	draw_rect(Rect2(l - w * 0.04, foot.y - u * 0.06, w * 1.08, u * 0.1), Color(0, 0, 0, 0.4))
	for side in [0.0, 1.0]:
		draw_rect(Rect2(l + side * w * 0.8, foot.y - u * 0.62, w * 0.2, u * 0.62), Color("101014"))
	draw_colored_polygon(PackedVector2Array([Vector2(l + w * 0.17, foot.y - h), Vector2(l + w * 0.83, foot.y - h), Vector2(l + w * 0.95, foot.y - h * 0.58), Vector2(l + w * 0.05, foot.y - h * 0.58)]), col.darkened(0.25))
	draw_colored_polygon(PackedVector2Array([Vector2(l + w * 0.22, foot.y - h * 0.95), Vector2(l + w * 0.78, foot.y - h * 0.95), Vector2(l + w * 0.87, foot.y - h * 0.61), Vector2(l + w * 0.13, foot.y - h * 0.61)]), Color("1c2636"))
	draw_rect(Rect2(l, foot.y - h * 0.6, w, h * 0.4), col)
	draw_rect(Rect2(l, foot.y - h * 0.6, w, maxf(1.0, h * 0.05)), col.lightened(0.3))
	draw_rect(Rect2(l + w * 0.04, foot.y - h * 0.24, w * 0.92, h * 0.1), col.darkened(0.5))
	for side in [0.0, 1.0]:
		draw_rect(Rect2(l + w * (0.04 + side * 0.72), foot.y - h * 0.5, w * 0.2, h * 0.12), Color("ff3a2a"))
		if u > 14.0:
			draw_circle(Vector2(l + w * (0.14 + side * 0.72), foot.y - h * 0.44), u * 0.28, Color(1.0, 0.2, 0.1, 0.12))
	draw_rect(Rect2(l + w * 0.38, foot.y - h * 0.42, w * 0.24, h * 0.1), Color("e8e8e0"))
	_behind(o.run, foot, w, h, u)


## Flames and smoke at their back.
func _behind(r: DragRun, foot: Vector2, w: float, h: float, u: float) -> void:
	var l := foot.x - w / 2.0
	if r != null and r.car.nos_active and r.phase == DragRun.Phase.RUNNING:
		draw_circle(Vector2(l + w * 0.3, foot.y - h * 0.16), u * 0.14, Color("8fd4ff"))
	if r != null and r.car.wheelspin and r.phase == DragRun.Phase.RUNNING:
		for k in 5:
			draw_circle(Vector2(l + w * (0.1 + 0.8 * (k % 2)) + sin(_t * 9.0 + k) * u * 0.2, foot.y - u * 0.1 * k), u * (0.16 + k * 0.07), Color(0.85, 0.85, 0.88, 0.24))


# --- inside ------------------------------------------------------------------------------------

func _inside() -> void:
	if _paint != null:
		draw_texture(_paint, Vector2.ZERO, livery.colour("body") if livery != null else Color("c8282d"))
	if _shell != null:
		draw_texture(_shell, Vector2.ZERO)
	for d in _dials:
		match d.face:
			"screen":
				_screen(d)
			"info":
				_info(d)
			"half":
				_half(d)
			_:
				_dial(d)
	if run == null or _dials.is_empty():
		return
	# The shift light stands on the main instrument.
	var main: Dictionary = _dials[0]
	var p: Vector2 = main.at - Vector2(0, (main.h / 2.0 if main.has("h") else main.r) + 5.0)
	if _c["with"].has("leds"):
		var share := run.car.engine_rpm / maxf(run.car.spec.shift_light_rpm, 1.0)
		for k in 9:
			if share > 0.62 + k * 0.042:
				draw_circle(p + Vector2(-24 + k * 6, 0), 2.0, Color("3cff6a") if k < 4 else (Color("ffb020") if k < 7 else Color("ff3030")))
	if run.car.shift_light_on():
		draw_circle(p, 9.0, Color(1.0, 0.2, 0.15, 0.25))
		draw_circle(p, 4.0, Color("ff3030"))


## A dial with a needle on one of the painted interior's empty gauges.
func _dial(d: Dictionary) -> void:
	var p: Vector2 = d.at
	var r: float = d.r
	var ink := Color(_c.ink)
	var face := Color(_c.dial_c)
	if face.get_luminance() > 0.3:  # a light face under a dim lamp
		draw_circle(p, r, face.darkened(0.25))
	else:
		draw_circle(p, r * 0.98, Color(Color(_c.accent), 0.06))
	var steps: int = {"rpm": 9, "mph": 11}.get(d.of, 4)
	var small := r < 12.0
	for i in steps + 1:
		var v := Vector2.from_angle(deg_to_rad(135.0 + 270.0 * i / steps))
		var hot: bool = d.of == "rpm" and i * 1000.0 >= _redline() - 250.0
		draw_line(p + v * r * (0.74 if not small else 0.68), p + v * r * 0.92, Color("ff4434") if hot else Color(ink, 0.9), 0.9)
		if r >= 14.0 and (d.of == "rpm" or i % 2 == 0):
			var at_n := p + v * r * 0.57
			draw_string(PixelSkin.font("strong"), at_n + Vector2(-6, 1.8), str(i if d.of == "rpm" else i * 20), HORIZONTAL_ALIGNMENT_CENTER, 12, 5, Color("ff6a5a") if hot else Color(ink, 0.85))
	if not small:
		for i in steps * 2:
			if i % 2 == 1:
				var v := Vector2.from_angle(deg_to_rad(135.0 + 270.0 * i / (steps * 2)))
				draw_line(p + v * r * 0.84, p + v * r * 0.92, Color(ink, 0.5), 0.6)
	var name: String = {"rpm": "x1000", "mph": "MPH", "boost": "PSI", "nos": "NOS", "plain": ""}[d.of]
	if name != "" and r >= 8.0:
		draw_string(PixelSkin.font("strong"), p + Vector2(-r, r * 0.72), name, HORIZONTAL_ALIGNMENT_CENTER, r * 2, 5 if not small else 4, Color(ink, 0.6))
	var needle := Color(_c.needle)
	_hand(p, deg_to_rad(135.0 + 270.0 * float(_needles.get(d.of, 0.0))), r * 0.82, r * 0.2, needle)
	draw_circle(p, maxf(1.1, r * 0.11), Color("1a1a20"))
	draw_circle(p, maxf(0.7, r * 0.06), needle)


## The half-round speedometer of the fifties: a fan of numbers, the needle swinging from its foot.
func _half(d: Dictionary) -> void:
	var foot: Vector2 = d.at - Vector2(0, 4)
	var wide: float = d.w / 2.0 - 4.0
	var high: float = d.h - 8.0
	var ink := Color(_c.ink) if Color(_c.ink).get_luminance() > 0.4 else Color("e8e0c8")
	for i in 12:
		var a := PI + PI * (0.06 + 0.88 * i / 11.0)
		var v := Vector2(cos(a) * wide, sin(a) * high)
		draw_line(foot + v * 0.86, foot + v * 0.99, ink, 0.9)
		if i % 2 == 0:
			draw_string(PixelSkin.font("strong"), foot + v * 0.7 + Vector2(-8, 2), str(i * 20), HORIZONTAL_ALIGNMENT_CENTER, 16, 5, Color(ink, 0.9))
	var b := PI + PI * (0.06 + 0.88 * float(_needles.get("mph", 0.0)))
	draw_line(foot, foot + Vector2(cos(b) * wide, sin(b) * high) * 0.84, Color(_c.needle), 1.3)
	draw_circle(foot, 2.2, Color("2a2a30"))


## A modern car's display: the revs across the top, the speed large, gear, boost and nitrous below.
func _screen(d: Dictionary) -> void:
	var box := Rect2(d.at - Vector2(d.w, d.h) / 2.0, Vector2(d.w, d.h)).grow(-2.5)
	var accent := Color(_c.accent)
	var ink := Color(_c.ink)
	var revs := float(_needles.get("rpm", 0.0)) * 9000.0 / _redline()
	draw_rect(box, Color(accent, 0.05))
	var n := 28
	for i in n:
		var k := i / float(n - 1)
		var tall := box.size.y * (0.14 + 0.12 * k)
		var on := k <= revs
		var col := Color("ff4434") if k > 0.88 else (Color("ffc23a") if k > 0.74 else accent)
		draw_rect(Rect2(box.position.x + i * box.size.x / n, box.position.y + box.size.y * 0.27 - tall, box.size.x / n - 0.7, tall), col if on else Color(1, 1, 1, 0.08))
	var fs := clampi(roundi(box.size.y * 0.5), 9, 22)
	var y := box.position.y + box.size.y * 0.3 + fs * 0.86
	draw_string(PixelSkin.font("head"), Vector2(box.position.x, y), "%d" % roundi(float(_needles.get("mph", 0.0)) * TOP_MPH), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, fs, ink)
	var strong := PixelSkin.font("strong")
	draw_string(strong, Vector2(box.position.x, y), "MPH", HORIZONTAL_ALIGNMENT_LEFT, box.size.x * 0.3, 5, Color(ink, 0.6))
	if run != null:
		draw_string(strong, Vector2(box.end.x - box.size.x * 0.3, y), "-" if run.car.is_shifting else "gear %d" % run.car.gear, HORIZONTAL_ALIGNMENT_RIGHT, box.size.x * 0.3, 7, accent)
	var low := box.end.y - 2.5
	var half := box.size.x / 2.0 - 3.0
	for side in [["nos", box.position.x, Color("5ab4ff")], ["boost", box.position.x + half + 6.0, accent]]:
		draw_rect(Rect2(side[1], low, half, 2.0), Color(1, 1, 1, 0.1))
		draw_rect(Rect2(side[1], low, half * float(_needles.get(side[0], 0.0)), 2.0), side[2])


## A small display between two dials: the gear.
func _info(d: Dictionary) -> void:
	var fs := clampi(roundi(minf(d.h * 0.62, d.w * 0.8)), 6, 16)
	draw_string(PixelSkin.font("head"), d.at + Vector2(-d.w / 2.0, fs * 0.36), "-" if run == null or run.car.is_shifting else str(run.car.gear), HORIZONTAL_ALIGNMENT_CENTER, d.w, fs, Color(_c.accent))


func _redline() -> float:
	return maxf(run.car.spec.rev_limiter_rpm, 1.0) if run != null else 7000.0


func _hand(p: Vector2, a: float, out: float, back: float, col: Color) -> void:
	var v := Vector2.from_angle(a)
	draw_line(p - v * back, p + v * out, Color(0, 0, 0, 0.5), 2.0)
	draw_line(p - v * back, p + v * out, col, 1.1)
