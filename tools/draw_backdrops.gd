extends SceneTree
## Draws night scenes for venues that have no generated picture yet (320x180 art pixels, like the imported ones).
##   godot --headless --path . -s tools/draw_backdrops.gd [-- --preview <folder>]

const W := 320
const H := 180
const GROUND := 130  ## where BackdropView expects the ground

var img: Image
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var preview := args[args.find("--preview") + 1] if args.has("--preview") else ""
	for id in ["finals_raceway", "alpenfeld_airfield", "pass_road", "old_runway"]:
		img = Image.create(W, H, false, Image.FORMAT_RGBA8)
		rng.seed = String(id).hash()
		call("_" + id)
		if preview != "":
			img.resize(W * 4, H * 4, Image.INTERPOLATE_NEAREST)
			img.save_png(preview.path_join(id + ".png"))
		else:
			DirAccess.make_dir_recursive_absolute("res://art/venues/" + id)
			img.save_png("res://art/venues/%s/backdrop.png" % id)
	print("draw_backdrops: done")
	quit()


# --- scenes ---------------------------------------------------------------------

func _finals_raceway() -> void:
	_sky([Color("0d0a24"), Color("1a1238"), Color("2c1a4e"), Color("472760")])
	_stars(50, 60)
	for s in [[60, -0.5], [150, 0.35], [262, -0.25]]:  # searchlights
		for y in range(0, 92):
			var x := int(s[0] + s[1] * (92 - y))
			var w := 2 + (92 - y) / 14
			for k in w:
				_mix(x + k - w / 2, y, Color("8f86c8"), 0.16)
	for f in [[52, 26, Color("ff7a5a")], [118, 16, Color("ffd24b")], [206, 30, Color("6ad1ff")], [286, 20, Color("ff8ad0")]]:
		_firework(f[0], f[1], f[2])
	_stand(0, 128, 62)
	_stand(192, 128, 62)
	_rect(134, 58, 52, 34, Color("15131f"))  # scoreboard
	_rect(137, 61, 46, 28, Color("2b3a6b"))
	for i in 5:
		_rect(140 + i * 9, 66, 6, 3, Color("ffd24b"))
		_rect(140 + i * 9, 74, 6, 3, Color("7fd0ff"))
		_rect(140 + i * 9, 82, 6, 3, Color("ff8a6a"))
	_rect(142, 92, 4, 38, Color("2a2838"))
	_rect(174, 92, 4, 38, Color("2a2838"))
	for x in [14, 126, 190, 304]:
		_light_tower(x, 34)
	for i in 20:
		var x := 4 + i * 16
		_rect(x, 118, 1, 12, Color("8a8f9e"))
		_rect(x + 1, 118, 5, 4, [Color("c8282d"), Color("ffd24b"), Color("2d6ac8"), Color("f0f0f0")][i % 4])
	_ground(Color("1a1822"), Color("121018"))


func _alpenfeld_airfield() -> void:
	_sky([Color("081428"), Color("0e2140"), Color("17345a"), Color("2a5078")])
	_stars(80, 80)
	_moon(250, 26, 9)
	_mountains(66, 30, Color("22406a"), Color("c8dcf0"), 11)
	_mountains(88, 18, Color("16304e"), Color("8fb0d0"), 4)
	_pines(112, 14, Color("0b1e28"))
	_pines(120, 10, Color("08161e"))
	for x in range(36, 104):  # curved-roof hangar
		var t := (x - 70) / 34.0
		var top := int(112 - 20.0 * sqrt(maxf(0.0, 1.0 - t * t)))
		_rect(x, top, 1, GROUND - top, Color("5a6878") if x % 6 else Color("4a5666"))
		_rect(x, top, 1, 2, Color("8c9cb0"))
	_rect(50, 106, 40, 24, Color("ffd98a"))
	_rect(50, 106, 40, 2, Color("3a4452"))
	for x in [60, 70, 80]:
		_rect(x, 108, 1, 22, Color("c89a50"))
	_rect(206, 82, 10, 48, Color("d8dee8"))  # control tower
	_rect(206, 82, 3, 48, Color("a8b4c4"))
	_rect(201, 70, 20, 12, Color("2a3444"))
	_rect(202, 72, 18, 7, Color("9ce0ff"))
	for x in [206, 211, 216]:
		_rect(x, 72, 1, 7, Color("2a3444"))
	_rect(200, 68, 22, 2, Color("e8eef8"))
	_rect(210, 60, 1, 8, Color("a8b4c4"))
	_glow(210, 59, 7, Color("ff5a4a"))
	_rect(150, 108, 1, 22, Color("c8d0dc"))  # windsock
	for i in 10:
		_rect(151 + i, 108 + i / 4, 1, 5 - i / 4, Color("ff7a3c") if i / 3 % 2 == 0 else Color("f0f0f0"))
	_ground(Color("16242a"), Color("0e181c"))
	for i in 16:
		_glow(10 + i * 20, 132, 3, Color("6ab8ff") if i % 2 else Color("f4f8ff"))


