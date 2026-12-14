class_name PixelPipeline
extends RefCounted
## Turns a generated picture (Gemini) into clean pixel art: finds the pixel grid, shrinks each block
## to one pixel, removes the flat background, snaps colours to the master palette, and slices the
## paint-zone key colours into masks. Pure Image in, Image out — testable headless.

## The 24 livery paints plus 24 fixed detail shades (outlines, glass, lights, tyres, UI).
const DETAIL_SHADES: PackedStringArray = ["000000", "ffffff", "1e1e22", "3a3a3a", "4a4a52", "808088", "d0d0d8",
	"9cd3f0", "5f8aa8", "26323e", "e8f6ff", "ffb020", "3cff6a", "ff3030", "fff3c0", "ff4040", "c0392b", "f4efe1",
	"1c1c24", "3a2a1a", "704830", "2a4a2a", "1b1f3a", "f2d0b0"]
static var MASTER_PALETTE: PackedColorArray = _master()
## Colours closer than this (squared RGB distance) count as the same (generation noise).
const SAME_COLOUR := 0.01
const MAX_SCALE := 16
## Paint-zone key colours Gemini is asked to use: body, stripe, roof.
const KEYS := {"body": Color(1, 0, 1), "stripe": Color(0, 1, 1), "roof": Color(1, 1, 0)}
const KEY_TOLERANCE := 0.06


static func _master() -> PackedColorArray:
	var out := PackedColorArray()
	for h in Livery.PALETTE:
		out.append(Color(h))
	for h in DETAIL_SHADES:
		out.append(Color(h))
	return out


static func _same(a: Color, b: Color) -> bool:
	if (a.a < 0.5) != (b.a < 0.5):
		return false
	var dr := a.r - b.r
	var dg := a.g - b.g
	var db := a.b - b.b
	return dr * dr + dg * dg + db * db < SAME_COLOUR


## Positions along one axis where the colour changes (x for rows, y for columns).
static func _changes(img: Image, horizontal: bool) -> Array[int]:
	var out: Array[int] = []
	var w := img.get_width()
	var h := img.get_height()
	if horizontal:
		for y in h:
			for x in range(1, w):
				if not _same(img.get_pixel(x - 1, y), img.get_pixel(x, y)):
					out.append(x)
	else:
		for x in w:
			for y in range(1, h):
				if not _same(img.get_pixel(x, y - 1), img.get_pixel(x, y)):
					out.append(y)
	return out


## Best offset for `scale` and how many changes fall on that grid (0..1).
static func _fit(changes: Array[int], scale: int) -> Vector2:
	if changes.is_empty():
		return Vector2(0, 1.0)
	var counts := []
	counts.resize(scale)
	counts.fill(0)
	for c in changes:
		counts[c % scale] += 1
	var best := 0
	for o in scale:
		if counts[o] > counts[best]:
			best = o
	return Vector2(best, float(counts[best]) / changes.size())


## Size of the picture's pixel blocks (1 = already true pixels).
static func detect_scale(img: Image) -> int:
	return _grid(img).x


## [scale, offset x, offset y]
static func _grid(img: Image) -> Vector3i:
	var hx := _changes(img, true)
	var vy := _changes(img, false)
	for s in range(MAX_SCALE, 1, -1):
		var fx := _fit(hx, s)
		var fy := _fit(vy, s)
		if fx.y >= 0.9 and fy.y >= 0.9:
			return Vector3i(s, int(fx.x), int(fy.x))
	return Vector3i(1, 0, 0)


## One pixel per block: the block's most common colour (noise loses the vote).
static func downscale(img: Image, scale: int, ox := 0, oy := 0) -> Image:
	var w := (img.get_width() - ox) / scale
	var h := (img.get_height() - oy) / scale
	var out := Image.create(maxi(1, w), maxi(1, h), false, Image.FORMAT_RGBA8)
	for by in h:
		for bx in w:
			var votes := {}
			var best := Color.TRANSPARENT
			var best_n := 0
			for dy in scale:
				for dx in scale:
					var c := img.get_pixel(ox + bx * scale + dx, oy + by * scale + dy)
					var key := c.to_rgba32()
					votes[key] = votes.get(key, 0) + 1
					if votes[key] > best_n:
						best_n = votes[key]
						best = c
			out.set_pixel(bx, by, best)
	return out


## Makes the flat background (whatever touches the corners) transparent.
static func remove_background(img: Image) -> Image:
	var out := img.duplicate() as Image
	var w := out.get_width()
	var h := out.get_height()
	var bg := out.get_pixel(0, 0)
	var seen := {}
	var stack: Array[Vector2i] = [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h or seen.has(p):
			continue
		seen[p] = true
		if not _same(out.get_pixelv(p), bg):
			continue
		out.set_pixelv(p, Color(0, 0, 0, 0))
		stack.append_array([p + Vector2i.LEFT, p + Vector2i.RIGHT, p + Vector2i.UP, p + Vector2i.DOWN])
	return out


## Every visible pixel becomes its nearest palette colour; alpha becomes 0 or 1.
static func quantize(img: Image, palette: PackedColorArray = MASTER_PALETTE) -> Image:
	var out := img.duplicate() as Image
	for y in out.get_height():
		for x in out.get_width():
			var c := out.get_pixel(x, y)
			if c.a < 0.5:
				out.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var best := palette[0]
			var best_d := INF
			for p in palette:
				var d := (c.r - p.r) * (c.r - p.r) + (c.g - p.g) * (c.g - p.g) + (c.b - p.b) * (c.b - p.b)
				if d < best_d:
					best_d = d
					best = p
			out.set_pixel(x, y, Color(best.r, best.g, best.b, 1.0))
	return out


## The whole cleanup for a picture without paint keys: grid → pixels → background → palette.
static func clean(img: Image) -> Image:
	var g := _grid(img)
	return quantize(remove_background(downscale(img, g.x, g.y, g.z)))


## Paint-zone keys → white masks; everything else → the detail layer (palette colours).
## `img` is already one pixel per pixel with its background removed.
static func slice_layers(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var detail := Image.create(w, h, false, Image.FORMAT_RGBA8)
	detail.fill(Color(0, 0, 0, 0))
	var masks := {}
	for k in KEYS:
		masks[k] = Image.create(w, h, false, Image.FORMAT_RGBA8)
		masks[k].fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var zone := ""
			for k in KEYS:
				var key: Color = KEYS[k]
				if absf(c.r - key.r) < KEY_TOLERANCE * 3 and absf(c.g - key.g) < KEY_TOLERANCE * 3 and absf(c.b - key.b) < KEY_TOLERANCE * 3:
					zone = k
			if zone != "":
				masks[zone].set_pixel(x, y, Color.WHITE)
			else:
				detail.set_pixel(x, y, c)
	var out := {"detail": quantize(detail)}
	for k in KEYS:
		out[k] = masks[k]
	return out


## A generated car picture → {"detail", "body", "stripe", "roof"} pixel layers.
static func import_car(img: Image) -> Dictionary:
	var g := _grid(img)
	return slice_layers(remove_background(downscale(img, g.x, g.y, g.z)))


## Reads a picture and writes its layers as PNGs into `out_dir`.
static func import_to_dir(in_path: String, out_dir: String) -> Error:
	var img := Image.load_from_file(in_path) if FileAccess.file_exists(in_path) else null
	if img == null:
		return ERR_FILE_NOT_FOUND
	img.convert(Image.FORMAT_RGBA8)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var layers := import_car(img)
	for name in layers:
		var err: Error = layers[name].save_png(out_dir.path_join(name + ".png"))
		if err != OK:
			return err
	return OK
