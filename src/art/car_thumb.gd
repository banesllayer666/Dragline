class_name CarThumb
extends RefCounted
## A still picture of a car in its paint, for buttons and lists: the model's art layers flattened with a
## livery's body, stripe and roof colours, standing on the same painted wheels as everywhere else (WheelArt: its tyre,
## the livery's rim in its colour), one picture pixel to an art pixel. (Wings and the other STYLE options aren't on it.)

## Samples a side per picture pixel when a wheel is made small: the spokes stay, nothing shimmers.
const WHEEL_SAMPLES := 4

static var _cache := {}


static func clear_cache() -> void:
	_cache.clear()


## The picture, or null for a model without art. `livery` null = factory paint for that model.
static func texture(model_id: String, livery: Livery = null) -> Texture2D:
	var l := livery if livery != null else factory_paint(model_id)
	var key := "%s|%s|%s|%s|%s|%s" % [model_id, l.body, l.stripe_color, l.roof, l.wheel_style, l.rim_color]
	if not _cache.has(key):
		var img := image(model_id, l)
		_cache[key] = ImageTexture.create_from_image(img) if img != null else null
	return _cache[key]


## A steady showroom colour per model, so the list isn't all one red.
static func factory_paint(model_id: String) -> Livery:
	return Livery.factory(("factory " + model_id).hash(), model_id)


## `wheels` false: the picture as drawn, on its own wheels (CarShape measures the body from it).
static func image(model_id: String, l: Livery, wheels := true) -> Image:
	var layers := ArtLibrary.car_layers(model_id)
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
		var tyre := WheelArt.tyre_for(model_id)
		for w in ArtLibrary.car_anchors(model_id).get("wheels", []):
			draw_wheel(out, Vector2(w.x, w.y), w.z, l.wheel_style, tyre, l.colour("rim_color"))
	return out


## A painted wheel (as CarView draws it: outline, tyre and brake, rim, the arch's shadow) put on `img` round `c` with
## radius `r` in picture pixels, each pixel the average of what the wheel shows over it.
static func draw_wheel(img: Image, c: Vector2, r: float, style: String, tyre: String, rim: Color) -> void:
	var layers: Array[Image] = []
	for t in [WheelArt.back(tyre), WheelArt.front(style, tyre, rim), WheelArt.shade()]:
		layers.append(_pixels(t))
	var size := layers[0].get_width()
	var edge := r + 0.8
	var n := WHEEL_SAMPLES
	for y in range(maxi(0, floori(c.y - edge)), mini(img.get_height(), ceili(c.y + edge))):
		for x in range(maxi(0, floori(c.x - edge)), mini(img.get_width(), ceili(c.x + edge))):
			var sum := Color(0, 0, 0, 0)
			for j in n:
				for i in n:
					var p := Vector2(x + (i + 0.5) / n, y + (j + 0.5) / n) - c
					var d := p.length()
					if d > edge:
						continue
					var col := Color("141018")  # CarView.C_OUTLINE
					if d < r:
						var at := Vector2i(((p / r + Vector2.ONE) / 2.0 * size).floor().clamp(Vector2.ZERO, Vector2.ONE * (size - 1)))
						for layer in layers:
							col = col.blend(layer.get_pixelv(at))
					sum += Color(col.r, col.g, col.b, 1.0)
			if sum.a <= 0.0:
				continue
			var cover := sum.a / (n * n)
			var under := img.get_pixel(x, y)
			var wheel := Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a)
			img.set_pixel(x, y, Color(lerpf(under.r, wheel.r, cover), lerpf(under.g, wheel.g, cover), lerpf(under.b, wheel.b, cover), maxf(under.a, cover)) if under.a > 0.0 else Color(wheel, cover))


static func _pixels(tex: Texture2D) -> Image:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img
