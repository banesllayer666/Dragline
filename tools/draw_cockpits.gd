extends SceneTree
## Draws every car's interior from CockpitData into art/cockpits/<model>/: shell.png (what doesn't move; the windows are
## clear), paint.png (the parts in the car's own colour, in grey) and wheel.png (the steering wheel, 200×200).
##   godot --headless --path . -s tools/draw_cockpits.gd [-- <model> ...]
## A painted picture may replace any of them: keep the size, and the dials where CockpitData puts them.

const W := 480
const H := 270
const BAYER := [0.0, 0.5, 0.125, 0.625, 0.75, 0.25, 0.875, 0.375, 0.1875, 0.6875, 0.0625, 0.5625, 0.9375, 0.4375, 0.8125, 0.3125]
const INK := Color("0c0c12")

var img: Image
var paint: Image
var c: Dictionary
var x0 := 0.0
var away := 1.0


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	var n := 0
	for id in CockpitData.CARS:
		if not only.is_empty() and not only.has(id):
			continue
		_car(id)
		n += 1
	print("draw_cockpits: %d interiors" % n)
	quit()


func _car(id: String) -> void:
	c = CockpitData.of(id)
	x0 = c.x
	away = 1.0 if x0 <= 240.0 else -1.0
	img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	paint = Image.create(W, H, false, Image.FORMAT_RGBA8)
	_hood()
	_screen_frame()
	_dash()
	_middle()
	_doors()
	for d in CockpitData.dials(c):
		_dial(d)
	_extras()
	var dir := "res://art/cockpits/" + id
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir + "/shell.png")
	paint.save_png(dir + "/paint.png")
	_wheel().save_png(dir + "/wheel.png")


# --- pixels ------------------------------------------------------------------------------

func has(what: String) -> bool:
	return c["with"].has(what)


func _put(x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, col)
		if img.get_width() == W:
			paint.set_pixel(x, y, Color(0, 0, 0, 0))


## A dot of the car's own paint: grey, for the game to colour.
func _put_paint(x: int, y: int, v: float) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		paint.set_pixel(x, y, Color(v, v, v, 1.0))
		img.set_pixel(x, y, Color(0, 0, 0, 0))


## Five tones of a colour, the steps between them dithered.
func _tone(col: Color, light: float, x: int, y: int) -> Color:
	var v := clampf(light, 0.0, 1.0) * 4.0
	var step := floorf(v) + (1.0 if v - floorf(v) > BAYER[(y % 4) * 4 + x % 4] else 0.0)
	var k := step / 4.0
	return (col.darkened(0.62 * (1.0 - k * 2.0)) if k < 0.5 else col.lightened(0.34 * (k * 2.0 - 1.0)))


func _noise(x: int, y: int, s := 0) -> float:
	return float(absi(hash(Vector3i(x, y, s))) % 1000) / 1000.0


## What a surface is made of, at a point; `light` 0 dark .. 1 lit.
func _mat(what: String, col: Color, light: float, x: int, y: int) -> Color:
	match what:
		"wood":
			var grain := sin(y * 1.7 + sin(x * 0.045) * 3.0 + _noise(x / 9, y) * 1.6)
			return _tone(col, light + grain * 0.13, x, y)
		"brushed":
			return _tone(col, light + (_noise(0, y) - 0.5) * 0.28 + (0.14 if (x + y * 2) % 97 < 12 else 0.0), x, y)
		"carbon":
			var weave := ((x / 2 + y / 2) % 2 == 0)
			return _tone(col, light * 0.7 + (0.22 if weave else 0.0), x, y)
		"leather":
			return _tone(col, light + (_noise(x / 2, y / 2) - 0.5) * 0.07, x, y)
		"crackle":
			return _tone(col, light + (_noise(x, y) - 0.5) * 0.5, x, y)
		"turned":  # engine-turned metal: overlapping polished circles
			var gx := fposmod(x + (y / 7 % 2) * 4.0, 8.0) - 4.0
			var gy := fposmod(y, 7.0) - 3.5
			return _tone(col, light + sin(atan2(gy, gx) * 2.0) * 0.3, x, y)
	return _tone(col, light + (_noise(x, y) - 0.5) * 0.05, x, y)


