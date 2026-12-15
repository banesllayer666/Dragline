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
	var dir := override_dir if override_dir != "" else VENUE_ROOT.path_join(venue_id)
	var key := dir.path_join("backdrop.png")
	if not _cache.has(key):
		_cache[key] = _texture(key)
	return _cache[key]