func _pass_road() -> void:
	_sky([Color("0a1024"), Color("121c3a"), Color("1e2e54"), Color("34486e")])
	_stars(70, 70)
	_moon(84, 24, 11)
	_mountains(58, 34, Color("2a3a5e"), Color("d8e4f4"), 13)
	_mountains(92, 20, Color("1a2a44"), Color("7f98ba"), 3)
	for i in 5:  # low cloud in the valley
		var cx := rng.randi_range(0, W)
		for k in 60:
			var t := absf(k - 30) / 30.0
			for dy in int(4 * (1.0 - t) + 1):
				_mix(posmod(cx + k, W), 98 + i * 3 + dy, Color("8fa4c4"), 0.35)
	_pines(120, 16, Color("0c1a22"))
	for x in range(196, 320):  # rock wall
		var top := int(64 + 12 * sin(x * 0.07) + 5 * sin(x * 0.31) + maxf(0, 210 - x) * 3.4)
		for y in range(maxi(0, top), GROUND):
			var v := sin(x * 0.5 + y * 0.23) + sin(y * 0.61 - x * 0.17)
			_px(x, y, Color("4a4e5c") if v > 0.7 else (Color("2e323e") if v < -0.6 else Color("3b3f4c")))
		_px(x, top, Color("6e7484"))
	_rect(98, 98, 22, 32, Color("c8c4b8"))  # chapel
	_rect(98, 98, 6, 32, Color("9a968c"))
	for i in 13:
		_rect(97 + i, 97 - i, 24 - i * 2, 1, Color("5a3a34"))
	_rect(106, 72, 7, 14, Color("c8c4b8"))
	for i in 5:
		_rect(105 + i, 71 - i, 9 - i * 2, 1, Color("5a3a34"))
	_rect(109, 60, 1, 7, Color("e8e0c8"))
	_rect(108, 62, 3, 1, Color("e8e0c8"))
	_rect(107, 106, 5, 9, Color("ffd27a"))
	_glow(109, 110, 10, Color("ffc86a"))
	_rect(30, 110, 34, 20, Color("5a4032"))  # hut
	for y in range(112, 130, 3):
		_rect(30, y, 34, 1, Color("46301f"))
	for i in 10:
		_rect(26 + i * 2, 109 - i, 42 - i * 4, 1, Color("e4ecf6"))
	_rect(42, 116, 6, 6, Color("ffcf70"))
	_ground(Color("20242c"), Color("14161c"))
	_rect(0, 122, W, 3, Color("9aa2b0"))  # guard rail
	_rect(0, 124, W, 1, Color("6a7280"))
	for x in range(6, W, 22):
		_rect(x, 122, 2, 9, Color("7c8492"))