## Fills a shape with a material, lit from `top` light to `low` light.
func _fill(pts: PackedVector2Array, what: String, col: Color, top := 0.7, low := 0.25) -> void:
	var y_min := INF
	var y_max := -INF
	for p in pts:
		y_min = minf(y_min, p.y)
		y_max = maxf(y_max, p.y)
	for y in range(maxi(0, floori(y_min)), mini(H, ceili(y_max))):
		var xs: Array[float] = []
		var yy := y + 0.5
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			if (a.y <= yy) != (b.y <= yy):
				xs.append(a.x + (yy - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		var light := lerpf(top, low, (y - y_min) / maxf(1.0, y_max - y_min))
		for k in range(0, xs.size() - 1, 2):
			for x in range(maxi(0, roundi(xs[k])), mini(W, roundi(xs[k + 1]))):
				if what == "paint":
					_put_paint(x, y, clampf(0.3 + light * 0.7 + (BAYER[(y % 4) * 4 + x % 4] - 0.5) * 0.06, 0.1, 1.0))
				else:
					_put(x, y, _mat(what, col, light, x, y))


func _line(a: Vector2, b: Vector2, col: Color, w := 1.0) -> void:
	var n := maxi(1, int(a.distance_to(b) * 1.5))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		for dy in range(ceili(w)):
			for dx in range(ceili(w)):
				_put(roundi(p.x - w / 2.0) + dx, roundi(p.y - w / 2.0) + dy, col)


func _path(pts: PackedVector2Array, col: Color, w := 1.0) -> void:
	for i in pts.size() - 1:
		_line(pts[i], pts[i + 1], col, w)


func _disc(at: Vector2, r: float, what: String, col: Color, top := 0.6, low := 0.35) -> void:
	for y in range(floori(at.y - r), ceili(at.y + r) + 1):
		for x in range(floori(at.x - r), ceili(at.x + r) + 1):
			if Vector2(x + 0.5, y + 0.5).distance_to(at) <= r:
				_put(x, y, _mat(what, col, lerpf(top, low, (y - at.y + r) / (2.0 * r)), x, y))


func _ring(at: Vector2, r: float, w: float, col: Color, shine := true) -> void:
	for y in range(floori(at.y - r), ceili(at.y + r) + 1):
		for x in range(floori(at.x - r), ceili(at.x + r) + 1):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(at)
			if d <= r and d > r - w:
				var a := (Vector2(x + 0.5, y + 0.5) - at).angle()
				_put(x, y, _tone(col, 0.55 + (sin(a * 2.0 - 0.8) * 0.4 if shine else 0.0), x, y))


func _box(r: Rect2, what: String, col: Color, top := 0.6, low := 0.35, edge := true) -> void:
	_fill(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), what, col, top, low)
	if edge:
		_path(PackedVector2Array([r.position, Vector2(r.end.x - 1, r.position.y), r.end - Vector2.ONE, Vector2(r.position.x, r.end.y - 1), r.position]), INK)


# --- outside: the bonnet --------------------------------------------------------------------

## The bonnet through the screen, in the car's own paint. Everything leans to the car's middle, as you sit off it.
func _hood() -> void:
	var mid := 240.0 + (x0 - 240.0) * 0.22
	var y := 150.0
	var shapes := {"round": [26.0, 128.0], "long": [30.0, 124.0], "long_bulge": [30.0, 124.0], "bulge": [26.0, 127.0], "flat": [20.0, 133.0], "short": [13.0, 139.0],
		"short_round": [16.0, 136.0], "square": [24.0, 130.0], "smooth": [14.0, 138.0], "ornament": [34.0, 121.0], "scoop": [24.0, 128.0], "scoop_small": [18.0, 135.0],
		"twin_scoop": [24.0, 129.0], "vents": [19.0, 134.0], "shaker": [26.0, 127.0], "peaks": [28.0, 127.0], "spears": [30.0, 125.0], "nose": [30.0, 122.0],
		"narrow": [26.0, 124.0], "engine": [20.0, 130.0], "soft_peaks": [15.0, 138.0], "fenders": [12.0, 142.0], "louvres": [16.0, 137.0], "low_vents": [8.0, 146.0],
		"arches": [10.0, 145.0], "blower": [24.0, 128.0]}
	if not shapes.has(c.hood):
		return
	var rise: float = shapes[c.hood][0]
	var far: float = y - rise
	var wide := 205.0
	var tip := 118.0
	match c.hood:
		"narrow", "engine":
			wide = 96.0
			tip = 46.0
		"nose":
			wide = 150.0
			tip = 74.0
		"short_round":
			wide = 150.0
			tip = 66.0
		"square":
			tip = 160.0
	var body := PackedVector2Array([Vector2(mid - wide, y + 12)])
	for i in 13:
		var t := i / 12.0 * 2.0 - 1.0
		var sag := t * t * (10.0 if c.hood in ["round", "short_round", "nose", "narrow", "engine", "ornament"] else (2.0 if c.hood == "square" else 5.0))
		body.append(Vector2(mid + t * tip, far + sag))
	body.append(Vector2(mid + wide, y + 12))
	_fill(body, "paint", Color.WHITE, 0.95, 0.42)
	var ridge := body.slice(1, 14)
	_path(ridge, INK)
	match c.hood:
		"long_bulge", "bulge", "shaker", "twin_scoop", "scoop", "blower", "scoop_small", "vents":
			for s in [-1.0, 1.0]:  # creases running to the nose
				_line(Vector2(mid + s * 52, y + 6), Vector2(mid + s * 30, far + 3), Color(0.05, 0.05, 0.08, 0.8))
	match c.hood:
		"long_bulge", "bulge":
			_fill(PackedVector2Array([Vector2(mid - 36, y + 8), Vector2(mid - 20, far + 1), Vector2(mid + 20, far + 1), Vector2(mid + 36, y + 8)]), "paint", Color.WHITE, 1.0, 0.7)
		"shaker":
			_lump(mid, y - 6, 34, 15, Color("1a1a1e"))
		"scoop":
			_lump(mid, y - 4, 40, 26, Color("1c1c20"))
		"scoop_small":
			_lump(mid, y - 5, 30, 8, Color("18181c"))
		"twin_scoop":
			_lump(mid - 40, y - 4, 20, 8, Color("18181c"))
			_lump(mid + 40, y - 4, 20, 8, Color("18181c"))
		"blower":
			_lump(mid, y - 2, 58, 40, Color("8a8c94"))
			for k in 3:
				_box(Rect2(mid - 24 + k * 17, y - 50, 14, 10), "plastic", Color("101014"))
		"vents", "low_vents", "louvres":
			for s in ([-1.0, 1.0] if c.hood != "louvres" else [0.0]):
				for k in (6 if c.hood == "louvres" else 3):
					_line(Vector2(mid + s * 44 - 11, y - 3 - k * 3), Vector2(mid + s * 44 + 11, y - 3 - k * 3), INK)
		"peaks", "soft_peaks", "fenders", "arches":
			var up := {"peaks": 12.0, "soft_peaks": 7.0, "fenders": 15.0, "arches": 24.0}
			for s in [-1.0, 1.0]:
				var p := PackedVector2Array()
				for i in 11:
					var t := i / 10.0
					p.append(Vector2(mid + s * (wide - 14.0 - t * (wide - tip + 4.0)), y + 4 - sin(t * PI) * up[c.hood] - t * rise))
				p.append(Vector2(mid + s * (tip - 22.0), y + 6))
				_fill(p, "paint", Color.WHITE, 1.0, 0.5)
				_path(p.slice(0, 11), INK)
		"spears":
			for s in [-1.0, 1.0]:
				_line(Vector2(mid + s * 40, y), Vector2(mid + s * 26, far + 3), Color("e8e8f0"), 2.0)
		"ornament":
			_line(Vector2(mid, far + 8), Vector2(mid, far - 5), Color("f0f0f8"), 2.0)
			_ring(Vector2(mid, far - 8), 4.0, 1.5, Color("e8e8f0"))
			_line(Vector2(mid, y), Vector2(mid, far + 2), Color("c8c8d0"))
		"nose":
			_line(Vector2(mid, y), Vector2(mid, far + 1), Color("e0e0e8"), 2.0)
		"engine":
			for s in [-1.0, 1.0]:
				for k in 4:
					_box(Rect2(mid + s * (50 + k * 3) - 5, y - 12 - k * 5, 10, 5), "brushed", Color("c8c8d0"))
			_lump(mid, y - 14, 34, 16, Color("a8aab2"))
			for k in 3:
				_disc(Vector2(mid - 12 + k * 12, y - 34), 5.0, "brushed", Color("d8d8e0"))


## Something standing on the bonnet: a scoop, a shaker, a blower, with its mouth facing you dark.
func _lump(x: float, y: float, w: float, h: float, col: Color) -> void:
	var p := PackedVector2Array([Vector2(x - w / 2, y), Vector2(x - w * 0.42, y - h * 0.8), Vector2(x - w * 0.3, y - h), Vector2(x + w * 0.3, y - h), Vector2(x + w * 0.42, y - h * 0.8), Vector2(x + w / 2, y)])
	_fill(p, "plastic", col, 0.8, 0.2)
	_path(p, INK)
	_line(Vector2(x - w * 0.3, y - h + 1), Vector2(x + w * 0.3, y - h + 1), col.lightened(0.35))


# --- the screen and its frame ----------------------------------------------------------------

func _screen_frame() -> void:
	var trim := Color(c.dash).darkened(0.25)
	var pw: float = c.pillar
	var lean: float = c.rake
	var roof := 22.0
	if has("open"):  # no roof at all: only the edge of a low screen
		_line(Vector2(34, 66), Vector2(446, 66), Color("2a2c32"), 3.0)
		_line(Vector2(34, 65), Vector2(446, 65), Color("8a8f9e"))
		for s in [0, 1]:
			var bx := 34.0 if s == 0 else 446.0
			_line(Vector2(bx, 66), Vector2(bx + (-30.0 if s == 0 else 30.0), 158), Color("2a2c32"), 5.0)
		return
	var arch := 16.0 if has("canopy") else (10.0 if c.kind in ["sixties", "super", "fifties"] else 5.0)
	var top := PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, roof + arch + 4)])
	for i in 21:
		var t := 1.0 - i / 10.0
		top.append(Vector2(240 + t * (240 - lean * 0.35), roof + arch * t * t))
	top.append(Vector2(0, roof + arch + 4))
	_fill(top, "leather", trim, 0.18, 0.5)
	_path(top.slice(3, 24), INK)
	for side in [0, 1]:
		var s := 1.0 if side == 0 else -1.0
		var ox := 0.0 if side == 0 else float(W)
		var a := Vector2(ox + s * (lean * 1.1 + 4), roof + arch)
		var b := Vector2(ox + s * -12.0, 166)
		var pts := PackedVector2Array([a, a + Vector2(s * pw, 0), b + Vector2(s * (pw + 8), 0), b, Vector2(ox - s * 20, 166), Vector2(ox - s * 20, roof)])
		_fill(pts, "leather", trim, 0.5, 0.25)
		_line(a + Vector2(s * pw, 0), b + Vector2(s * (pw + 8), 0), INK)
		_line(a + Vector2(s * (pw - 2), 0), b + Vector2(s * (pw + 5), 0), trim.lightened(0.22))
	if has("split"):
		_fill(PackedVector2Array([Vector2(237, roof), Vector2(243, roof), Vector2(244, 156), Vector2(236, 156)]), "paint", Color.WHITE, 0.6, 0.5)
		_line(Vector2(236, roof), Vector2(236, 156), INK)
		_line(Vector2(244, roof), Vector2(244, 156), INK)
	# The mirror, with a strip of the dark road behind you in it.
	var mx := 240.0 + (x0 - 240.0) * 0.1
	var mr := Rect2(mx - 27, roof + 5, 54, 13)
	if c.kind == "race":
		mr = Rect2(mx - 44, roof + 5, 88, 11)
	_line(Vector2(mx, roof - 2), Vector2(mx, roof + 7), INK, 3.0)
	_box(mr.grow(2), "plastic", Color("1a1a1e"))
	_box(mr, "plastic", Color("2c3650"), 0.3, 0.8, false)
	_line(Vector2(mr.position.x + 3, mr.end.y - 4), Vector2(mr.end.x - 4, mr.end.y - 4), Color("12141c"), 2.0)
	_put(int(mr.position.x) + 9, int(mr.position.y) + 5, Color("ffe8b0"))
	_put(int(mr.position.x) + 14, int(mr.position.y) + 5, Color("ffe8b0"))
	if c.kind in ["nineties", "eighties", "modern", "super", "race"] and not has("canopy"):
		for x in range(0, W):  # a tinted strip across the top of the glass
			for y in range(int(roof), int(roof) + 18):
				if img.get_pixel(x, y).a < 0.1 and paint.get_pixel(x, y).a < 0.1:
					img.set_pixel(x, y, Color(0.08, 0.12, 0.2, 0.34 * (1.0 - (y - roof) / 18.0)))
	if has("cage"):
		for p in [[Vector2(52, 20), Vector2(8, 168)], [Vector2(428, 20), Vector2(472, 168)], [Vector2(-4, 60), Vector2(62, 22)], [Vector2(484, 60), Vector2(418, 22)], [Vector2(40, 24), Vector2(440, 24)]]:
			_line(p[0], p[1], INK, 8.0)
			_line(p[0], p[1], Color("8a8f9e") if c.wheel == "butterfly" else Color(c.accent).darkened(0.1), 6.0)
			_line(p[0] + Vector2(-1, -1), p[1] + Vector2(-1, -1), Color.WHITE.darkened(0.15), 1.0)


