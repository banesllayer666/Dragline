class_name WorldState
extends RefCounted
## The career's place in the world: current region, unlocked regions, who was beaten where, each region's ranking
## ladder (its 8 drivers, strongest first, and the player), street heat and an impounded car.
## A place to race opens when everybody who hangs out at the one before it is beaten, a region when everybody in the one
## before it is.

const ORDER: PackedStringArray = ["harlan", "sundown", "minato", "alpenfeld", "puerto", "karsk", "finals"]
const LADDER_REGIONS: PackedStringArray = ["harlan", "sundown", "minato", "alpenfeld", "puerto", "karsk"]
## The place under the town (see Under).
const HIDDEN := "under"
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
## region -> ids of the drivers beaten one against one.
var beaten := {}
## driver id -> when and how they were beaten first: {"day", "et" (s; 0 = not known), "finish" (m), "how"} (TheList).
var crossed := {}
## The way into the Undermarket is known.
var found_under := false
var street_wins := 0
## The prize for beating everyone down there was handed over.
var night_car := false
## Every place is open (the older tests race anywhere).
static var all_open := false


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


## Drivers of a place's region who aren't out at it yet.
func absent_at(venue_id: String) -> Array:
	var here := present_at(venue_id)
	return ladder(WorldData.venue(venue_id).region).filter(func(id): return id != PLAYER and not here.has(id))


## Who you can call out at a strip: the next above you among the ones who are there.
func targets_at(venue_id: String, team: Array = []) -> Array[String]:
	return callout_targets(WorldData.venue(venue_id).region, team + absent_at(venue_id))


## The player beat "driver_id" in a call-out: the player takes their place, they drop one.
func apply_callout_win(r: String, driver_id: String, exclude: Array = []) -> bool:
	if not callout_targets(r, exclude).has(driver_id):
		return false
	var lad: Array = ladders[r]
	lad.erase(PLAYER)
	lad.insert(lad.find(driver_id), PLAYER)
	return true


## You beat a driver one against one, wherever it was. `when`: for the List (TheList.tonight).
func beat(driver_id: String, when := {}) -> void:
	var p := AiProfile.get_profile(driver_id)
	if p == null or has_beaten(driver_id):
		return
	var r := p.region if p.region != "" else "harlan"
	if not beaten.has(r):
		beaten[r] = []
	beaten[r].append(driver_id)
	if not when.is_empty():
		crossed[driver_id] = when
	_check_unlock(r)


func has_beaten(driver_id: String) -> bool:
	return beaten.values().any(func(list): return list.has(driver_id))


## Who at a place is still to be beaten.
func left_at(venue_id: String) -> Array[String]:
	return WorldData.crew(venue_id).filter(func(id): return not has_beaten(id))


func left_in(r: String) -> Array:
	return AiProfile.for_region(r).map(func(p): return p.id).filter(func(id): return not has_beaten(id))


## The place whose people stand between you and this one, or "" when it is open.
func blocked_by(venue_id: String) -> String:
	var v := WorldData.venue(venue_id)
	if v == null or all_open:
		return ""
	for w in WorldData.venues_in(v.region):
		if w.id == venue_id:
			return ""
		if not left_at(w.id).is_empty():
			return w.id
	return ""


func is_open(venue_id: String) -> bool:
	return blocked_by(venue_id) == ""


## Why you can't race there yet, or "".
func closed_text(venue_id: String) -> String:
	var by := blocked_by(venue_id)
	if by == "":
		return ""
	var names: Array = left_at(by).map(func(id): return AiProfile.get_profile(id).display_name)
	return "%s is closed to you until you beat %s at %s" % [WorldData.venue(venue_id).display_name, " and ".join(names), WorldData.venue(by).display_name]


## Who turns up at a place: its own people and everyone from the places before it. At the strip, everyone from the places
## that are open to you.
func present_at(venue_id: String) -> Array[String]:
	var v := WorldData.venue(venue_id)
	var out: Array[String] = []
	if v == null:
		return out
	for w in WorldData.venues_in(v.region):
		if v.legal and not is_open(w.id):
			break
		out.append_array(WorldData.crew(w.id))
		if not v.legal and w.id == venue_id and not all_open:
			break
	return out


## Won the region's bracket: up two places.
func apply_bracket_win(r: String) -> void:
	if not ladders.has(r):
		return
	var lad: Array = ladders[r]
	var idx := lad.find(PLAYER)
	lad.remove_at(idx)
	lad.insert(maxi(0, idx - BRACKET_CLIMB), PLAYER)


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
	if not left_in(r).is_empty():
		return
	var i := ORDER.find(r)
	if i >= 0 and i + 1 < ORDER.size() and not unlocked.has(ORDER[i + 1]):
		unlocked.append(ORDER[i + 1])


func to_dict() -> Dictionary:
	return {"region": region, "unlocked": unlocked.duplicate(), "ladders": ladders.duplicate(true),
		"heat": heat.duplicate(), "impound_until": impound_until, "won": won, "beaten": beaten.duplicate(true), "crossed": crossed.duplicate(true), "found_under": found_under, "street_wins": street_wins, "night_car": night_car}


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
	w.found_under = d.get("found_under") is bool and d.found_under
	w.night_car = d.get("night_car") is bool and d.night_car
	if d.get("street_wins") is float or d.get("street_wins") is int:
		w.street_wins = maxi(0, int(d.street_wins))
	if d.get("beaten") is Dictionary:
		for r in d.beaten:
			for id in d.beaten[r] if d.beaten[r] is Array else []:
				if id is String:
					w.beat(id)
	else:
		w._guess_beaten()
	for id in d.crossed if d.get("crossed") is Dictionary else {}:
		var when := TheList.clean(d.crossed[id])
		if not when.is_empty() and w.has_beaten(str(id)):
			w.crossed[str(id)] = when
	return w


## A career from before places opened one by one: who stands under you on a ladder was beaten, and so was everyone in a
## region you had moved on from.
func _guess_beaten() -> void:
	for r in LADDER_REGIONS:
		if not unlocked.has(r):
			continue
		var past := unlocked.has(ORDER[ORDER.find(r) + 1]) or (r == "alpenfeld" and unlocked.has("finals"))
		if not past and ladder(r) == default_ladder(r):
			continue
		for id in ladder(r).slice(0 if past else rank_of_player(r)):
			if id != PLAYER:
				beat(id)


## Same drivers as the region's roster plus the player, each exactly once.
static func _valid_ladder(r: String, lad: Array) -> bool:
	var want := default_ladder(r)
	if lad.size() != want.size():
		return false
	for id in want:
		if lad.count(id) != 1:
			return false
	return true
