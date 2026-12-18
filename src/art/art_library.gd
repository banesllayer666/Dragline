class_name ArtLibrary
extends RefCounted
## Finds imported art. A car model's layers live in res://art/cars/<model>/ as detail.png plus
## body/stripe/roof masks (from tools/import_art.gd). No folder = no art = placeholder drawing.

const CAR_ROOT := "res://art/cars"
const CAR_LAYERS: PackedStringArray = ["detail", "body", "stripe", "roof"]

## Tests point this at a folder of their own.
static var override_dir := ""
static var _cache := {}


static func clear_cache() -> void:
	_cache.clear()
	_anchor_cache.clear()
	_open_cache.clear()


## {"detail": Texture2D, "body": ..., ...} for the model, or {} without art (detail is required).
static func car_layers(model_id: String) -> Dictionary:
	var dir := override_dir if override_dir != "" else CAR_ROOT.path_join(model_id)
	if _cache.has(dir):
		return _cache[dir]
	var out := {}
	for name in CAR_LAYERS:
		var tex := _texture(dir.path_join(name + ".png"))
		if tex != null:
			out[name] = tex
	if not out.has("detail"):
		out = {}
	_cache[dir] = out
	return out


## Past the anchor's radius this much of the art's own wheel is cut away too: its edge and the dark round it.
const WHEEL_CUT := 1.5
## The dark inside a wheel arch, where the art's own tyre was and a smaller one leaves room.
const WELL := Color("101014")
static var _open_cache := {}


## car_layers with the art's own wheels cut out (the anchor discs, WHEEL_CUT wider), so that a wheel of another size
## drawn there shows nothing of the old one round it: where the body comes down over the wheel (the arch, down to the
## sill) the hole is the dark of the wheel well (WELL, on the detail layer), below that and under open wheels it is
## see-through. Same keys as car_layers; {} without art.
static func car_layers_open(model_id: String) -> Dictionary:
	var dir := override_dir if override_dir != "" else CAR_ROOT.path_join(model_id)
	if _open_cache.has(dir):
		return _open_cache[dir]
	var layers := car_layers(model_id)
	var anchors := car_anchors(model_id)
	var wheels: Array = anchors.get("wheels", [])
	var out := layers
	if not layers.is_empty() and wheels.size() == 2:
		var images := {}
		for name in layers:
			images[name] = _rgba(layers[name])
		var holes := wheel_holes(images.values(), wheels, float(anchors.get("rocker_y", images.detail.get_height())))
		out = {}
		for name in images:
			var img: Image = images[name]
			for p in holes:
				if p.x < img.get_width() and p.y < img.get_height():
					img.set_pixelv(p, WELL if holes[p] and name == "detail" else Color(0, 0, 0, 0))
			out[name] = ImageTexture.create_from_image(img)
	_open_cache[dir] = out
	return out


## The pixels of the car's own wheels (Vector3 x, y, radius) in its art `layers` (detail and paint, one size): Vector2i
## -> true where the hole is the wheel well (under the body, above the axle, and down to the sill where the art has the
## car), false where it is see-through.
static func wheel_holes(layers: Array, wheels: Array, rocker_y: float) -> Dictionary:
	var out := {}
	var w: int = layers[0].get_width()
	var h: int = layers[0].get_height()
	var solid := func(x: int, y: int) -> bool:
		for img in layers:
			if x < img.get_width() and y < img.get_height() and img.get_pixel(x, y).a > 0.5:
				return true
		return false
	for wh in wheels:
		var r: float = wh.z + WHEEL_CUT
		var floor_y: float = maxf(wh.y, minf(rocker_y + 1.0, wh.y + wh.z * 0.5))  # the well ends at the sill
		var x0 := maxi(0, floori(wh.x - r))
		var x1 := mini(w, ceili(wh.x + r))
		var covered := {}  # x -> a fender over this column of the wheel
		for x in range(x0, x1):
			var top: float = wh.y - sqrt(maxf(0.0, r * r - pow(x + 0.5 - wh.x, 2.0)))
			covered[x] = false
			for k in range(1, 5):
				var y := floori(top) - k
				if y >= 0 and y < h and solid.call(x, y):
					covered[x] = true
					break
		for x in range(x0, x1):  # a notch one pixel wide in the arch's edge still has the fender round it
			var over: bool = covered[x] or (covered.get(x - 1, false) and covered.get(x + 1, false))
			for y in range(0, h):
				if Vector2(x + 0.5, y + 0.5).distance_to(Vector2(wh.x, wh.y)) <= r:
					# Under the fender it is dark all the way to the axle, below that only where the art has the car.
					out[Vector2i(x, y)] = over and y + 0.5 < floor_y and (y + 0.5 < wh.y or solid.call(x, y))
	return out


## The pixels of `tex`, a copy of its own to change.
static func _rgba(tex: Texture2D) -> Image:
	var img: Image = tex.get_image().duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


static func _texture(path: String) -> Texture2D:
	if path.begins_with("res://") and ResourceLoader.exists(path):
		return load(path) as Texture2D
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null:
			return ImageTexture.create_from_image(img)
	return null


static var _anchor_cache := {}


## Where wheels, glass, deck, hood and rocker sit on the model's art (CarAnchors.find), plus
## "glass_tex" for tinting; {} without art.
static func car_anchors(model_id: String) -> Dictionary:
	var dir := override_dir if override_dir != "" else CAR_ROOT.path_join(model_id)
	if _anchor_cache.has(dir):
		return _anchor_cache[dir]
	var out := {}
	var img := _image(dir.path_join("detail.png"))
	if img != null:
		img.convert(Image.FORMAT_RGBA8)
		out = CarAnchors.find(img)
		if CarAnchors.WHEELS.has(model_id):
			out.wheels = CarAnchors.WHEELS[model_id].duplicate()
		out["glass_tex"] = ImageTexture.create_from_image(out.glass)
	_anchor_cache[dir] = out
	return out


## The picture itself: from the imported texture for res:// art (works in exports), else the file.
static func _image(path: String) -> Image:
	if path.begins_with("res://") and ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t != null:
			return t.get_image()
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null:
			return img
	return null


const VENUE_ROOT := "res://art/venues"


## The venue's backdrop (res://art/venues/<id>/backdrop.png), or null without art.
static func backdrop(venue_id: String) -> Texture2D:
	if venue_id == TestGround.ID:
		return TestGround.picture(Session.phase())
	if RoadStrip.by_day(venue_id):
		return RoadStrip.picture(venue_id)
	var dir := override_dir if override_dir != "" else VENUE_ROOT.path_join(venue_id)
	var key := dir.path_join("backdrop.png")
	if not _cache.has(key):
		_cache[key] = _texture(key)
	return _cache[key]


const UI_ROOT := "res://art/ui"


## A menu picture (res://art/ui/<name>.png), or null without art.
static func ui(name: String) -> Texture2D:
	return _cached(UI_ROOT.path_join(name + ".png"))


## A part's picture (res://art/parts/<part id>.png), or null.
static func part(part_id: String) -> Texture2D:
	return _cached("res://art/parts".path_join(part_id + ".png"))


## A sponsor's badge, by its name ("Vortex Oil" → res://art/sponsors/vortex_oil.png), or null.
static func sponsor(name: String) -> Texture2D:
	return _cached("res://art/sponsors".path_join(name.to_lower().replace(" ", "_") + ".png"))


## A driver's portrait (res://art/drivers/<driver id>.png), or null.
static func portrait(driver_id: String) -> Texture2D:
	return _cached("res://art/drivers".path_join(driver_id + ".png"))


static func _cached(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = _texture(path)
	return _cache[path]
