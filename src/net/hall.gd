class_name Hall
extends RefCounted
## The ladder: each player's best quarter-mile (a Ghost) per class. The friends server has one; every player
## also keeps their own best runs in one. Saved as JSON when it has a path.

const TOP := 5
## An ET this much quicker than a steady AI driver's in the same car is not believed.
const BEST_POSSIBLE := 0.9
const KEEP_STAKES := 1000
## Results of stakes are kept this long for a loser who was cut off, and the ladder keeps this many runs a class.
const KEEP_RESULT_S := 90 * 86400
## Whoever has this many results waiting that their game never heard gets no new stake.
const UNHEARD_MOST := 5
const KEEP_RUNS := 60

var path := ""
## This server's own name for itself: stakes remember which server decides them.
var server_id := ""
## "class/name in lower case" -> Ghost
var runs := {}
## Bets and pink slips raced here: id -> {"open", "names"}, then {"winner", "names", "heard"} (names in lower case). One that was
## called off is forgotten, as a stake nobody knows counts as called off. Each result is a file of its own in folder(path), with
## the loser's car, so nothing here grows with the cars; without a path the car is kept here too.
var stakes := {}
## The boards of today's run, one for each of the last days. They have a file of their own.
var days: DayBoard
## 0 = the ladder is written at once, else at most this often (a busy server).
var save_every_s := 0.0
var _unsaved := false
var _since_save_s := 0.0
## Results from a version that had them all in one file, while they can't be written to files of their own.
var _unmoved := {}


func _init(p_path := "") -> void:
	path = p_path
	_load()
	days = DayBoard.new(path.get_basename() + "_days.json" if path != "" else "")
	if server_id == "":
		server_id = Crypto.new().generate_random_bytes(8).hex_encode()
		_save()


## Whether the run would be the player's best in its class.
func is_better(player: String, ghost: Dictionary) -> bool:
	var spec := NetProtocol.spec_from_dict(ghost.get("car"))
	if spec == null or player == "":
		return false
	var key := _key(player, Ghost.car_class(spec))
	return not runs.has(key) or float(ghost.et) < float(runs[key].et)


## Keeps the run if it is the player's best in its class. The caller has cleaned it.
func submit(player: String, ghost: Dictionary) -> bool:
	if not is_better(player, ghost):
		return false
	var key := _key(player, Ghost.car_class(NetProtocol.spec_from_dict(ghost.car)))
	var g := ghost.duplicate()
	g["name"] = player
	runs[key] = g
	_drop_slowest(key.get_slice("/", 0))
	_unsaved = true
	if save_every_s <= 0.0:
		flush()
	return runs.has(key)


## Names cost nothing, so the ladder mustn't grow with them.
func _drop_slowest(car_class: String) -> void:
	var keys := runs.keys().filter(func(k): return k.begins_with(car_class + "/"))
	keys.sort_custom(func(a, b): return runs[a].et < runs[b].et)
	for k in keys.slice(KEEP_RUNS):
		runs.erase(k)


## Whether the car could run that time: a steady driver's pass, with NOS all the way if it has it, and some room
## for a better one.
static func is_plausible(ghost: Dictionary) -> bool:
	var spec := NetProtocol.spec_from_dict(ghost.car)
	if spec == null:
		return false
	var driver: AiProfile = AiProfile.get_profile("veteran").duplicate()
	var best := INF
	for gear in [1, 2, 3] if spec.nos_hp > 0.0 else [0]:
		driver.nos_from_gear = gear
		best = minf(best, AiDriver.typical_et(driver, spec))
	return float(ghost.et) >= best * BEST_POSSIBLE


func run_of(player: String, car_class: String) -> Dictionary:
	return runs.get(_key(player, car_class), {})


## Class -> its best runs, quickest first: {"name", "et", "mph", "car"}. Empty classes are left out.
func ladder() -> Dictionary:
	var out := {}
	for c in Ghost.CLASSES:
		var rows := []
		for key in runs:
			if key.begins_with(c + "/"):
				var g: Dictionary = runs[key]
				rows.append({"name": g.name, "et": g.et, "mph": g.mph, "car": g.car.display_name})
		rows.sort_custom(func(a, b): return a.et < b.et)
		if not rows.is_empty():
			out[c] = rows.slice(0, TOP)
	return out


static func _key(player: String, car_class: String) -> String:
	return "%s/%s" % [car_class, player.to_lower()]


## Time passes on a server: the ladder is written now and then.
func tick(dt: float) -> void:
	_since_save_s += dt
	if _unsaved and _since_save_s >= save_every_s:
		flush()


func flush() -> void:
	if _unsaved:
		_save()


func _save() -> void:
	_unsaved = false
	_since_save_s = 0.0
	if path == "":
		return
	var d := {"server_id": server_id, "runs": runs}
	if not _unmoved.is_empty():
		d["stakes"] = _unmoved
	SafeFile.write(path, JSON.stringify(d))


func _load() -> void:
	if path == "":
		return
	_load_results()
	if not SafeFile.exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary) or not (json.data.get("runs") is Dictionary):
		DirAccess.rename_absolute(path, path + ".bad")  # kept, so nothing is lost for good
		return
	if json.data.get("server_id") is String:
		server_id = json.data.server_id
	for key in json.data.runs:
		var old = json.data.runs[key]
		if old is Dictionary:
			NetProtocol.fill_old(old.get("car"))
		var g := Ghost.clean(old)
		if not g.is_empty():
			runs[_key(g.name, Ghost.car_class(NetProtocol.spec_from_dict(g.car)))] = g
	if json.data.get("stakes") is Dictionary:
		_move_results(json.data.stakes)


