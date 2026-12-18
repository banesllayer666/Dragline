class_name WinMarks
extends RefCounted
## The marks on a car's side that count its wins, as the player chose them on the STYLE page (Livery.mark...):
## the number ("12 WINS"), tally strokes in fives, or a small picture for every win, like the victory marks on a
## fighter plane: one of the game's own, or the player's own picture made small. Past what fits, one mark and the number.
## Everything here is pixels in the car's own space: CarView draws what shapes() gives.

const KINDS: PackedStringArray = ["none", "count", "tally", "logo"]
const SPOTS: PackedStringArray = ["door", "rear", "front", "window"]
## The game's pictures, 5 pixels square: "#" is the mark's colour, "o" black, "w" white.
const LOGOS := {
	"star": ["..#..", "##o##", ".###.", ".#o#.", "#...#"],
	"flag": ["#o#o#", "o#o#o", "#o#o#", "o#o#o", "o...."],
	"skull": [".###.", "#o#o#", "#####", ".#o#.", ".#.#."],
	"crown": ["#.#.#", "#####", "#o#o#", "#####", "....."],
	"bolt": ["..##.", ".##..", "#####", "..##.", ".##.."],
	"trophy": ["#####", "o###o", ".###.", "..#..", ".###."],
	"tyre": [".ooo.", "o###o", "o#o#o", "o###o", ".ooo."],
	"car": [".....", ".###.", "#####", "#o#o#", ".o.o."],
}
## What the player can choose: the game's pictures, then their own.
const LOGO_CHOICES: PackedStringArray = ["star", "flag", "skull", "crown", "bolt", "trophy", "tyre", "car", "custom"]
const ICON := 5
const PER_ROW := 8
const MAX_ICONS := 10
const MAX_TALLY := 20
## Your own picture: made this small (pixels, the longer side), and its saved size at most (base64 characters).
const CUSTOM_SIDE := 8
const MAX_B64 := 1400
## A picture file you choose: at most this big before it is made small.
const MAX_FILE_BYTES := 4 * 1024 * 1024
const MAX_FILE_SIDE := 4096
## Where the marks go when the car has no wheels to go by: their top left, as a share of the art's width and height.
const SPOT_AT := {"door": Vector2(0.53, 0.40), "rear": Vector2(0.12, 0.40), "front": Vector2(0.72, 0.40), "window": Vector2(0.37, 0.15)}
## Over a wheel arch there is room for one row only.
const NARROW: PackedStringArray = ["rear", "front"]
const C_EDGE := Color("141018")
const C_LIGHT := Color("f0f0f0")
const PNG_HEAD := [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]

static var _textures := {}


## The marks of `l` on a car whose art covers `rect`, with its wheels (Vector3 x, y, radius; rear first, as
## CarView.sprite_wheels) to keep them over the arches: [{"rect", "color"}] pixels, [{"tex", "rect"}] pictures and
## [{"text", "at" (its baseline), "size", "color", "w" (its width)}] writing, in the car's space. [] with no wins or no marks
## chosen.
static func shapes(l: Livery, rect: Rect2, wheels: Array = []) -> Array:
	var out: Array = []
	if l == null or l.wins <= 0 or l.mark == "none" or rect.size.x <= 0.0:
		return out
	var area := _area(l, rect, wheels)
	var rows := 1 if NARROW.has(l.mark_spot) or area.size.y < ICON * 2 else 2
	var per_row := clampi(floori((area.size.x + 1.0) / (ICON + 1)), 1, PER_ROW)
	var icons := l.wins if l.wins <= mini(MAX_ICONS, per_row * rows) else 1
	var tallies := mini(l.wins, mini(MAX_TALLY, maxi(1, floori((area.size.x + 1.0) / 9.0)) * 5))
	var text := ""
	var size := Vector2.ZERO
	match l.mark:
		"count":
			text = Lang.t("1 WIN" if l.wins == 1 else "%d WINS" % l.wins)
			size = Vector2(text.length() * 4, 5)
		"tally":
			size = Vector2(ceili(tallies / 5.0) * 9 - 1, 5)
			text = "%d" % l.wins if l.wins > tallies else ""
		_:
			size = Vector2(mini(icons, per_row) * (ICON + 1) - 1, ceili(icons / float(per_row)) * (ICON + 1) - 1)
			text = "x%d" % l.wins if icons < l.wins else ""
	if text != "" and l.mark != "count":
		size.x += 2 + text.length() * 4
	# In the middle of its place; over an arch it sits on the arch.
	var at := Vector2(area.get_center().x - size.x / 2.0, area.end.y - size.y if NARROW.has(l.mark_spot) else area.position.y)
	at = Vector2(clampf(at.x, rect.position.x + 1.0, rect.end.x - size.x - 1.0), clampf(at.y, rect.position.y + 1.0, rect.end.y - size.y - 1.0)).round()
	var fill := _fill(l)
	var pixels: Array = []
	match l.mark:
		"count":
			out.append({"text": text, "at": at + Vector2(0, 5), "size": 5, "color": fill, "w": size.x})
			return out
		"tally":
			_tally(pixels, tallies, at)
		_:
			for i in icons:
				_logo(pixels, out, l, at + Vector2((i % per_row) * (ICON + 1), (i / per_row) * (ICON + 1)))
	for p in pixels:  # light marks get a shadow under each pixel, so they read on any paint
		if p[1] == "#" and fill.get_luminance() > 0.5:
			out.push_front({"rect": Rect2(p[0] + Vector2.ONE, Vector2.ONE), "color": C_EDGE})
	for p in pixels:
		out.append({"rect": Rect2(p[0], Vector2.ONE), "color": fill if p[1] == "#" else (C_EDGE if p[1] == "o" else C_LIGHT)})
	if text != "":
		out.append({"text": text, "at": at + Vector2(size.x - text.length() * 4, 5), "size": 5, "color": fill, "w": text.length() * 4})
	return out