# --- the dashboard -----------------------------------------------------------------------------

## The top edge of the dashboard, left to right.
func _outline() -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 49:
		var x := i * 10.0
		var d := absf(x - x0)
		var y := 154.0
		match c.shape:
			"flat":
				y = 155.0 - 2.0 * cos((x - 240.0) / 153.0)
			"narrow":
				y = 153.0 - 4.0 * cos((x - 240.0) / 153.0)
			"slab":
				y = 147.0 if d < 66.0 else (147.0 + (d - 66.0) * 0.8 if d < 76.0 else 155.0)
			"humps":
				var far := absf(x - (480.0 - x0))
				y = 155.0 - 13.0 * smoothstep(76.0, 46.0, d) - 6.0 * smoothstep(80.0, 50.0, far)
			"crown":
				y = 153.0 - 5.0 * cos((x - 240.0) / 153.0) - 5.0 * smoothstep(60.0, 30.0, d)
			"upright":
				y = 152.0 - 10.0 * smoothstep(96.0, 72.0, d)
			"box":
				y = 143.0 if d < 58.0 else (143.0 + (d - 58.0) * 1.3 if d < 68.0 else 157.0)
			"wrap":
				y = 156.0 - 16.0 * smoothstep(84.0, 34.0, d) + 2.0 * smoothstep(80.0, 160.0, (x - x0) * away)
			"smooth":
				y = 152.0 - 8.0 * smoothstep(70.0, 40.0, d)
			"low":
				y = 158.0 - 12.0 * smoothstep(62.0, 34.0, d) + 5.0 * smoothstep(60.0, 220.0, d)
			"panel":
				y = 158.0 - 14.0 * smoothstep(56.0, 46.0, d)
			"shelf":
				y = 151.0 - 8.0 * smoothstep(66.0, 58.0, d)
		p.append(Vector2(x, y))
	return p


