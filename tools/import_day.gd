extends SceneTree
## The places at other times of the day: art_src/places/<place>_<phase>.png laid over the picture the place already has, and
## the phases nobody painted made from the ones somebody did (morning and evening light over the day).
##   godot --headless --path . -s tools/import_day.gd

const PHASES := ["morning", "day", "evening", "night"]
const PLACES := ["town", "garage", "car_lot", "junkyard", "dealership", "diner", "office", "speed_shop"]
## Rooms without a window: only the light changes.
const ROOMS := ["office", "speed_shop"]
## The garage's window, whose sky turns orange in the evening.
const WINDOW := Rect2i(149, 80, 41, 53)

## Roads painted later than the others, at full screen width.
const ROADS := ["sol_dragway", "old_malecon", "cane_road", "volcano_road", "karsk_proving", "refinery_row", "frozen_river", "rail_yard", "storm_drain", "long_tunnel"]

var _bad := 0


## The row where the plain asphalt at the bottom begins.
func _ground(img: Image) -> int:
	var y := img.get_height() - 8
	while y > img.get_height() / 2:
		var low := 1.0
		var high := 0.0
		for x in range(0, img.get_width(), 8):
			var v := img.get_pixel(x, y).get_luminance()
			low = minf(low, v)
			high = maxf(high, v)
		if high - low > 0.16:
			return y + 2
		y -= 1
	return int(img.get_height() * 0.72)


func _initialize() -> void:
	for p in PLACES:
		var base := _load("res://art/places/%s.png" % p)
		var got := {}
		for ph in PHASES:
			var src := "res://art_src/places/%s_%s.png" % [p, ph]
			if FileAccess.file_exists(src):
				got[ph] = _laid_over(_load(src), base, "%s_%s" % [p, ph])
		if p in ROOMS:
			got["morning"] = _graded(base, "room_morning")
			got["day"] = _graded(base, "room_day")
		elif not got.has("day"):
			print("  %s: nobody painted the day" % p)
			continue
		if p == "junkyard":
			got["evening"] = base  # it was painted at sunset
		if p == "garage":
			got["evening"] = _sunset_window(base)
		if not got.has("morning"):
			got["morning"] = _graded(got.day, "morning")
		if not got.has("evening") and not p in ROOMS:
			got["evening"] = _graded(got.day, "evening")
		for ph in got:
			_bad += int(got[ph].save_png("res://art/places/%s_%s.png" % [p, ph]) != OK)
	# The Undermarket, and the roads at night.
	if FileAccess.file_exists("res://art_src/places/under.png"):
		var img := _load("res://art_src/places/under.png")
		_bad += int(_cut(img, (img.get_height() - img.get_width() * 9 / 16) / 2).save_png("res://art/places/under.png") != OK)
	for v in ROADS:
		var path := "res://art_src/venues/%s.png" % v
		if not FileAccess.file_exists(path):
			print("  no ", v)
			continue
		var img := _load(path)
		var ground := _ground(img)
		DirAccess.make_dir_recursive_absolute("res://art/venues/%s" % v)
		_bad += int(_cut(img, roundi(ground - 0.72 * img.get_width() * 9.0 / 16.0)).save_png("res://art/venues/%s/backdrop.png" % v) != OK)
		print("  %-16s ground at %.3f" % [v, float(ground) / img.get_height()])
	print("import_day: %d failures" % _bad)
	quit(1 if _bad > 0 else 0)


func _load(path: String) -> Image:
	var img := Image.load_from_file(path)
	img.convert(Image.FORMAT_RGBA8)
	return img


## 480 × 270 from the picture's full width, starting "top" of its own pixels down.
func _cut(img: Image, top: int) -> Image:
	var tall := img.get_width() * 9 / 16
	var out := img.get_region(Rect2i(0, clampi(top, 0, maxi(0, img.get_height() - tall)), img.get_width(), mini(tall, img.get_height())))
	return PixelPipeline.sample(out, out.get_width() / 480.0).get_region(Rect2i(0, 0, 480, 270)) if out.get_width() >= 480 else out


## The painters had a taller canvas: the cut whose edges fall on the old picture's.
func _laid_over(img: Image, base: Image, name: String) -> Image:
	var want := _edges(base)
	var best := 0
	var most := -1.0
	var room := img.get_height() - img.get_width() * 9 / 16
	var top := 0
	while top <= room:
		var got := _edges(_cut(img, top))
		var sum := 0.0
		for i in want.size():
			sum += want[i] * got[i]
		if sum > most:
			most = sum
			best = top
		top += 3
	print("  %-18s from row %d of %d" % [name, best, room])
	return _cut(img, best)


func _edges(img: Image) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var mean := 0.0
	for y in range(24, 244, 2):
		for x in range(4, 476, 3):
			var v := img.get_pixel(x, y).get_luminance()
			var e := absf(img.get_pixel(x, y + 2).get_luminance() - v) + absf(img.get_pixel(x + 2, y).get_luminance() - v)
			out.append(e)
			mean += e
	mean /= out.size()
	var dev := 0.0
	for i in out.size():
		out[i] -= mean
		dev += out[i] * out[i]
	dev = sqrt(dev)
	for i in out.size():
		out[i] /= maxf(dev, 1e-6)
	return out


func _graded(img: Image, how: String) -> Image:
	var out := img.duplicate() as Image
	# shadows, highlights, how much, gain
	var g: Array = {"morning": [Color(0.34, 0.36, 0.52), Color(1.0, 0.93, 0.8), 0.42, 0.96], "evening": [Color(0.17, 0.1, 0.25), Color(1.0, 0.66, 0.36), 0.66, 0.84],
		"room_morning": [Color(0.16, 0.17, 0.25), Color(1.0, 0.95, 0.86), 0.2, 1.22], "room_day": [Color(0.2, 0.2, 0.22), Color(1.0, 1.0, 0.98), 0.16, 1.42]}[how]
	for y in out.get_height():
		for x in out.get_width():
			var c := out.get_pixel(x, y)
			var v := c.get_luminance()
			var to := Color(g[0]).lerp(g[1], smoothstep(0.05, 0.95, v))
			c = c.lerp(to, g[2])
			if how == "morning":  # mist
				c = c.lerp(Color(0.86, 0.84, 0.84), 0.12 * (1.0 - float(y) / out.get_height()))
			out.set_pixel(x, y, Color(minf(1.0, c.r * g[3]), minf(1.0, c.g * g[3]), minf(1.0, c.b * g[3])))
	return out


func _sunset_window(base: Image) -> Image:
	var out := base.duplicate() as Image
	for y in range(WINDOW.position.y, WINDOW.end.y):
		for x in range(WINDOW.position.x, WINDOW.end.x):
			var c := out.get_pixel(x, y)
			if c.b > c.r * 1.15 and c.v > 0.12:  # sky, not frames or the buildings
				var t := float(y - WINDOW.position.y) / WINDOW.size.y
				out.set_pixel(x, y, Color("8a4a7a").lerp(Color("ff9a4a"), t) * (0.75 + c.v * 0.6))
				out.set_pixel(x, y, Color(out.get_pixel(x, y), 1.0))
	for y in range(190, 270):  # its light on the floor
		for x in range(120, 330):
			var d := absf((x - 190.0) - (y - 190.0) * 0.7) / 46.0
			if d < 1.0:
				var c := out.get_pixel(x, y)
				out.set_pixel(x, y, Color(c.r + 0.16 * (1.0 - d), c.g + 0.07 * (1.0 - d), c.b, 1.0))
	return out
