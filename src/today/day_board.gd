class_name DayBoard
extends RefCounted
## The friends server's board of today's run: for each of the last seven dates the best run of everyone who drove it. The ladder
## (Hall) has one beside it. Runs are kept without their car, which the date gives.

## Runs kept for a date, and how many rows a list has.
const KEEP_RUNS := 40
const TOP := 10

var path := ""
## day -> {"car": model id, "runs": {name in lower case: {"name", "et", "rt", "mph", "start", "front0", "d", "v", "n" (times it got better)}}}
var days := {}


func _init(p_path := "") -> void:
	path = p_path
	_load()


## Whether it would be that player's best of the day. Nobody has more than three tries, so nobody gets better more often.
func is_better(day: int, player: String, et: float) -> bool:
	if player == "":
		return false
	var old: Dictionary = runs(day).get(player.to_lower(), {})
	return old.is_empty() or (et < float(old.et) and int(old.n) < TodaysRun.TRIES)


## Keeps the run if it is the player's best of that day. The caller has checked it (TodaysRun.problem).
func submit(day: int, player: String, ghost: Dictionary) -> bool:
	if not is_better(day, player, float(ghost.et)):
		return false
	if not days.has(day):
		days[day] = {"car": TodaysRun.plan(day).car, "runs": {}}
	var all := runs(day)
	var key := player.to_lower()
	var g := TodaysRun.bare(ghost)
	g["name"] = player
	g["n"] = int(all.get(key, {}).get("n", 0)) + 1
	all[key] = g
	_forget()
	if all.size() > KEEP_RUNS:
		all.erase(_sorted(day)[-1].name.to_lower())
	_save()
	return runs(day).has(key)


func runs(day: int) -> Dictionary:
	return days[day].runs if days.has(day) else {}


func _sorted(day: int) -> Array:
	var all := runs(day).values()
	all.sort_custom(func(a, b): return a.et < b.et)
	return all


## What everybody gets to see of a date, quickest first: [{"name", "et", "mph"}].
func rows(day: int) -> Array:
	return _sorted(day).slice(0, TOP).map(func(g): return {"name": g.name, "et": g.et, "mph": g.mph})


## The ghost just ahead of `et` (0 = no time yet: the slowest), not the player's own, or {}.
func ahead(day: int, player: String, et: float) -> Dictionary:
	return NextGhost.after(_sorted(day).filter(func(g): return g.name.to_lower() != player.to_lower()), et)


## Who was quickest on the days before: [{"day", "name", "et"}], the latest first.
func before(day: int) -> Array:
	var out := []
	for d in range(day - 1, day - TodaysRun.KEEP_DAYS, -1):
		if not runs(d).is_empty():
			var g: Dictionary = _sorted(d)[0]
			out.append({"day": d, "name": g.name, "et": g.et})
	return out


## The message with the board of a date for one player: their own row and place are in it even when they aren't near the top.
func message(day: int, player: String) -> Dictionary:
	var all := _sorted(day)
	var at := all.find_custom(func(g): return g.name.to_lower() == player.to_lower())
	return {"t": "day_board", "day": day, "rows": rows(day), "of": all.size(), "place": at + 1, "et": all[at].et if at >= 0 else 0.0, "before": before(day)}


func _forget() -> void:
	for d in days.keys():
		if d <= TodaysRun.today() - TodaysRun.KEEP_DAYS:
			days.erase(d)


func _save() -> void:
	if path == "":
		return
	var out := {}
	for d in days:
		out[str(d)] = days[d]
	SafeFile.write(path, JSON.stringify({"days": out}))


func _load() -> void:
	if path == "" or not SafeFile.exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary) or not (json.data.get("days") is Dictionary):
		DirAccess.rename_absolute(path, path + ".bad")
		return
	for k in json.data.days:
		var d = json.data.days[k]
		var day := int(k) if str(k).is_valid_int() else 0
		if day <= TodaysRun.today() - TodaysRun.KEEP_DAYS or day > TodaysRun.today() + 1 or not (d is Dictionary) or not (d.get("runs") is Dictionary) \
				or d.get("car") != TodaysRun.plan(day).car:  # (a new version may give that date another car)
			continue
		var kept := {}
		for who in d.runs:
			var g := TodaysRun.whole(d.runs[who], day)
			if g.is_empty() or g.name == "" or kept.size() >= KEEP_RUNS:
				continue
			var row := TodaysRun.bare(g)
			row["n"] = clampi(int(d.runs[who].n), 1, TodaysRun.TRIES) if NetProtocol.is_number(d.runs[who].get("n")) else TodaysRun.TRIES
			kept[g.name.to_lower()] = row
		days[day] = {"car": d.car, "runs": kept}
