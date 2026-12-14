class_name PartCatalog
extends RefCounted
## Every Part under res://data/parts (any depth). Works in exported builds, where
## resources appear as "*.tres.remap".

const ROOT := "res://data/parts"

static var _by_id: Dictionary = {}
static var _loaded := false


static func all() -> Array[Part]:
	_ensure_loaded()
	var out: Array[Part] = []
	for p in _by_id.values():
		out.append(p)
	out.sort_custom(func(a: Part, b: Part): return a.id < b.id)
	return out


static func get_part(id: String) -> Part:
	_ensure_loaded()
	return _by_id.get(id)


static func for_slot(slot: String, engine_family: String) -> Array[Part]:
	var out: Array[Part] = []
	for p in all():
		if p.slot == slot and p.fits(engine_family):
			out.append(p)
	out.sort_custom(func(a: Part, b: Part): return a.price < b.price or (a.price == b.price and a.id < b.id))
	return out


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_scan(ROOT)


static func _scan(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_scan(dir_path.path_join(sub))
	for f in dir.get_files():
		var file := f.trim_suffix(".remap")
		if not file.ends_with(".tres"):
			continue
		var res := load(dir_path.path_join(file))
		if res is Part:
			_by_id[res.id] = res