func _old_runway() -> void:
	_sky([Color("0a1220"), Color("101e30"), Color("1a2e42"), Color("2c4656")])
	_stars(45, 70)
	_moon(196, 30, 8)
	_mountains(92, 14, Color("182a38"), Color("182a38"), 0)
	_pines(114, 8, Color("0d1a20"))
	for s in [[46, 30], [124, 34], [272, 32]]:  # half-round shelters
		for x in range(s[0] - s[1], s[0] + s[1]):
			var t: float = float(x - s[0]) / s[1]
			var top := int(GROUND - s[1] * 0.95 * sqrt(1.0 - t * t))
			for y in range(top, GROUND):
				_px(x, y, Color("4c5658") if (y - top) < 3 else (Color("3c4648") if (x + y) % 9 else Color("343c3e")))
		for x in range(s[0] - s[1] + 8, s[0] + s[1] - 8):
			var t: float = float(x - s[0]) / (s[1] - 8)
			var top := int(GROUND - (s[1] - 8) * 0.9 * sqrt(1.0 - t * t))
			_rect(x, top, 1, GROUND - top, Color("0e1416"))
		_rect(s[0] - 1, GROUND - int(s[1] * 0.6), 2, int(s[1] * 0.6), Color("2c3436"))
	for y in range(74, GROUND):  # radar tower
		var w := 3 + (y - 74) / 8
		_px(200 - w, y, Color("6a5a4a"))
		_px(200 + w, y, Color("6a5a4a"))
		if y % 8 == 0:
			_rect(200 - w, y, w * 2, 1, Color("5a4a3c"))
	for i in 22:
		var dy := int(sqrt(maxf(0.0, 121.0 - (i - 11) * (i - 11))) * 0.6)
		_rect(189 + i, 72 - dy, 1, dy, Color("8a7a66") if i % 4 else Color("6e5f4e"))
	_rect(199, 58, 1, 8, Color("a89880"))
	_glow(199, 57, 4, Color("ff4a3a"))
	for b in [8, 84, 160, 232, 312]:  # birches
		_rect(b, 96, 2, 34, Color("c8ccc4"))
		for k in 5:
			_px(b + k % 2, 100 + k * 6, Color("3a3e3c"))
		for k in 26:
			_px(b + rng.randi_range(-7, 8), 94 + rng.randi_range(-9, 10), Color("3c5040") if k % 3 else Color("566c50"))
	for x in range(0, W):  # fence with gaps
		if (x / 46) % 4 == 2:
			continue
		for y in range(114, GROUND):
			if (x + y) % 4 == 0 or (x - y) % 4 == 0:
				_mix(x, y, Color("8a949a"), 0.45)
		if x % 23 == 0:
			_rect(x, 110, 1, 20, Color("8a949a"))
		_px(x, 112 - int(x % 3 == 0), Color("7a848a"))
	for y in range(108, 134):  # ground fog
		for x in W:
			var d := 0.5 + 0.5 * sin(x * 0.03 + y * 0.4) * cos(x * 0.011)
			_mix(x, y, Color("8ea6b0"), 0.28 * d * (1.0 - absf(y - 122) / 14.0))
	_ground(Color("1e2426"), Color("141819"))
	for i in 30:
		var x := rng.randi_range(0, W - 8)
		_rect(x, rng.randi_range(134, 176), rng.randi_range(3, 9), 1, Color("0e1112"))


# --- brushes --------------------------------------------------------------------

