class_name PixelPipeline
extends RefCounted
## Turns a generated picture (Gemini) into clean pixel art: estimates the (possibly fractional) pixel
## pitch, samples each art pixel at its block centre, removes the background, snaps colours to the
## master palette, and slices the paint-zone key colours into shaded masks. Pure Image in, Image
## out — testable headless.

## The 24 livery paints plus 24 fixed detail shades (outlines, glass, lights, tyres, UI).
const DETAIL_SHADES: PackedStringArray = ["000000", "ffffff", "1e1e22", "3a3a3a", "4a4a52", "808088", "d0d0d8",
	"9cd3f0", "5f8aa8", "26323e", "e8f6ff", "ffb020", "3cff6a", "ff3030", "fff3c0", "ff4040", "c0392b", "f4efe1",
	"1c1c24", "3a2a1a", "704830", "2a4a2a", "1b1f3a", "f2d0b0"]
static var MASTER_PALETTE: PackedColorArray = _master()
## Colours closer than this (squared RGB distance) count as the same when reading the grid (noise).
const DETECT_SAME := 0.04
## The same, for the background flood.
const BG_SAME := 0.02
const MIN_PITCH := 1.0
const MAX_PITCH := 32.0
const PITCH_STEP := 0.05
## Largest mean run error a pitch may leave and still count as the grid.
const PITCH_FIT := 0.08
## A picture this big that shows no pixel grid is refused rather than imported as junk.
const MIN_GRIDLESS_SIZE := 300
## About how many lines each way are read to find the grid.
const RUN_LINES := 300
## Paint-zone key hues (0..1): body magenta, stripe cyan, roof yellow — any shade of them.
const KEYS := {"body": Color(1, 0, 1), "stripe": Color(0, 1, 1), "roof": Color(1, 1, 0)}
const KEY_HUE_TOLERANCE := 0.035
const KEY_MIN_SAT := 0.55
const KEY_MIN_VALUE := 0.3


static func _master() -> PackedColorArray:
	var out := PackedColorArray()
	for h in Livery.PALETTE:
		out.append(Color(h))
	for h in DETAIL_SHADES:
		out.append(Color(h))
	return out


static func _dist2(a: Color, b: Color) -> float:
	return (a.r - b.r) * (a.r - b.r) + (a.g - b.g) * (a.g - b.g) + (a.b - b.b) * (a.b - b.b)


static func _same(a: Color, b: Color, tol := DETECT_SAME) -> bool:
	if (a.a < 0.5) != (b.a < 0.5):
		return false
	return _dist2(a, b) < tol


# --- pixel grid ------------------------------------------------------------------

## Lengths of same-colour runs (≥ 3 long, not touching the picture's edge) along rows and columns,
## and where the colour changes (for the grid phase).
static func _runs(img: Image) -> Dictionary:
	var runs: Array[int] = []
	var segments := 0
	var cx: Array[int] = []
	var cy: Array[int] = []
	var w := img.get_width()
	var h := img.get_height()
	# Neighbouring lines of a big picture say the same thing: reading some of them is enough.
	var step := maxi(1, mini(w, h) / RUN_LINES)
	for y in range(0, h, step):
		var start := 0
		for x in range(1, w + 1):
			if x == w or not _same(img.get_pixel(x - 1, y), img.get_pixel(x, y)):
				if x < w:
					cx.append(x)
				if start > 0 and x < w:
					segments += 1
					if x - start >= 3:
						runs.append(x - start)
				start = x
	for x in range(0, w, step):
		var start := 0
		for y in range(1, h + 1):
			if y == h or not _same(img.get_pixel(x, y - 1), img.get_pixel(x, y)):
				if y < h:
					cy.append(y)
				if start > 0 and y < h:
					segments += 1
					if y - start >= 3:
						runs.append(y - start)
				start = y
	return {"runs": runs, "segments": segments, "cx": cx, "cy": cy}


## Mean distance of run/p from a whole number (runs shorter than half a pixel count as misses).
static func _pitch_error(runs: Array[int], p: float) -> float:
	var err := 0.0
	for r in runs:
		var q := r / p
		err += 0.5 if q < 0.5 else absf(q - roundf(q))
	return err / runs.size()


