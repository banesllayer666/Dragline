class_name WorldState
extends RefCounted
## The career's place in the world: current region, unlocked regions, each region's ranking
## ladder (its 8 drivers, strongest first, and the player), street heat and an impounded car.

const ORDER: PackedStringArray = ["harlan", "sundown", "minato", "alpenfeld", "finals"]
const LADDER_REGIONS: PackedStringArray = ["harlan", "sundown", "minato", "alpenfeld"]
const PLAYER := "YOU"
const HEAT_DECAY := 5.0
const CALLOUT_REACH := 2
const BRACKET_CLIMB := 2

var region := "harlan"
var unlocked: Array[String] = ["harlan"]
## region -> Array of driver ids and PLAYER (index 0 = #1)
var ladders := {}
## venue id -> 0..100
var heat := {}
## The car is impounded until the end of this day (0 = never).
var impound_until := 0
## Won the Grand Finals: Number 1.
var won := false


static func create() -> WorldState:
	var w := WorldState.new()
	for r in LADDER_REGIONS:
		w.ladders[r] = default_ladder(r)
	return w


static func default_ladder(r: String) -> Array:
	var ids := AiProfile.for_region(r).map(func(p): return p.id)
	ids.reverse()
	ids.append(PLAYER)
	return ids


func ladder(r: String) -> Array:
	return ladders.get(r, [])


## The player's place on a region's ladder (1 = top), or 0 where there is none.
func rank_of_player(r: String) -> int:
	return ladder(r).find(PLAYER) + 1


## Drivers the player may call out: the next one or two above (skipping `exclude`, e.g. their
## own contracted drivers).
func callout_targets(r: String, exclude: Array = []) -> Array[String]:
	var out: Array[String] = []
	var i := rank_of_player(r) - 2
	while i >= 0 and out.size() < CALLOUT_REACH:
		var id: String = ladder(r)[i]
		if not exclude.has(id):
			out.push_front(id)
		i -= 1
	return out


## The player beat `driver_id` in a call-out: the player takes their place, they drop one.
func apply_callout_win(r: String, driver_id: String, exclude: Array = []) -> bool:
	if not callout_targets(r, exclude).has(driver_id):
		return false
	var lad: Array = ladders[r]
	lad.erase(PLAYER)
	lad.insert(lad.find(driver_id), PLAYER)
	_check_unlock(r)
	return true


## Won the region's bracket: up two places.
func apply_bracket_win(r: String) -> void:
	if not ladders.has(r):
		return
	var lad: Array = ladders[r]
	var idx := lad.find(PLAYER)
	lad.remove_at(idx)
	lad.insert(maxi(0, idx - BRACKET_CLIMB), PLAYER)
	_check_unlock(r)


func is_unlocked(r: String) -> bool:
	return unlocked.has(r)


func heat_at(venue_id: String) -> float:
	return float(heat.get(venue_id, 0.0))


func add_heat(venue_id: String, amount: float) -> void:
	heat[venue_id] = clampf(heat_at(venue_id) + amount, 0.0, 100.0)


func decay_heat() -> void:
	for v in heat.keys():
		heat[v] = maxf(0.0, heat[v] - HEAT_DECAY)
		if heat[v] <= 0.0:
			heat.erase(v)


func _check_unlock(r: String) -> void:
	if rank_of_player(r) != 1:
		return
	var i := ORDER.find(r)
	if i >= 0 and i + 1 < ORDER.size() and not unlocked.has(ORDER[i + 1]):
		unlocked.append(ORDER[i + 1])


func to_dict() -> Dictionary:
	return {"region": region, "unlocked": unlocked.duplicate(), "ladders": ladders.duplicate(true),
		"heat": heat.duplicate(), "impound_until": impound_until, "won": won}


static func from_dict(d) -> WorldState:
	if not (d is Dictionary):
		return null
	var w := WorldState.create()
	if d.get("unlocked") is Array:
		w.unlocked.clear()
		for r in ORDER:
			if d.unlocked.has(r):
				w.unlocked.append(r)
		if not w.unlocked.has("harlan"):
			w.unlocked.insert(0, "harlan")
	if d.get("region") is String and w.unlocked.has(d.region):
		w.region = d.region
	if d.get("ladders") is Dictionary:
		for r in LADDER_REGIONS:
			var lad = d.ladders.get(r)
			if lad is Array and _valid_ladder(r, lad):
				w.ladders[r] = lad.duplicate()
	if d.get("heat") is Dictionary:
		for v in d.heat:
			var h = d.heat[v]
			if v is String and WorldData.venue(v) != null and (h is float or h is int):
				w.heat[v] = clampf(float(h), 0.0, 100.0)
	if d.get("impound_until") is float or d.get("impound_until") is int:
		w.impound_until = maxi(0, int(d.impound_until))
	w.won = d.get("won") is bool and d.won
	return w


## Same drivers as the region's roster plus the player, each exactly once.
static func _valid_ladder(r: String, lad: Array) -> bool:
	var want := default_ladder(r)
	if lad.size() != want.size():
		return false
	for id in want:
		if lad.count(id) != 1:
			return false
	return true