## `shapes` laid out the other way round inside the space they take, for a car that stands mirrored: once the car is
## turned they read as on a car facing right (the pictures get "flip": drawn mirrored about their own middle; writing
## is turned back where it is drawn, see CarView._write).
static func mirrored(shapes: Array) -> Array:
	var lo := INF
	var hi := -INF
	for m in shapes:
		var x0: float = m.rect.position.x if m.has("rect") else m.at.x
		var x1: float = m.rect.end.x if m.has("rect") else m.at.x + float(m.get("w", 0))
		lo = minf(lo, x0)
		hi = maxf(hi, x1)
	var out: Array = []
	for m in shapes:
		var n: Dictionary = m.duplicate()
		if m.has("rect"):
			n.rect = Rect2(Vector2(lo + hi - m.rect.end.x, m.rect.position.y), m.rect.size)
		else:
			n.at = Vector2(lo + hi - m.at.x - float(m.get("w", 0)), m.at.y)
		if m.has("tex"):
			n.flip = true
		out.append(n)
	return out


## Small capitals and figures, 3 by 5 pixels, for the marks in list pictures (where there is no font).
const GLYPHS := {
	"0": ["###", "#.#", "#.#", "#.#", "###"], "1": [".#.", "##.", ".#.", ".#.", "###"], "2": ["##.", "..#", ".#.", "#..", "###"],
	"3": ["##.", "..#", ".#.", "..#", "##."], "4": ["#.#", "#.#", "###", "..#", "..#"], "5": ["###", "#..", "##.", "..#", "##."],
	"6": [".##", "#..", "###", "#.#", "###"], "7": ["###", "..#", ".#.", ".#.", ".#."], "8": ["###", "#.#", "###", "#.#", "###"],
	"9": ["###", "#.#", "###", "..#", "##."], "A": [".#.", "#.#", "###", "#.#", "#.#"], "B": ["##.", "#.#", "##.", "#.#", "##."],
	"C": [".##", "#..", "#..", "#..", ".##"], "D": ["##.", "#.#", "#.#", "#.#", "##."], "E": ["###", "#..", "##.", "#..", "###"],
	"F": ["###", "#..", "##.", "#..", "#.."], "G": [".##", "#..", "#.#", "#.#", ".##"], "H": ["#.#", "#.#", "###", "#.#", "#.#"],
	"I": ["###", ".#.", ".#.", ".#.", "###"], "J": ["..#", "..#", "..#", "#.#", ".#."], "K": ["#.#", "#.#", "##.", "#.#", "#.#"],
	"L": ["#..", "#..", "#..", "#..", "###"], "M": ["#.#", "###", "###", "#.#", "#.#"], "N": ["##.", "#.#", "#.#", "#.#", "#.#"],
	"O": [".#.", "#.#", "#.#", "#.#", ".#."], "P": ["##.", "#.#", "##.", "#..", "#.."], "Q": [".#.", "#.#", "#.#", "##.", ".##"],
	"R": ["##.", "#.#", "##.", "#.#", "#.#"], "S": [".##", "#..", ".#.", "..#", "##."], "T": ["###", ".#.", ".#.", ".#.", ".#."],
	"U": ["#.#", "#.#", "#.#", "#.#", "###"], "V": ["#.#", "#.#", "#.#", "#.#", ".#."], "W": ["#.#", "#.#", "###", "###", "#.#"],
	"X": ["#.#", "#.#", ".#.", "#.#", "#.#"], "Y": ["#.#", "#.#", ".#.", ".#.", ".#."], "Z": ["###", "..#", ".#.", "#..", "###"],
}
## Letters with an accent are written without it.
const PLAIN := {"Á": "A", "À": "A", "Â": "A", "Ã": "A", "É": "E", "Ê": "E", "Í": "I", "Ó": "O", "Ô": "O", "Õ": "O", "Ú": "U", "Ç": "C"}