func _dash() -> void:
	var edge := _outline()
	var pad := Color(c.dash)
	var all := edge.duplicate()
	all.append_array([Vector2(W, H), Vector2(0, H)])
	_fill(all, "leather", pad.darkened(0.2), 0.5, 0.12)
	# Knee room: the edge of the lower panel, and the pedals in the dark.
	for k in 3:
		_box(Rect2(x0 - 34 + k * 24, 256 - (4 if k == 2 else 0), 13, 14 + k * 2), "brushed", Color("6a6e7a"), 0.45, 0.3)
	# The face, under a padded roll.
	var roll := 13.0 if c.shape in ["wrap", "smooth", "low", "box", "shelf", "humps"] else 8.0
	var face := PackedVector2Array()
	for q in edge:
		face.append(q + Vector2(0, roll))
	var low := PackedVector2Array()
	for i in edge.size():
		var q := edge[edge.size() - 1 - i]
		low.append(Vector2(q.x, minf(226.0, 214.0 + absf(q.x - 240.0) * 0.03)))
	var f := face.duplicate()
	f.append_array(low)
	_fill(f, c.face, Color(c.face_c), 0.78, 0.3)
	_path(low, INK)
	# The roll catches the light from the screen.
	var top := edge.duplicate()
	for i in face.size():
		top.append(face[face.size() - 1 - i])
	_fill(top, "leather", pad, 0.9, 0.2)
	_path(edge, pad.lightened(0.4) if pad.v < 0.6 else pad.lightened(0.2))
	_path(face, INK)
	if c.kind in ["super", "modern", "sixties"] or c.face == "leather":
		for i in range(2, 470, 5):  # stitching
			var k := clampi(i / 10, 0, edge.size() - 2)
			var q := edge[k].lerp(edge[k + 1], (i % 10) / 10.0)
			_put(i, int(q.y + roll - 3), pad.lightened(0.5) if pad.v < 0.5 else pad.darkened(0.3))
	if has("chrome_strip"):
		for k in 3:
			_line(Vector2(0, 206 + k * 2), Vector2(W, 206 + k * 2), [Color("f0f0f8"), Color("a8aab4"), Color("6a6c78")][k])
	if has("red_line"):
		_path(PackedVector2Array(Array(face).map(func(q): return q + Vector2(0, 3))), Color(c.accent))
	# The hood over the dials, dark inside.
	if c.dials in ["twin", "centre", "five", "square", "digital", "race", "mini", "many", "twin_row"]:
		var wide: float = {"five": 76.0, "digital": 58.0, "race": 50.0, "mini": 46.0, "centre": 56.0, "many": 58.0, "twin_row": 44.0}.get(c.dials, 60.0)
		var den := PackedVector2Array()
		for i in 17:
			var t := i / 16.0 * 2.0 - 1.0
			var bend := (pow(absf(t), 6.0) if c.shape in ["box", "shelf", "panel", "slab"] else pow(absf(t), 2.6)) * 34.0
			den.append(Vector2(x0 + t * wide, 168.0 + bend))
		den.append(Vector2(x0 + wide, 214))
		den.append(Vector2(x0 - wide, 214))
		_fill(den, "plastic", Color("101116"), 0.25, 0.5)
		_path(den.slice(0, 17), INK, 2.0)