## Size of one art pixel in picture pixels (may be fractional, e.g. 9.3), or 0 when there is no
## readable grid. The largest pitch that explains the runs about as well as the best one wins, so a
## ×4 picture isn't read as ×2 or ×1.
static func estimate_pitch(img: Image) -> float:
	var info := _runs(img)
	var runs: Array[int] = info.runs
	# A real pixel picture is mostly long runs of one colour; noise and photos are not.
	if runs.size() < 4 or runs.size() < 0.5 * info.segments:
		return 0.0
	var errs := {}
	var best := INF
	var p := MIN_PITCH
	while p <= MAX_PITCH + 1e-6:
		var e := _pitch_error(runs, p)
		errs[p] = e
		best = minf(best, e)
		p += PITCH_STEP
	if best > 0.15:
		return 0.0
	# Every divisor of the true pitch fits too (p = 1 always does), so take the largest pitch that
	# fits well; fractional pitches (×9.3) leave a little error on every run.
	var ps: Array = errs.keys()
	var chosen := MIN_PITCH
	for i in ps.size():
		var e: float = errs[ps[i]]
		var local_min: bool = (i == 0 or e <= errs[ps[i - 1]]) and (i == ps.size() - 1 or e <= errs[ps[i + 1]])
		if local_min and e <= maxf(best + 0.03, PITCH_FIT) and ps[i] > chosen:
			chosen = ps[i]
	return snappedf(chosen, PITCH_STEP)


## Integer pixel scale (1 = true pixels or no grid found).
static func detect_scale(img: Image) -> int:
	return maxi(1, roundi(estimate_pitch(img)))


## Where the grid lines fall along an axis: circular mean of the colour-change positions.
static func _phase(changes: Array[int], p: float) -> float:
	if changes.is_empty() or p <= 1.0:
		return 0.0
	var s := 0.0
	var c := 0.0
	for x in changes:
		var a := TAU * fposmod(x, p) / p
		s += sin(a)
		c += cos(a)
	return fposmod(atan2(s, c) / TAU * p, p)


## One art pixel per grid cell, read at the cell's centre (away from blurred edges).
static func sample(img: Image, p: float, phase_x := 0.0, phase_y := 0.0) -> Image:
	var w := int((img.get_width() - phase_x) / p)
	var h := int((img.get_height() - phase_y) / p)
	var out := Image.create(maxi(1, w), maxi(1, h), false, Image.FORMAT_RGBA8)
	for j in h:
		for i in w:
			var x := clampi(int(phase_x + (i + 0.5) * p), 0, img.get_width() - 1)
			var y := clampi(int(phase_y + (j + 0.5) * p), 0, img.get_height() - 1)
			out.set_pixel(i, j, img.get_pixel(x, y))
	return out


## Integer-scale block downscale (kept for callers that know the exact scale).
static func downscale(img: Image, scale: int, ox := 0, oy := 0) -> Image:
	return sample(img, float(scale), float(ox), float(oy))


## Picture → one pixel per art pixel. `scale` > 0 forces the pitch; returns null when the picture
## shows no grid and is too big to be true pixels.
static func to_pixels(img: Image, scale := 0.0) -> Image:
	var p := scale if scale > 0.0 else estimate_pitch(img)
	if p < 1.5:
		if maxi(img.get_width(), img.get_height()) >= MIN_GRIDLESS_SIZE:
			return null
		return img.duplicate() as Image
	var r := _runs(img)
	return sample(img, p, _phase(r.cx, p), _phase(r.cy, p))


# --- background ---------------------------------------------------------------------

static func _near_white(c: Color) -> bool:
	return c.v > 0.82 and c.s < 0.12


