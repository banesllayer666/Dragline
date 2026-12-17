class_name WorldData
extends RefCounted
## Regions and venues under res://data/world (works in exported builds, "*.tres.remap").

const ROOT := "res://data/world"

static var _regions: Array[Region] = []
static var _hidden: Array[Region] = []
static var _venues: Array[Venue] = []
static var _loaded := false


## The regions on the map, in the order the career takes them.
static func regions() -> Array[Region]:
	_ensure_loaded()
	return _regions


static func region(id: String) -> Region:
	for r in regions() + _hidden:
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


## Who hangs out at a place: a region's drivers are spread over its places, the weakest at the first one. Beating all of a
## place's people opens the next.
static func crew(venue_id: String) -> Array[String]:
	var v := venue(venue_id)
	var out: Array[String] = []
	if v == null:
		return out
	var spots := venues_in(v.region)
	var ids: Array = AiProfile.for_region(v.region).map(func(p): return p.id)
	var from := 0
	for i in spots.size():
		var n := ids.size() / spots.size() + int(i < ids.size() % spots.size())
		if spots[i] == v:
			out.assign(ids.slice(from, from + n))
		from += n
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
		if not name.ends_with(".tres"):
			continue
		var res = load(ROOT.path_join(name))
		if res is Region:
			(_hidden if res.hidden else _regions).append(res)
		elif res is Venue:
			_venues.append(res)
	_regions.sort_custom(func(a: Region, b: Region): return a.number < b.number)
	_venues.sort_custom(func(a: Venue, b: Venue): return a.order < b.order)