## Between the seats and in the middle of the dashboard.
func _middle() -> void:
	var m := 240.0 + away * 6.0
	if c.get("seat", "left") == "middle":
		return
	var acc := Color(c.accent)
	if has("tunnel") or has("wide_tunnel") or has("shifter") or has("gate") or has("pistol"):
		var w := 46.0 if has("wide_tunnel") else 32.0
		var t := PackedVector2Array([Vector2(m - w * 0.8, 206), Vector2(m + w * 0.8, 206), Vector2(m + w * 1.35, H), Vector2(m - w * 1.35, H)])
		_fill(t, "leather" if c.face != "carbon" else "carbon", Color(c.dash), 0.55, 0.3)
		_line(t[0], t[3], INK)
		_line(t[1], t[2], INK)
	if has("wide_screen"):
		_box(Rect2(m - 30, 168, 250 if away > 0 else 60, 24).abs() if away > 0 else Rect2(20, 168, 220, 24), "plastic", Color("05070c"))
		for k in 5:
			_line(Vector2(m - 20 + k * 34, 182), Vector2(m - 4 + k * 34, 182), acc.darkened(0.2 + k * 0.1), 2.0)
	if has("screen") or has("navi"):
		var r := Rect2(m - 27, 166, 54, 34) if has("screen") else Rect2(m - 22, 168, 44, 26)
		_box(r, "plastic", Color("05070c"), 0.5, 0.2)
		_ring(r.get_center() + Vector2(-8, 0), 9.0, 1.2, acc, false)
		for k in 4:
			_line(Vector2(r.end.x - 18, r.position.y + 7 + k * 6), Vector2(r.end.x - 6 - k * 2, r.position.y + 7 + k * 6), acc.darkened(0.15 * k))
	var vy := 172.0 if not (has("screen") or has("navi") or has("wide_screen")) else 206.0
	if has("vents") or has("slim_vents"):
		var h := 5.0 if has("slim_vents") else 11.0
		for s in [-1.0, 1.0]:
			var r := Rect2(m + s * 17 - 15, vy, 30, h)
			_box(r, "plastic", Color("0c0d12"))
			for k in int(h / 3.0):
				_line(Vector2(r.position.x + 2, vy + 2 + k * 3), Vector2(r.end.x - 3, vy + 2 + k * 3), Color("4a4e5a"))
	if has("round_vents") or has("hex_vents"):
		for k in 3:
			var at := Vector2(m - 26 + k * 26, 212 if has("screen") else 180)
			if has("hex_vents"):
				var hex := PackedVector2Array()
				for i in 6:
					hex.append(at + Vector2.from_angle(i * TAU / 6.0) * Vector2(12, 10))
				_fill(hex, "plastic", Color("0a0b10"), 0.4, 0.4)
				hex.append(hex[0])
				_path(hex, acc)
			else:
				_disc(at, 10.0, "plastic", Color("0a0b10"))
				_ring(at, 10.0, 1.6, acc if c.kind != "nineties" else Color("c8ccd8"))
				_line(at - Vector2(7, 0), at + Vector2(7, 0), Color("5a5e6a"))
				_line(at - Vector2(0, 7), at + Vector2(0, 7), Color("5a5e6a"))
	if has("radio"):
		var r := Rect2(m - 24, 190, 48, 12)
		_box(r, "brushed" if c.kind in ["fifties", "slab", "muscle"] else "plastic", Color("b0a890") if c.kind in ["fifties", "slab", "muscle"] else Color("15161c"))
		_box(Rect2(m - 13, 193, 26, 6), "plastic", Color("f0d890") if c.kind in ["fifties", "slab", "muscle"] else Color("1c5a48"), 0.8, 0.5)
		for s in [-1.0, 1.0]:
			_disc(Vector2(m + s * 18, 196), 3.5, "brushed", Color("e0e0e8"))
	if has("toggles") or has("switches"):
		for k in 6:
			var at := Vector2(m - 25 + k * 10, 208)
			_disc(at, 3.0, "brushed", Color("9a9ca8"))
			_line(at, at + Vector2(0, -5 if k % 3 else 4), Color("f0f0f8"), 2.0)
			if has("switches") and k % 2 == 0:
				_put(int(at.x), int(at.y) + 6, acc)
	if has("rally") :
		_box(Rect2(m - 24, 170, 48, 16), "plastic", Color("14161a"))
		_box(Rect2(m - 20, 173, 24, 9), "plastic", Color("3a0c08"))
		for k in 3:
			_line(Vector2(m - 17 + k * 7, 175), Vector2(m - 17 + k * 7, 180), Color("ff5a3a"), 2.0)
	var lever := Vector2(m + away * -4.0, 232)
	if has("shifter") or has("pistol") or has("gate"):
		if has("gate"):
			_box(Rect2(lever.x - 16, 226, 32, 22), "brushed", Color("c8ccd8"), 0.9, 0.5)
			for k in 3:
				_line(Vector2(lever.x - 9 + k * 9, 229), Vector2(lever.x - 9 + k * 9, 244), INK, 2.0)
			_line(Vector2(lever.x - 9, 236), Vector2(lever.x + 9, 236), INK, 2.0)
		else:
			_fill(PackedVector2Array([lever + Vector2(-12, 22), lever + Vector2(-5, 6), lever + Vector2(5, 6), lever + Vector2(12, 22)]), "leather", Color("1c1a1c"), 0.6, 0.2)
		_line(lever + Vector2(0, 8), lever + Vector2(0, -12), Color("c8ccd8"), 3.0)
		if has("pistol"):
			_fill(PackedVector2Array([lever + Vector2(-4, -8), lever + Vector2(-6, -30), lever + Vector2(5, -32), lever + Vector2(6, -8)]), "wood", Color("7a4a24"), 0.8, 0.4)
		else:
			_disc(lever + Vector2(0, -15), 6.0, "leather", acc.darkened(0.1) if c.kind != "eighties" else Color("1a1a1e"), 0.95, 0.3)
			_put(int(lever.x) - 2, int(lever.y) - 18, Color.WHITE)
	if has("levers"):
		for k in 3:
			_line(Vector2(m - 14 + k * 14, 250), Vector2(m - 18 + k * 15, 204), Color("b0b4c0"), 3.0)
			_disc(Vector2(m - 18 + k * 15, 202), 5.0, "plastic", [Color("c8282d"), Color("2d6ac8"), Color("e0b020")][k], 0.9, 0.3)
	if has("flap"):
		_box(Rect2(m - 7, 216, 14, 10), "plastic", Color("c8181c"), 0.9, 0.4)