# --- stakes ---------------------------------------------------------------------

## Where the results of stakes are kept.
static func folder(p: String) -> String:
	return p.get_basename() + "_stakes"


func _file(id: String) -> String:
	return folder(path).path_join(id + ".json")


func _load_results() -> void:
	if not DirAccess.dir_exists_absolute(folder(path)):
		return
	var ids := {}
	for f in DirAccess.get_files_at(folder(path)):
		ids[f.get_slice(".", 0)] = true
	for id in ids:
		var d := _read(id) if SafeFile.exists(_file(id)) else {}
		if not d.is_empty():
			stakes[id] = {"winner": d.winner, "names": _names(d.get("names")), "heard": _names(d.get("heard"))}


func _read(id: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(_file(id))) != OK or not (json.data is Dictionary) or not (json.data.get("winner") is String):
		return {}
	return json.data


static func _names(list) -> Array:
	return list.filter(func(n): return n is String).map(func(n): return n.to_lower()) if list is Array else []


## Up to version 0.15 all results were in the ladder's file. What was still open then was cut short by the restart.
func _move_results(old: Dictionary) -> void:
	for id in old:
		if not (old[id] is Dictionary) or not (old[id].get("winner") is String) or stakes.has(id) or not id.is_valid_filename():
			continue
		stakes[id] = {"winner": old[id].winner, "names": [], "heard": []}
		if not _write(id, old[id].get("car")):
			_unmoved[id] = old[id]
	_save()


func _write(id: String, car) -> bool:
	if path == "":
		stakes[id]["car"] = car
		return true
	DirAccess.make_dir_recursive_absolute(folder(path))
	var d: Dictionary = stakes[id].duplicate()
	d["car"] = car if car is Dictionary else {}
	return SafeFile.write(_file(id), JSON.stringify(d)) == OK


func _forget(id: String) -> void:
	stakes.erase(id)
	if _unmoved.erase(id):
		_save()
	if path != "" and FileAccess.file_exists(_file(id)):
		DirAccess.remove_absolute(_file(id))


## "" when these two can race for a stake, else why not: rather no new stake than a result its loser never hears.
func why_no_stake(names: Array) -> String:
	for n in names:
		var waiting := 0
		for s in stakes.values():
			waiting += int(s.has("winner") and s.names.has(n.to_lower()) and not s.heard.has(n.to_lower()))
		if waiting >= UNHEARD_MOST:
			return "%s has to hear how the last stakes ended first" % n
	return "" if _results() < KEEP_STAKES or _to_forget() != "" else "This server keeps too many results of stakes. Race without one"


func _results() -> int:
	return stakes.values().filter(func(s): return s.has("winner")).size()


## The result that can go: the oldest one both have heard, or that is older than three months. Or "".
func _to_forget() -> String:
	var out := ""
	var old := int(Time.get_unix_time_from_system()) - KEEP_RESULT_S
	for id in stakes:
		var s: Dictionary = stakes[id]
		if s.has("winner") and (id_time(id) < old or (s.names.size() == 2 and s.names.all(func(n): return s.heard.has(n)))) and (out == "" or id_time(id) < id_time(out)):
			out = id
	return out


func open_stake(id: String, _stake: Dictionary, names := []) -> void:
	stakes[id] = {"open": true, "names": _names(names)}


## When a stake began: its id starts with it.
static func id_time(id: String) -> int:
	return id.get_slice("-", 0).to_int()


## `car`: the loser's car (CarSave data). A result that can't be kept is none: the stake is called off for both.
func close_stake(id: String, winner: String, car: Dictionary) -> void:
	if stakes.get(id, {}).get("open") != true:
		return
	while _results() >= KEEP_STAKES and _to_forget() != "":
		_forget(_to_forget())
	stakes[id] = {"winner": winner, "names": stakes[id].names, "heard": []}
	if not _write(id, car):
		_forget(id)


func void_stake(id: String) -> void:
	if stakes.get(id, {}).get("open") == true:
		stakes.erase(id)


## The game of `who` has settled this stake. Once both have, the result may make room for others.
func heard(id: String, who: String) -> void:
	var s: Dictionary = stakes.get(id, {})
	var n := who.to_lower()
	if s.has("winner") and s.names.has(n) and not s.heard.has(n):
		var car = _car(id)
		s.heard.append(n)
		_write(id, car)


## Results `who` has never said they heard, oldest first: a game that settled its stake some other way still says so.
func unheard(who: String) -> Array:
	var n := who.to_lower()
	var out := stakes.keys().filter(func(id): return stakes[id].has("winner") and stakes[id].names.has(n) and not stakes[id].heard.has(n))
	out.sort_custom(func(a, b): return id_time(a) < id_time(b))
	return out.slice(0, UNHEARD_MOST)


func _car(id: String):
	if path == "":
		return stakes[id].get("car")
	return _unmoved[id].get("car") if _unmoved.has(id) else _read(id).get("car")


## The message that settles a stake, {} while its race is still on; unknown stakes are void.
func stake_result(id: String) -> Dictionary:
	var st: Dictionary = stakes.get(id, {})
	if st.get("open") == true:
		return {}
	var out := {"t": "stake_result", "id": id}
	if st.has("winner"):
		var car = _car(id)
		out.merge({"winner": st.winner, "car": car if car is Dictionary else {}})
	else:
		out["void"] = true
	return out
