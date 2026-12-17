class_name CarThumb
extends RefCounted
## A still picture of a car in its paint, for buttons and lists: the model's art layers flattened with a
## livery's body, stripe and roof colours. (Wheels, wings and the other STYLE options aren't on it.)

static var _cache := {}


static func clear_cache() -> void:
	_cache.clear()


## The picture, or null for a model without art. `livery` null = factory paint for that model.
static func texture(model_id: String, livery: Livery = null) -> Texture2D:
	var l := livery if livery != null else factory_paint(model_id)
	var key := "%s|%s|%s|%s" % [model_id, l.body, l.stripe_color, l.roof]
	if not _cache.has(key):
		var img := image(model_id, l)
		_cache[key] = ImageTexture.create_from_image(img) if img != null else null
	return _cache[key]


## A steady showroom colour per model, so the list isn't all one red.
static func factory_paint(model_id: String) -> Livery:
	return Livery.factory(("factory " + model_id).hash(), model_id)


static func image(model_id: String, l: Livery) -> Image:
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
	return out


static func _pixels(tex: Texture2D) -> Image:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img