func _px(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		img.set_pixel(x, y, c)


func _mix(x: int, y: int, c: Color, a: float) -> void:
	if x >= 0 and y >= 0 and x < W and y < H and a > 0.0:
		img.set_pixel(x, y, img.get_pixel(x, y).lerp(c, a))


func _rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in h:
		for i in w:
			_px(x + i, y + j, c)


## Bands of colour from the top, dithered into each other.
func _sky(cols: Array) -> void:
	var band := float(GROUND) / cols.size()
	for y in H:
		for x in W:
			var t := minf(y / band, cols.size() - 1.001)
			var i := int(t)
			var edge := t - i > 0.82 and (x + y) % 2 == 0
			img.set_pixel(x, y, cols[mini(i + int(edge), cols.size() - 1)])


func _stars(n: int, low: int) -> void:
	for i in n:
		var c := Color("f0f4ff") if i % 4 == 0 else Color("8c9cc4")
		_px(rng.randi_range(0, W - 1), rng.randi_range(0, low), c)


func _moon(x: int, y: int, r: int) -> void:
	_glow(x, y, r * 2, Color("8fa8d0"))
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			if i * i + j * j <= r * r:
				_px(x + i, y + j, Color("eef0e0") if i + j < r * 0.7 else Color("c4c8c0"))
	_rect(x - r / 2, y - 2, 3, 2, Color("ccd0c8"))
	_rect(x + 1, y + r / 3, 2, 2, Color("ccd0c8"))


## Ridge heights repeat over the width, so the picture tiles.
func _mountains(base: int, size: int, col: Color, snow: Color, cap: int) -> void:
	var ph := rng.randf() * TAU
	for x in W:
		var a := x * TAU / W
		var h := sin(a * 2 + ph) * 0.5 + sin(a * 5 + ph * 2) * 0.35 + absf(sin(a * 9 + ph)) * 0.5
		var top := int(base - h * size) + (x % 3)
		for y in range(top, GROUND):
			var depth := y - top
			var lit := sin(a * 18 + y * 0.12) > 0.2
			if cap > 0 and depth < cap + int(3 * sin(x * 0.9)) and y < base + 4:
				_px(x, y, snow if lit else snow.darkened(0.25))
			else:
				_px(x, y, col if lit else col.darkened(0.18))


func _pines(base: int, size: int, col: Color) -> void:
	var x := 0
	while x < W:
		var h := size + rng.randi_range(-size / 3, size / 2)
		for y in h:
			var w := int(y * 0.42) - (y % 4) / 2
			_rect(x - w, base - h + y, w * 2 + 1, 1, col)
		_rect(x - 4, base, 9, GROUND - base, col)
		x += rng.randi_range(5, 9)


func _glow(x: int, y: int, r: int, c: Color) -> void:
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var d := sqrt(i * i + j * j) / r
			if d < 1.0:
				_mix(x + i, y + j, c, (1.0 - d) * 0.45)
	_px(x, y, c.lightened(0.5))


## A grandstand in three tiers full of people and camera flashes.
func _stand(x0: int, w: int, top: int) -> void:
	for tier in 3:
		var y0 := top + tier * 22
		_rect(x0, y0 - 3, w, 3, Color("4a4460"))
		_rect(x0, y0, w, 18, Color("1c182a"))
		for y in range(y0 + 1, y0 + 17, 2):
			for x in range(x0 + 1, x0 + w - 1, 2):
				var r := rng.randf()
				if r < 0.72:
					_px(x, y, [Color("5a4a6a"), Color("7a5a5a"), Color("4a5a7a"), Color("8a7a6a"), Color("6a3a4a")][rng.randi_range(0, 4)])
				elif r < 0.745:
					_px(x, y, Color("ffffff"))
		_rect(x0, y0 + 18, w, 1, Color("6a6484"))
	_rect(x0, top - 6, w, 3, Color("38324c"))


func _light_tower(x: int, top: int) -> void:
	_rect(x, top, 2, GROUND - top, Color("4a4a5c"))
	_rect(x - 7, top - 6, 16, 8, Color("2a2a38"))
	for j in 2:
		for i in 4:
			_rect(x - 6 + i * 4, top - 5 + j * 4, 2, 2, Color("fff8d8"))
	_glow(x + 1, top - 2, 14, Color("ffe8a8"))


func _firework(x: int, y: int, c: Color) -> void:
	for a in 14:
		var d := Vector2.from_angle(a * TAU / 14.0)
		for r in range(3, 13):
			if (r + a) % 3 != 0:
				var p := Vector2(x, y) + d * r + Vector2(0, r * r * 0.02)
				_px(int(p.x), int(p.y), c if r < 9 else c.darkened(0.4))
	_glow(x, y, 8, c)


func _ground(c: Color, low: Color) -> void:
	for y in range(GROUND, H):
		for x in W:
			_px(x, y, c if y < GROUND + 8 or (y < GROUND + 12 and (x + y) % 2) else low)
