class_name CarThumb
extends RefCounted
## A still picture of a car in its paint, for buttons and lists: the model's art layers flattened with a
## livery's body, stripe and roof colours, its own wheels cut out (ArtLibrary.car_layers_open) and standing on the same
## painted wheels as everywhere else (WheelArt: its tyre, the livery's rim in its colour), with its win marks (WinMarks), one
## picture pixel to an art pixel. (The number, wings and the other STYLE options aren't on it.)

## The wheels at list size, pixel by pixel (draw_wheel): tyre, its outline, the caliper, and each rim style as
## [spokes, pattern]: "spokes" and "twin" (pairs), "slots" cut in a face, "mesh", "wire", "steel", "dish", "aero".
const C_TYRE := Color("1d1d22")
const C_TYRE_EDGE := Color("0b0b0e")
const C_CALIPER := Color("c8302a")
## Half a spoke's width, in pixels round the wheel, at the hub; it widens towards the rim as cast spokes do.
const SPOKE_HALF := 0.65
const RIMS := {
	"five_spoke": [5, "spokes"], "six_spoke": [6, "spokes"], "ten_spoke": [10, "spokes"], "twin_five": [5, "twin"],
	"y_spoke": [5, "spokes"], "drag_star": [5, "spokes"], "blade": [5, "spokes"], "turbine": [8, "spokes"],
	"slot_mag": [5, "slots"], "off_road": [6, "slots"], "mesh": [0, "mesh"], "wire": [0, "wire"], "steel": [0, "steel"],
	"dish": [0, "dish"], "deep_dish": [0, "dish"], "aero": [0, "aero"],
}

static var _cache := {}


static func clear_cache() -> void:
	_cache.clear()


## The picture, or null for a model without art. `livery` null = factory paint for that model; `tyre` and `wheel`
## the parts fitted in those slots ("" = its own), which show as they do on the strip (WheelArt.look).
static func texture(model_id: String, livery: Livery = null, tyre := "", wheel := "") -> Texture2D:
	var l := livery if livery != null else factory_paint(model_id)
	var key := "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [model_id, l.body, l.stripe_color, l.roof, l.wheel_style, l.rim_color, tyre, wheel, _marks_key(l)]
	if not _cache.has(key):
		var img := image(model_id, l, true, tyre, wheel)
		_cache[key] = ImageTexture.create_from_image(img) if img != null else null
	return _cache[key]


## A steady showroom colour per model, so the list isn't all one red.
static func factory_paint(model_id: String) -> Livery:
	return Livery.factory(("factory " + model_id).hash(), model_id)


## `wheels` false: the picture as drawn, on its own wheels (CarShape measures the body from it).
static func image(model_id: String, l: Livery, wheels := true, tyre := "", wheel := "") -> Image:
	var layers := ArtLibrary.car_layers_open(model_id) if wheels else ArtLibrary.car_layers(model_id)
	if not layers.has("detail"):
		return null
	var detail := _pixels(layers.detail)
	var out := Image.create(detail.get_width(), detail.get_height(), false, Image.FORMAT_RGBA8)
	var zones := {"body": l.colour("body"), "stripe": l.colour("stripe_color"), "roof": l.colour("roof")}
	for z in zones:
		if not layers.has(z):
			continue
		var mask := _pixels(layers[z])
		var paint: Color = zones[z]
		for y in mask.get_height():
			for x in mask.get_width():
				var c := mask.get_pixel(x, y)
				if c.a > 0.5:
					out.set_pixel(x, y, Color(c.r * paint.r, c.g * paint.g, c.b * paint.b))
	out.blend_rect(detail, Rect2i(Vector2i.ZERO, detail.get_size()), Vector2i.ZERO)
	if wheels:
		var looks := WheelArt.look(model_id, tyre, wheel, l.wheel_style, l.colour("rim_color"))
		var at := WheelArt.fitted(ArtLibrary.car_anchors(model_id).get("wheels", []), looks)
		for i in at.size():
			draw_wheel(out, Vector2(at[i].x, at[i].y), at[i].z, looks[i].style, looks[i].tyre, looks[i].colour, looks[i].bolts)
		WinMarks.paint(out, WinMarks.shapes(l, Rect2(Vector2.ZERO, Vector2(out.get_size())), at))
	return out


## The parts in the tyre and wheel slots of a saved car (CarSave dictionary): [tyre, wheel], "" where none.
static func fit_of(d: Dictionary) -> Array:
	var parts: Dictionary = d.get("parts", {}) if d.get("parts") is Dictionary else {}
	return [str(parts.get("tyres", "")), str(parts.get("wheels", ""))]