## `shapes` put on a picture whose pixel (0, 0) is `origin` in the car's space (list pictures: CarThumb), writing
## in GLYPHS with a dark edge under light letters.
static func paint(img: Image, shapes: Array, origin := Vector2.ZERO) -> void:
	for m in shapes:
		if m.has("tex"):
			var pic: Image = m.tex.get_image()
			if pic.is_compressed():
				pic.decompress()
			pic.convert(Image.FORMAT_RGBA8)
			pic.resize(int(m.rect.size.x), int(m.rect.size.y), Image.INTERPOLATE_NEAREST)
			var at := Vector2i((m.rect.position - origin).round())
			img.blend_rect(pic, Rect2i(Vector2i.ZERO, pic.get_size()), at)
		elif m.has("text"):
			var dots := text_pixels(m.text, m.at - origin - Vector2(0, 5))
			if m.color.get_luminance() > 0.5:
				for p in dots:
					_dot(img, p + Vector2i.ONE, C_EDGE)
			for p in dots:
				_dot(img, p, m.color)
		else:
			var r: Rect2 = m.rect
			for y in range(int(r.position.y - origin.y), int(r.end.y - origin.y)):
				for x in range(int(r.position.x - origin.x), int(r.end.x - origin.x)):
					_dot(img, Vector2i(x, y), m.color)