func _doors() -> void:
	var col := Color(c.dash).darkened(0.1)
	for s in [0, 1]:
		var ox := 0.0 if s == 0 else float(W)
		var k := 1.0 if s == 0 else -1.0
		_fill(PackedVector2Array([Vector2(ox, 168), Vector2(ox + k * 12, 172), Vector2(ox + k * 30, H), Vector2(ox, H)]), "leather", col, 0.45, 0.15)
		_line(Vector2(ox + k * 12, 172), Vector2(ox + k * 30, H), INK)
		if c.kind not in ["race"]:  # an armrest and the door handle
			_fill(PackedVector2Array([Vector2(ox, 222), Vector2(ox + k * 21, 228), Vector2(ox + k * 25, 240), Vector2(ox, 238)]), "leather", Color(c.face_c), 0.8, 0.4)
			_line(Vector2(ox + k * 4, 206), Vector2(ox + k * 13, 209), Color("d8dae4"), 2.0)
		if has("glow"):
			_line(Vector2(ox + k * 3, 190), Vector2(ox + k * 20, 226), Color(c.accent), 1.0)
	if has("glow"):
		var edge := _outline()
		_path(PackedVector2Array(Array(edge).map(func(q): return q + Vector2(0, 15))), Color(c.accent).darkened(0.15))


# --- dials ----------------------------------------------------------------------------------------

func _dial(d: Dictionary) -> void:
	var at: Vector2 = d.at
	var r: float = d.r
	var face := Color(c.dial_c)
	var ink := Color(c.ink)
	var ring: Color = {"chrome": Color("d8dae4"), "brass": Color("d8a850"), "flat": Color("3a3c44"), "none": Color("1a1c22")}[c.ring]
	match d.face:
		"round":
			if d.of == "rpm" and at.y < 165.0:  # a rev counter on its own stalk
				_line(at + Vector2(0, r - 2), at + Vector2(0, r + 14), Color("8a8f9e"), 3.0)
			_disc(at, r + 2.0, "plastic", INK)
			_disc(at, r, "plastic", face, 0.45, 0.6)
			_ring(at, r + 1.5, 2.0 if r > 9.0 else 1.5, ring, c.ring in ["chrome", "brass"])
			var n := 9 if r > 12.0 else 5
			for i in n:
				var a := deg_to_rad(135.0 + 270.0 * i / (n - 1))
				var v := Vector2.from_angle(a)
				var hot: bool = d.of == "rpm" and i >= n - 2
				_line(at + v * (r - 2.0), at + v * (r - (5.0 if r > 12.0 else 3.5)), Color("ff4a3a") if hot else ink)
		"half":
			for y in range(int(at.y - r * 0.55), int(at.y) + 9):
				for x in range(int(at.x - r), int(at.x + r) + 1):
					var q := Vector2((x - at.x) / r, (y - at.y - 6.0) / (r * 0.6))
					if q.length() <= 1.0 and y < at.y + 8:
						_put(x, y, _tone(ring if q.length() > 0.92 or y > at.y + 6 else face, 0.6, x, y))
			for i in 11:
				var a := deg_to_rad(188.0 + 164.0 * i / 10.0)
				var v := Vector2(cos(a), sin(a) * 0.6)
				_line(at + Vector2(0, 6) + v * r * 0.86, at + Vector2(0, 6) + v * r * 0.74, ink)
		"square":
			_box(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), "plastic", face, 0.5, 0.5)
			for i in 9:
				var v := Vector2.from_angle(deg_to_rad(135.0 + 270.0 * i / 8.0))
				_line(at + v * (r - 2.0), at + v * (r - 5.0), Color("ff4a3a") if d.of == "rpm" and i > 6 else ink)
		"bar", "arc", "number", "level":
			if d.face == "bar" or d.face == "arc":
				var box := Rect2(at.x - r, at.y - 9, r * 2, 34)
				_box(box, "plastic", face, 0.6, 0.5)
				_line(box.position + Vector2(1, 1), Vector2(box.end.x - 2, box.position.y + 1), ring.lightened(0.2))


# --- what makes it that car ---------------------------------------------------------------------------