## Clears the background: flooded from the corners over pixels like the corner, like their
## neighbour (soft gradients) or near-white; then light fringe pixels on the sprite's edge.
static func remove_background(img: Image) -> Image:
	var out := img.duplicate() as Image
	var w := out.get_width()
	var h := out.get_height()
	var bg := out.get_pixel(0, 0)
	var seen := PackedByteArray()
	seen.resize(w * h)
	var stack: Array[Vector3i] = []
	for corner in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]:
		stack.append(Vector3i(corner.x, corner.y, -1))
	var cleared := PackedByteArray()
	cleared.resize(w * h)
	while not stack.is_empty():
		var s: Vector3i = stack.pop_back()
		if s.x < 0 or s.y < 0 or s.x >= w or s.y >= h or seen[s.y * w + s.x] == 1:
			continue
		var c := img.get_pixel(s.x, s.y)
		var from_ok := s.z >= 0 and _same(c, img.get_pixel(s.z % w, s.z / w), BG_SAME)
		if not (_same(c, bg, BG_SAME) or _near_white(c) or from_ok):
			continue
		seen[s.y * w + s.x] = 1
		cleared[s.y * w + s.x] = 1
		out.set_pixel(s.x, s.y, Color(0, 0, 0, 0))
		var me := s.y * w + s.x
		stack.append_array([Vector3i(s.x - 1, s.y, me), Vector3i(s.x + 1, s.y, me), Vector3i(s.x, s.y - 1, me),
			Vector3i(s.x, s.y + 1, me)])
	for pass_i in 2:
		var drop: Array[Vector2i] = []
		for y in h:
			for x in w:
				var c := out.get_pixel(x, y)
				if c.a < 0.5 or not (c.v > 0.78 and c.s < 0.15):
					continue
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = Vector2i(x, y) + d
					if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or out.get_pixelv(q).a < 0.5:
						drop.append(Vector2i(x, y))
						break
		for q in drop:
			out.set_pixelv(q, Color(0, 0, 0, 0))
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
				var d := _dist2(c, p)
				if d < best_d:
					best_d = d
					best = p
			out.set_pixel(x, y, Color(best.r, best.g, best.b, 1.0))
	return out


## The whole cleanup for a picture without paint keys: grid → pixels → background → palette.
static func clean(img: Image) -> Image:
	var px := to_pixels(img)
	if px == null:
		px = img.duplicate() as Image
	return quantize(remove_background(px))


# --- paint zones and layers ------------------------------------------------------------

## "body"/"stripe"/"roof" when `c` is a shade of that zone's key hue, else "".
static func key_zone(c: Color) -> String:
	if c.a < 0.5 or c.s < KEY_MIN_SAT or c.v < KEY_MIN_VALUE:
		return ""
	for k in KEYS:
		var hue: float = (KEYS[k] as Color).h
		var dh := absf(c.h - hue)
		if minf(dh, 1.0 - dh) <= KEY_HUE_TOLERANCE:
			return k
	return ""


## Paint-zone pixels → grey masks (their brightness keeps the shading when tinted); everything
## else → the detail layer (palette colours). `img` is one pixel per art pixel, background removed.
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
			var zone := key_zone(c)
			if zone != "":
				masks[zone].set_pixel(x, y, Color(c.v, c.v, c.v, 1.0))
			else:
				detail.set_pixel(x, y, c)
	var out := {"detail": quantize(detail)}
	for k in KEYS:
		out[k] = masks[k]
	return out


## Crops every layer to the car (the union of what's drawn in any layer).
static func crop_layers(layers: Dictionary) -> Dictionary:
	var used := Rect2i()
	for k in layers:
		var r: Rect2i = (layers[k] as Image).get_used_rect()
		if r.size == Vector2i.ZERO:
			continue
		used = r if used.size == Vector2i.ZERO else used.merge(r)
	if used.size == Vector2i.ZERO:
		return layers
	var out := {}
	for k in layers:
		out[k] = (layers[k] as Image).get_region(used)
	return out


## A generated car picture → {"detail", "body", "stripe", "roof"} pixel layers cropped to the car,
## or {} when the picture shows no pixel grid (pass `scale` to force one).
static func import_car(img: Image, scale := 0.0) -> Dictionary:
	var px := to_pixels(img, scale)
	if px == null:
		return {}
	return crop_layers(slice_layers(remove_background(px)))


## Reads a picture and writes its layers as PNGs into `out_dir`.
static func import_to_dir(in_path: String, out_dir: String, scale := 0.0) -> Error:
	var img := Image.load_from_file(in_path) if FileAccess.file_exists(in_path) else null
	if img == null:
		return ERR_FILE_NOT_FOUND
	img.convert(Image.FORMAT_RGBA8)
	var layers := import_car(img, scale)
	if layers.is_empty():
		return ERR_INVALID_DATA
	var err := DirAccess.make_dir_recursive_absolute(out_dir)
	if err != OK and not DirAccess.dir_exists_absolute(out_dir):
		return err
	for name in layers:
		err = layers[name].save_png(out_dir.path_join(name + ".png"))
		if err != OK:
			return err
	return OK


