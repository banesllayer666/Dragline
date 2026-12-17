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
const KEEP_RUNS := 60

var path := ""
## This server's own name for itself: stakes remember which server decides them.
var server_id := ""
## "class/name in lower case" -> Ghost
var runs := {}
## Bets and pink slips raced here: id -> {"type", "open"} then the result {"winner", "car"} or {"void"}.
var stakes := {}
## The boards of today's run, one for each of the last days. They have a file of their own.
var days: DayBoard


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
	_save()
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


func _save() -> void:
	if path == "":
		return
	SafeFile.write(path, JSON.stringify({"server_id": server_id, "runs": runs, "stakes": stakes}))


func _load() -> void:
	if path == "" or not SafeFile.exists(path):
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

	var st = json.data.get("stakes")
	if st is Dictionary:
		for id in st:
			if st[id] is Dictionary:
				stakes[id] = {"void": true} if st[id].get("open") == true else st[id]  # cut short by a restart


# --- stakes ---------------------------------------------------------------------

func open_stake(id: String, stake: Dictionary) -> void:
	if stakes.size() >= KEEP_STAKES:
		# Called-off ones first; a result its loser may not have heard yet only after three months.
		var old := int(Time.get_unix_time_from_system()) - KEEP_RESULT_S
		for k in stakes.keys():
			if stakes[k].has("void") or (stakes[k].has("winner") and id_time(k) < old):
				stakes.erase(k)
				if stakes.size() < KEEP_STAKES:
					break
	stakes[id] = {"type": stake.type, "open": true}
	_save()


## When a stake began: its id starts with it.
static func id_time(id: String) -> int:
	return id.get_slice("-", 0).to_int()


## `car`: the loser's car (CarSave data).
func close_stake(id: String, winner: String, car: Dictionary) -> void:
	if stakes.get(id, {}).get("open") == true:
		stakes[id] = {"winner": winner, "car": car}
		_save()


func void_stake(id: String) -> void:
	if stakes.get(id, {}).get("open") == true:
		stakes[id] = {"void": true}
		_save()


## The message that settles a stake, {} while its race is still on; unknown stakes are void.
func stake_result(id: String) -> Dictionary:
	var st: Dictionary = stakes.get(id, {"void": true})
	if st.get("open") == true:
		return {}
	var out := {"t": "stake_result", "id": id}
	out.merge(st)
	return out
