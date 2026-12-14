class_name WorldData
extends RefCounted
## Regions and venues under res://data/world (works in exported builds, "*.tres.remap").

const ROOT := "res://data/world"

static var _regions: Array[Region] = []
static var _venues: Array[Venue] = []
static var _loaded := false


static func regions() -> Array[Region]:
	_ensure_loaded()
	return _regions


static func region(id: String) -> Region:
	for r in regions():
		if r.id == id:
			return r
	return null


static func venue(id: String) -> Venue:
	_ensure_loaded()
	for v in _venues:
		if v.id == id:
			return v
	return null


## The region's venues, legal strip first.
static func venues_in(region_id: String) -> Array[Venue]:
	_ensure_loaded()
	var out: Array[Venue] = []
	for v in _venues:
		if v.region == region_id:
			out.append(v)
	return out


static func legal_venue(region_id: String) -> Venue:
	for v in venues_in(region_id):
		if v.legal:
			return v
	return null


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var dir := DirAccess.open(ROOT)
	if dir == null:
		return
	for file in dir.get_files():
		var name := file.trim_suffix(".remap")
		if not name.ends_with(".tres"):
			continue
		var res = load(ROOT.path_join(name))
		if res is Region:
			_regions.append(res)
		elif res is Venue:
			_venues.append(res)
	_regions.sort_custom(func(a: Region, b: Region): return a.number < b.number)
	_venues.sort_custom(func(a: Venue, b: Venue): return a.order < b.order)
