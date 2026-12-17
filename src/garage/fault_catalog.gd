class_name FaultCatalog
extends RefCounted
## Every Fault under res://data/faults (works in exported builds, "*.tres.remap").

const ROOT := "res://data/faults"

static var _by_id: Dictionary = {}
static var _loaded := false


## Those that can come by themselves, to your car or a customer's.
static func all() -> Array[Fault]:
	_ensure_loaded()
	var out: Array[Fault] = []
	for f in _by_id.values():
		if not f.earned:
			out.append(f)
	out.sort_custom(func(a: Fault, b: Fault): return a.id < b.id)
	return out


static func get_fault(id: String) -> Fault:
	_ensure_loaded()
	return _by_id.get(id)


static func for_slot(slot: String) -> Array[Fault]:
	var out: Array[Fault] = []
	for f in all():
		if f.slot == slot:
			out.append(f)
	return out


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var dir := DirAccess.open(ROOT)
	if dir == null:
		return
	for file in dir.get_files():
		var name := file.trim_suffix(".remap")
		if name.ends_with(".tres"):
			var f = load(ROOT.path_join(name))
			if f is Fault:
				_by_id[f.id] = f