func _extras() -> void:
	var acc := Color(c.accent)
	var far := 240.0 + away * 118.0
	if has("clock"):
		_disc(Vector2(far, 178), 9.0, "plastic", Color("e8e0c8"), 0.8, 0.6)
		_ring(Vector2(far, 178), 10.0, 1.5, Color("d8a850"))
		_line(Vector2(far, 178), Vector2(far, 172), INK)
		_line(Vector2(far, 178), Vector2(far + 4, 180), INK)
	if has("grab"):
		_line(Vector2(far - 34, 176), Vector2(far + 34, 176), INK, 6.0)
		_line(Vector2(far - 34, 175), Vector2(far + 34, 175), Color("8a8f9e"), 3.0)
	if has("vase"):
		_line(Vector2(240 + away * 26, 162), Vector2(240 + away * 26, 148), Color("e8e8f0"), 4.0)
		for k in 5:
			_disc(Vector2(240 + away * 26, 140) + Vector2.from_angle(k * TAU / 5.0) * 4.0, 2.6, "plastic", Color("f0e060") if k % 2 else Color("ff8a9a"), 0.9, 0.6)
		_put(int(240 + away * 26), 140, Color("7a4a24"))
	if has("dice"):
		var mx := 240.0 + (x0 - 240.0) * 0.1
		for k in 2:
			var at := Vector2(mx - 7 + k * 12, 62 + k * 5)
			_line(Vector2(mx, 40), at, Color("f0f0f0"))
			_box(Rect2(at - Vector2(5, 0), Vector2(10, 10)), "plastic", Color("f0f0f0"), 0.8, 0.5)
			for q in [Vector2(-2, 3), Vector2(2, 7), Vector2(0, 5)]:
				_put(int(at.x + q.x), int(at.y + q.y), INK)
	if has("charm"):
		var mx := 240.0 + (x0 - 240.0) * 0.1
		_line(Vector2(mx, 40), Vector2(mx, 54), Color("f0f0f0"))
		_box(Rect2(mx - 4, 54, 8, 13), "plastic", Color("c8282d"), 0.9, 0.5)
		_line(Vector2(mx - 2, 58), Vector2(mx + 2, 58), Color("ffe08a"))
	if has("hula"):
		var at := Vector2(far - away * 40, 152)
		_fill(PackedVector2Array([at + Vector2(-6, 0), at + Vector2(-3, -9), at + Vector2(3, -9), at + Vector2(6, 0)]), "plastic", Color("5aa84a"), 0.9, 0.4)
		_line(at + Vector2(0, -9), at + Vector2(0, -16), Color("8a5a3a"), 3.0)
		_disc(at + Vector2(0, -19), 3.0, "plastic", Color("8a5a3a"))
		_line(at + Vector2(-3, -21), at + Vector2(3, -21), Color("ff6a8a"), 2.0)
	if has("big_tach"):
		pass  # the "wide" dials already stand one on the dashboard
	if has("pod") or has("three_pods"):
		for k in (3 if has("three_pods") else 1):
			var at := Vector2(240 + away * (-4 + k * 20), 150 - (2 if k == 1 else 0))
			_disc(at, 9.5, "plastic", Color("15161a"), 0.8, 0.2)
			_disc(at, 7.0, "plastic", Color(c.dial_c), 0.6, 0.6)
			_line(at, at + Vector2(-4, -3), Color(c.needle))
			_ring(at, 8.0, 1.0, acc)
	if has("compass"):
		_disc(Vector2(240, 146), 8.0, "plastic", Color("15161a"), 0.9, 0.3)
		_line(Vector2(236, 144), Vector2(244, 144), Color("f0f0f0"))
		_put(240, 142, Color("ff4a3a"))
	if has("cb"):
		_box(Rect2(240 - 20, 208, 40, 12), "plastic", Color("18181c"))
		_put(250, 213, Color("ff4a3a"))
		for k in 9:
			_line(Vector2(240 + away * (22 + k * 3), 214 + (k % 2) * 4), Vector2(240 + away * (25 + k * 3), 214 + ((k + 1) % 2) * 4), INK, 2.0)
	if has("golfball") :
		_disc(Vector2(240 + away * 2, 216), 6.5, "plastic", Color("f0f0f0"), 0.95, 0.5)
	if has("curtains"):
		for s in [0, 1]:
			for k in 4:
				var cx := (4 + k * 5) if s == 0 else (W - 5 - k * 5)
				_line(Vector2(cx, 40), Vector2(cx, 120), Color("c86428").lightened(0.12 * (k % 2)), 4.0)
	if has("column_shift"):
		_line(Vector2(x0 + away * 14, 204), Vector2(x0 + away * 66, 186), Color("d8dae4"), 3.0)
		_disc(Vector2(x0 + away * 67, 185), 5.0, "plastic", Color("1a1a1e"), 0.9, 0.3)
	if has("harness"):
		for s in [-1.0, 1.0]:
			_fill(PackedVector2Array([Vector2(x0 + s * 60, H), Vector2(x0 + s * 84, 244), Vector2(x0 + s * 98, 248), Vector2(x0 + s * 80, H)]), "leather", acc.darkened(0.1), 0.8, 0.4)
	if has("leds"):
		for k in 9:
			_disc(Vector2(x0 - 28 + k * 7, 168), 2.4, "plastic", Color("1a1c20"), 0.5, 0.5)
	if has("tilt"):
		_line(Vector2(240 - away * 34, 168), Vector2(240 - away * 24, 206), INK, 2.0)
	# The glovebox, on the far side.
	if c.get("seat", "left") != "middle" and not has("grab") and not has("open"):
		var g := PackedVector2Array([Vector2(far - 34, 190), Vector2(far + 46, 190), Vector2(far + 44, 210), Vector2(far - 32, 210), Vector2(far - 34, 190)])
		_path(g, Color(c.dash).darkened(0.5))
		_put(int(far + 4), 193, Color("c8ccd8"))


# --- the steering wheel ----------------------------------------------------------------------------------