## A wheel (as CarView draws it: tyre, rim of `style` in its colour, brake) put on `img` round `c` with radius `r` in
## picture pixels, drawn the way pixel art is at that size: a black tyre with a darker outline, a light rim lip, the
## rim's pattern in clear single pixels (RIMS), a dark hub and the red caliper. Nothing blurred or blended.
static func draw_wheel(img: Image, c: Vector2, r: float, style: String, tyre: String, rim: Color, bolts := false) -> void:
	var t: Dictionary = WheelArt.TYRES.get(tyre, WheelArt.TYRES.street)
	var rim_r: float = maxf(2.0, r * float(t.rim))
	var look: Array = RIMS.get(style, RIMS.five_spoke)
	for y in range(maxi(0, floori(c.y - r - 1.0)), mini(img.get_height(), ceili(c.y + r + 1.0))):
		for x in range(maxi(0, floori(c.x - r - 1.0)), mini(img.get_width(), ceili(c.x + r + 1.0))):
			var p := Vector2(x + 0.5, y + 0.5) - c
			var d := p.length()
			if d > r + 0.3:
				continue
			var col: Color
			if d > r - 1.0:
				col = C_TYRE_EDGE
			elif d > rim_r:
				col = _tyre_pixel(t.mark, p, (d - rim_r) / maxf(r - 1.0 - rim_r, 0.5), x + y)
			else:
				col = _rim_pixel(look, p, d, rim_r, rim, bolts, x + y)
			img.set_pixel(x, y, col)
	# The caliper behind the spokes, at the back of the disc.
	var cal := Vector2i((c + Vector2(rim_r * 0.6, 0.0)).floor())
	for k in (2 if rim_r >= 4.0 else 1):
		var q := cal + Vector2i(0, k - 1 if rim_r >= 4.0 else 0)
		if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
			img.set_pixelv(q, C_CALIPER)


## What is on the side wall `t` of the way from rim to tread: a white wall band, or the letters as a dotted arc twice round.
static func _tyre_pixel(mark: String, p: Vector2, t: float, parity: int) -> Color:
	if mark == "band" and t > 0.15 and t < 0.6:
		return Color("ece8dc")
	if mark in ["letters", "yellow", "ghost"] and t > 0.25 and t < 0.75 and parity % 2 == 0:
		var a := fposmod(p.angle(), PI)  # the word, twice round
		if a > 0.5 and a < 1.3:
			return {"letters": Color("d8d6d0"), "yellow": Color("f0c030"), "ghost": Color("b070ff")}[mark]
	return C_TYRE


## A pixel of the rim's face at `p` (distance `d` from the middle): the lip, the hub, and between them the pattern.
static func _rim_pixel(look: Array, p: Vector2, d: float, rim_r: float, rim: Color, bolts: bool, parity: int) -> Color:
	var face := rim
	var dark := Color("17181d")
	if d > rim_r - 1.0:
		if bolts:
			return Color("f0f2f6") if parity % 2 == 0 else Color("3a3c44")
		return rim.lightened(0.3)
	if d < 1.1:
		return rim.darkened(0.45)
	var n: int = look[0]
	var q := d / rim_r
	var gap := 0.0  # how far round, in pixels, from the middle of the nearest spoke
	if n > 0:
		var step := TAU / n
		var rel := fposmod(p.angle() + PI / 2.0, step)
		gap = minf(rel, step - rel) * d
	match look[1]:
		"spokes":
			return face if gap < SPOKE_HALF + d * 0.12 else dark
		"twin":
			return face if absf(gap - 0.9) < 0.6 else dark
		"slots":
			return dark if gap < 0.7 and q > 0.35 and q < 0.85 else face
		"mesh":
			return face if (int(floor(p.x + 64.0)) + int(floor(p.y + 64.0))) % 2 == 0 else face.darkened(0.45)
		"wire":
			return face.lightened(0.15) if parity % 2 == 0 else Color("4a4c54")
		"steel":
			return face.darkened(0.3) if q > 0.45 and q < 0.65 else face.darkened(0.1)
		"dish":
			return face.darkened(0.25) if q < 0.5 else face
		"aero":
			return face.darkened(0.35) if q > 0.55 and q < 0.7 else face.darkened(0.05)
	return face


static func _pixels(tex: Texture2D) -> Image:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## What of the win marks shows in the picture: a car with wins and marks chosen, else nothing.
static func _marks_key(l: Livery) -> String:
	if l.wins <= 0 or l.mark == "none":
		return ""
	return "%s %s %s %d %d %s %s %s" % [l.mark, l.mark_logo, l.mark_spot, l.wins, l.number, l.number_color, l.body, l.mark_image.md5_text()]
