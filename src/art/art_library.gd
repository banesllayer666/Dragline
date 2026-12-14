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