func _wheel() -> Image:
	var keep := img
	var keep_paint := paint
	img = Image.create(200, 200, false, Image.FORMAT_RGBA8)
	var m := Vector2(100, 100)
	var r: float = c.r
	var col := Color(c.wheel_c)
	var acc := Color(c.accent)
	var kind: String = c.wheel
	var rim := {"banjo": 5.0, "thin2": 4.5, "thin3": 5.0, "two_spoke": 6.0, "wood3": 6.5, "one_spoke": 7.0, "sport3": 8.0, "sport4": 8.0, "deep3": 8.5, "airbag3": 9.0, "airbag4": 9.0,
		"flat3": 9.0, "suede": 9.0, "yoke": 10.0, "butterfly": 9.0}[kind] as float
	var mat := "wood" if kind == "wood3" else ("leather" if kind not in ["banjo", "thin2"] else "plastic")
	# Spokes first, the rim over their ends.
	var spokes: Array = {"banjo": [20.0, 160.0, 90.0], "thin2": [8.0, 172.0], "thin3": [0.0, 180.0, 90.0], "two_spoke": [14.0, 166.0], "wood3": [0.0, 180.0, 90.0], "one_spoke": [62.0],
		"sport3": [10.0, 170.0, 90.0], "sport4": [-12.0, 192.0, 35.0, 145.0], "deep3": [0.0, 180.0, 90.0], "airbag3": [8.0, 172.0, 90.0], "airbag4": [-10.0, 190.0, 50.0, 130.0],
		"flat3": [6.0, 174.0, 90.0], "suede": [0.0, 180.0, 90.0], "yoke": [0.0, 180.0], "butterfly": [0.0, 180.0]}[kind]
	var metal := kind in ["banjo", "thin3", "wood3", "deep3", "suede", "butterfly"]
	for deg in spokes:
		var v := Vector2.from_angle(deg_to_rad(deg))
		var n := Vector2(-v.y, v.x)
		if kind == "banjo":
			for k in 4:
				_line(m + v * 12 + n * (k * 3 - 4.5), m + v * (r - 3) + n * (k * 3 - 4.5), Color("d8dae4").darkened(0.1 * (k % 2)), 1.0)
			continue
		var a := 9.0 if metal else 13.0
		var b := 5.0 if metal else 8.0
		if kind == "one_spoke":
			a = 16.0
			b = 12.0
		_fill_any(PackedVector2Array([m + v * 8 - n * a / 1.3, m + v * 8 + n * a / 1.3, m + v * (r - 2) + n * b / 1.3, m + v * (r - 2) - n * b / 1.3]), "brushed" if metal else "leather", Color("b8bac4") if metal else col.lightened(0.06), 0.75, 0.4)
		if metal:
			for k in 3:
				_disc(m + v * (r * (0.35 + k * 0.17)), 2.2, "plastic", INK)
	_rim(m, r, rim, mat, col, kind)
	if kind in ["sport3", "sport4", "suede", "flat3", "butterfly", "yoke"] or has("red_line"):  # the mark at the top
		if kind not in ["butterfly", "yoke"]:
			_line(m + Vector2(-2, -r + 1), m + Vector2(-2, -r + rim), acc, 4.0)
	# The hub.
	match kind:
		"airbag3", "airbag4", "flat3":
			_fill_any(PackedVector2Array([m + Vector2(-22, -13), m + Vector2(22, -13), m + Vector2(25, 4), m + Vector2(13, 19), m + Vector2(-13, 19), m + Vector2(-25, 4)]), "leather", col.lightened(0.05), 0.75, 0.25)
			_ring(m + Vector2(0, 1), 5.0, 1.5, acc if kind == "flat3" else Color("c8ccd8"))
			if kind == "flat3":
				for s in [-1.0, 1.0]:
					for k in 3:
						_disc(m + Vector2(s * (31 + k * 6), 0 + k), 2.0, "plastic", acc if k == 0 else Color("c8ccd8"))
		"yoke":
			_box(Rect2(m.x - 34, m.y - 22, 68, 40), "carbon", Color("2a2c32"), 0.7, 0.4)
			for k in 6:
				_disc(m + Vector2(-27 + (k % 3) * 7 + (34 if k > 2 else 0), 11), 2.6, "plastic", [acc, Color("ff4a3a"), Color("3a7aff"), Color("f0d030"), Color("f0f0f0"), acc][k])
		"one_spoke":
			_disc(m, 13.0, "plastic", col.lightened(0.08), 0.8, 0.3)
		"two_spoke":
			_fill_any(PackedVector2Array([m + Vector2(-30, -8), m + Vector2(30, -8), m + Vector2(36, 14), m + Vector2(-36, 14)]), "leather", col.lightened(0.05), 0.75, 0.3)
			_line(m + Vector2(-20, 3), m + Vector2(20, 3), Color("c8b48a") if c.kind == "slab" else Color("8a8f9e"))
		_:
			_disc(m, 12.0 if kind != "banjo" else 11.0, "plastic", INK)
			_disc(m, 10.0, "brushed" if metal else "plastic", Color("c8ccd8") if kind in ["banjo", "wood3", "thin3", "thin2"] else Color("1c1c20"), 0.9, 0.3)
			_disc(m, 5.0, "plastic", acc if kind not in ["banjo", "thin2"] else Color("c8282d"), 0.9, 0.4)
			if kind in ["banjo", "thin2"]:
				_ring(m, r * 0.62, 1.6, Color("d8dae4"))  # the horn ring
	var out := img
	img = keep
	paint = keep_paint
	return out


func _rim(m: Vector2, r: float, w: float, mat: String, col: Color, kind: String) -> void:
	for y in 200:
		for x in 200:
			var p := Vector2(x + 0.5, y + 0.5) - m
			var d := p.length()
			var rr := r
			if kind == "flat3" and p.y > r * 0.78:  # flat at the bottom
				rr = r * 0.82 / maxf(0.2, p.y / maxf(d, 0.01))
			if (kind == "yoke" or kind == "butterfly") and absf(p.y) > r * (0.42 if kind == "yoke" else 0.6):
				continue
			if d > rr + 1.0 or d < rr - w - 1.0:
				continue
			if d > rr or d < rr - w:
				_put(x, y, INK)
				continue
			var t := (rr - d) / w
			var light := 0.35 + sin(t * PI) * 0.45 - p.y / r * 0.22
			if mat == "wood":
				light += sin(p.angle() * 26.0) * 0.08
			if kind == "sport3" or kind == "deep3" or kind == "airbag3":
				if int(absf(rad_to_deg(p.angle())) / 4.0) % 8 == 0 and t < 0.3:
					light -= 0.25
			_put(x, y, _mat(mat if mat != "wood" else "plastic", col, light, x, y))


## _fill for the wheel's own picture (no paint layer, any size).
func _fill_any(pts: PackedVector2Array, what: String, col: Color, top: float, low: float) -> void:
	_fill(pts, what, col, top, low)
	var closed := pts.duplicate()
	closed.append(pts[0])
	_path(closed, INK)
