class_name PartCatalog
extends RefCounted
## Every Part under res://data/parts (any depth); all() leaves out the black market's. Works in exported builds, where
## resources appear as "*.tres.remap".

const ROOT := "res://data/parts"

static var _by_id: Dictionary = {}
static var _loaded := false


static func all() -> Array[Part]:
	_ensure_loaded()
	return _list(false)


## What the black market has (Under).
static func black() -> Array[Part]:
	_ensure_loaded()
	return _list(true)


static func _list(under_the_counter: bool) -> Array[Part]:
	var out: Array[Part] = []
	for p in _by_id.values():
		if p.black == under_the_counter:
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


## Everything for a slot that goes on that car, cheapest first.
static func for_car(slot: String, model: CarModel) -> Array[Part]:
	return for_slot(slot, model.engine_family).filter(func(p: Part): return p.fits_car(model))


## `part` if it goes on that car, else the car's own part nearest to it in the same slot (by how far up the
## range it is): old saves and rivals' shopping lists were written when everything fitted everything.
static func equivalent(part: Part, model: CarModel) -> Part:
	if part == null or part.fits_car(model):
		return part
	var theirs := all().filter(func(p: Part): return p.slot == part.slot and p.engine_families == part.engine_families and p.chassis == part.chassis)
	theirs.sort_custom(func(a: Part, b: Part): return a.price < b.price)
	var mine := for_car(part.slot, model)
	if mine.is_empty():
		return null
	var at := float(theirs.find(part)) / maxi(1, theirs.size() - 1)
	return mine[roundi(at * (mine.size() - 1))]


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