## Backdrops are this many art pixels wide (480×270 screen at 1.5×).
const BACKDROP_W := 320


## A venue picture → one pixel per art pixel. Night skies with dither and glow defeat grid
## detection, so without `scale` the picture is read as BACKDROP_W art pixels across.
static func import_backdrop(img: Image, scale := 0.0) -> Image:
	if scale > 0.0:
		return to_pixels(img, scale)
	return sample(img, img.get_width() / float(BACKDROP_W))


## Reads a venue picture and writes `backdrop.png` into `out_dir`.
static func import_backdrop_to_dir(in_path: String, out_dir: String, scale := 0.0) -> Error:
	var img := Image.load_from_file(in_path) if FileAccess.file_exists(in_path) else null
	if img == null:
		return ERR_FILE_NOT_FOUND
	img.convert(Image.FORMAT_RGBA8)
	var px := import_backdrop(img, scale)
	if px == null:
		return ERR_INVALID_DATA
	var err := DirAccess.make_dir_recursive_absolute(out_dir)
	if err != OK and not DirAccess.dir_exists_absolute(out_dir):
		return err
	return px.save_png(out_dir.path_join("backdrop.png"))


## White areas this big inside a picture are gaps you see through (between spokes and bars), not paint.
const SHEET_HOLE_MIN := 7


## A sheet of separate pictures on a white background, `cols` × `rows` → one cropped pixel picture per cell,
## row by row (an empty cell gives an empty image), or [] when the sheet shows no pixel grid. Colours stay as
## drawn (portraits and bare metal suffer on the car palette). `holes`: also clear white gaps inside the pictures.
static func import_sheet(img: Image, cols := 4, rows := 2, scale := 0.0, holes := false) -> Array[Image]:
	var out: Array[Image] = []
	var px := to_pixels(img, scale)
	if px == null:
		return out
	_clear_white(px, holes)
	for row in rows:
		for col in cols:
			var x0 := px.get_width() * col / cols
			var y0 := px.get_height() * row / rows
			var cell := px.get_region(Rect2i(x0, y0, px.get_width() * (col + 1) / cols - x0, px.get_height() * (row + 1) / rows - y0))
			var used := cell.get_used_rect()
			out.append(cell.get_region(used) if used.size != Vector2i.ZERO else Image.new())
	return out


## Clears the white that touches the picture's edge, and with `holes` every other white area of some size.
## Colours are evened out a little (compression noise).
static func _clear_white(px: Image, holes: bool) -> void:
	var w := px.get_width()
	var h := px.get_height()
	var seen := {}
	for y in h:
		for x in w:
			var at := Vector2i(x, y)
			if seen.has(at):
				continue
			var c := px.get_pixelv(at)
			if not _paper(c):
				px.set_pixelv(at, Color(snappedf(c.r, 1.0 / 31.0), snappedf(c.g, 1.0 / 31.0), snappedf(c.b, 1.0 / 31.0)))
				continue
			var area: Array[Vector2i] = [at]
			seen[at] = true
			var edge := false
			var k := 0
			while k < area.size():
				var q := area[k]
				k += 1
				edge = edge or q.x == 0 or q.y == 0 or q.x == w - 1 or q.y == h - 1
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n: Vector2i = q + d
					if n.x >= 0 and n.y >= 0 and n.x < w and n.y < h and not seen.has(n) and _paper(px.get_pixelv(n)):
						seen[n] = true
						area.append(n)
			if edge or (holes and area.size() >= SHEET_HOLE_MIN):
				for q in area:
					px.set_pixelv(q, Color(0, 0, 0, 0))


static func _paper(c: Color) -> bool:
	return c.a > 0.5 and c.v > 0.965 and c.s < 0.03


## The picture with its colours multiplied by `c` (outlines stay dark): another finish of the same thing.
static func tinted(img: Image, c: Color) -> Image:
	var out := img.duplicate() as Image
	for y in out.get_height():
		for x in out.get_width():
			var p := out.get_pixel(x, y)
			if p.a > 0.5:
				out.set_pixel(x, y, Color(p.r * c.r, p.g * c.g, p.b * c.b, p.a))
	return out
