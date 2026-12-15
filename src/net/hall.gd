class_name Hall
extends RefCounted
## The ladder: each player's best quarter-mile (a Ghost) per class. The friends server has one; every player
## also keeps their own best runs in one. Saved as JSON when it has a path.

const TOP := 5
## An ET this much quicker than a steady AI driver's in the same car is not believed.
const BEST_POSSIBLE := 0.9
const KEEP_STAKES := 200

var path := ""
## "class/name in lower case" -> Ghost
var runs := {}
## Bets and pink slips raced here: id -> {"type", "open"} then the result {"winner", "car"} or {"void"}.
var stakes := {}


func _init(p_path := "") -> void:
	path = p_path
	_load()


## Keeps the run if it is the player's best in its class. The caller has cleaned it.
func submit(player: String, ghost: Dictionary) -> bool:
	var spec := NetProtocol.spec_from_dict(ghost.get("car"))
	if spec == null or player == "":
		return false
	var key := _key(player, Ghost.car_class(spec))
	if runs.has(key) and float(runs[key].et) <= float(ghost.et):
		return false
	var g := ghost.duplicate()
	g["name"] = player
	runs[key] = g
	_save()
	return true


## Whether the car could run that time (a steady driver's pass, with some room for a better one).
static func is_plausible(ghost: Dictionary) -> bool:
	var spec := NetProtocol.spec_from_dict(ghost.car)
	return spec != null and float(ghost.et) >= AiDriver.typical_et(AiProfile.get_profile("veteran"), spec) * BEST_POSSIBLE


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
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"runs": runs, "stakes": stakes}))


func _load() -> void:
	if path == "" or not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary) or not (json.data.get("runs") is Dictionary):
		DirAccess.rename_absolute(path, path + ".bad")  # kept, so nothing is lost for good
		return
	for key in json.data.runs:
		var g := Ghost.clean(json.data.runs[key])
		if not g.is_empty():
			runs[_key(g.name, Ghost.car_class(NetProtocol.spec_from_dict(g.car)))] = g

	var st = json.data.get("stakes")
	if st is Dictionary:
		for id in st:
			if st[id] is Dictionary:
				stakes[id] = {"void": true} if st[id].get("open") == true else st[id]  # cut short by a restart


# --- stakes ---------------------------------------------------------------------

func open_stake(id: String, stake: Dictionary) -> void:
	stakes[id] = {"type": stake.type, "open": true}
	while stakes.size() > KEEP_STAKES:
		stakes.erase(stakes.keys()[0])
	_save()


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