## The pixels of `text` in GLYPHS from its top left `at`, 4 pixels a letter.
static func text_pixels(text: String, at: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var x := 0
	for ch in text.to_upper():
		var rows: Array = GLYPHS.get(PLAIN.get(ch, ch), [])
		for y in rows.size():
			for k in 3:
				if rows[y][k] == "#":
					out.append(Vector2i(at.round()) + Vector2i(x + k, y))
		x += 4
	return out


static func _dot(img: Image, p: Vector2i, c: Color) -> void:
	if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
		img.set_pixelv(p, img.get_pixelv(p).blend(c) if img.get_pixelv(p).a > 0.0 else c)

## Where a block of marks may go at the chosen spot: over the rear or front arch (one row, as wide as the wheel), on
## the door between the wheels (behind the number when there is one), or on the side window.
static func _area(l: Livery, rect: Rect2, wheels: Array) -> Rect2:
	var spot: Vector2 = SPOT_AT.get(l.mark_spot, SPOT_AT.door)
	var at := rect.position + rect.size * spot
	if wheels.size() != 2:
		return Rect2(at, Vector2(rect.size.x * 0.28, rect.size.y * 0.3))
	var rear: Vector3 = wheels[0]
	var front: Vector3 = wheels[1]
	match l.mark_spot:
		"rear", "front":
			var w := rear if l.mark_spot == "rear" else front
			return Rect2(w.x - w.z - 2.0, w.y - w.z - 2.0 - ICON, w.z * 2.0 + 4.0, ICON)
		"window":
			return Rect2(rect.position.x + rect.size.x * 0.30, at.y, rect.size.x * 0.24, ICON * 2 + 1)
	var left := rear.x + rear.z + 2.0
	var width := maxf(ICON, front.x - front.z - 2.0 - left)
	if l.number >= 0:  # one row, over the number
		return Rect2(left, rect.position.y + rect.size.y * 0.345, width, ICON)
	return Rect2(left, at.y, width, ICON * 2 + 1)


## The marks' colour: the number's when it is light and stands out on the paint; else white, or black on a pale car.
static func _fill(l: Livery) -> Color:
	var c := l.colour("number_color")
	var body := l.colour("body").get_luminance()
	if c.get_luminance() > 0.5 and absf(c.get_luminance() - body) >= 0.3:
		return c
	return C_LIGHT if body < 0.75 else C_EDGE


## Strokes in fives, four up and one across, as [position, "#"] pixels.
static func _tally(pixels: Array, n: int, at: Vector2) -> void:
	for g in ceili(n / 5.0):
		var x0 := at.x + g * 9.0
		var in_group := mini(5, n - g * 5)
		for k in mini(4, in_group):
			for y in 5:
				pixels.append([Vector2(x0 + k * 2.0, at.y + y), "#"])
		if in_group == 5:
			for k in 8:
				pixels.append([Vector2(x0 - 1.0 + k, at.y + 4.0 - floorf(k * 0.5)), "#"])


static func _logo(pixels: Array, out: Array, l: Livery, at: Vector2) -> void:
	if l.mark_logo == "custom":
		var t := texture(l.mark_image)
		if t != null:
			out.append({"tex": t, "rect": Rect2(at, Vector2(ICON, ICON))})
			return
	var rows: Array = LOGOS.get(l.mark_logo, LOGOS.star)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != ".":
				pixels.append([at + Vector2(x, y), row[x]])


## The player's own picture from the save or the network as a texture, or null if there is none or it isn't usable.
## Drawn every frame: a picture seen before comes straight from the cache.
static func texture(b64: String) -> Texture2D:
	if _textures.has(b64):
		return _textures[b64]
	if b64 == "" or clean_image(b64) == "":
		return null
	if _textures.size() > 64:
		_textures.clear()
	var img := Image.new()
	if img.load_png_from_buffer(Marshalls.base64_to_raw(b64)) != OK:
		return null
	_textures[b64] = ImageTexture.create_from_image(img)
	return _textures[b64]


static var _base64: RegEx = null


## `b64` if it is a small PNG picture as the game makes them, else "". Checked before anything decodes it: it can come
## from another player.
static func clean_image(b64) -> String:
	if not (b64 is String) or b64 == "" or b64.length() > MAX_B64 or b64.length() % 4 != 0:
		return ""
	if _base64 == null:
		_base64 = RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	if _base64.search(b64) == null:
		return ""
	var raw := Marshalls.base64_to_raw(b64)
	if raw.size() < 33:
		return ""
	for i in PNG_HEAD.size():
		if raw[i] != PNG_HEAD[i]:
			return ""
	if raw.slice(12, 16).get_string_from_ascii() != "IHDR":
		return ""
	var w := (raw[16] << 24) | (raw[17] << 16) | (raw[18] << 8) | raw[19]  # big-endian
	var h := (raw[20] << 24) | (raw[21] << 16) | (raw[22] << 8) | raw[23]
	if w < 1 or h < 1 or w > CUSTOM_SIDE or h > CUSTOM_SIDE:
		return ""
	return b64


## A picture file made into a mark: {"b64"} or {"error"}. PNG, JPG or WebP.
static func from_file(path: String) -> Dictionary:
	var ext := path.get_extension().to_lower()
	if not ext in ["png", "jpg", "jpeg", "webp"]:
		return {"error": "Choose a PNG, JPG or WebP picture"}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"error": "That file can't be read"}
	var size := f.get_length()
	if size <= 0 or size > MAX_FILE_BYTES:
		return {"error": "That picture is too big: 4 MB at most"}
	var img := Image.new()
	var bytes := f.get_buffer(size)
	var magic := {"png": PackedByteArray(PNG_HEAD), "jpg": PackedByteArray([0xFF, 0xD8, 0xFF]), "jpeg": PackedByteArray([0xFF, 0xD8, 0xFF]), "webp": "RIFF".to_ascii_buffer()}[ext] as PackedByteArray
	if bytes.size() < 16 or bytes.slice(0, magic.size()) != magic:
		return {"error": "That file can't be read"}  # not what its name says: never handed to a decoder
	var ok := img.load_png_from_buffer(bytes) if ext == "png" else (img.load_webp_from_buffer(bytes) if ext == "webp" else img.load_jpg_from_buffer(bytes))
	if ok != OK:
		return {"error": "That file can't be read"}
	return from_image(img)


## Any picture made small for the side of a car: {"b64"} or {"error"}.
static func from_image(img: Image) -> Dictionary:
	if img == null or img.is_empty() or img.get_width() > MAX_FILE_SIDE or img.get_height() > MAX_FILE_SIDE:
		return {"error": "That picture is too big: 4096 pixels a side at most"}
	var small := img.duplicate() as Image
	if small.is_compressed():
		small.decompress()
	small.convert(Image.FORMAT_RGBA8)
	var s := float(CUSTOM_SIDE) / maxf(small.get_width(), small.get_height())
	small.resize(maxi(1, roundi(small.get_width() * s)), maxi(1, roundi(small.get_height() * s)), Image.INTERPOLATE_BILINEAR)
	var b64 := Marshalls.raw_to_base64(small.save_png_to_buffer())
	if clean_image(b64) == "":
		return {"error": "That picture can't be used"}
	return {"b64": b64}
