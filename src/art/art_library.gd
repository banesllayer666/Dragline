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
