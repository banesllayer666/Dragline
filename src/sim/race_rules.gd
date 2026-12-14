class_name RaceRules
extends RefCounted
## Who wins (multicar addendum): clean finishers by reaction + ET (tie → lower lane), then red
## lights by the size of the foul (smaller foul ranks higher), then cars that didn't finish.


## Result entry for one lane: {"lane", "total_s", "red_light", "foul_s", "dnf", "reason"}.
static func entry_for(lane: DragRun, index: int) -> Dictionary:
	var slip := lane.timeslip
	var red := slip != null and slip.red_light()
	var complete := slip != null and slip.is_complete()
	var reason := lane.disqualified_reason
	if reason == "" and not complete and not red:
		reason = "Didn't finish"
	return {
		"lane": index,
		"total_s": slip.reaction_time_s() + slip.quarter_et_s() if complete else INF,
		"red_light": red,
		"foul_s": (slip.green_time_s - slip.reference_time_s) - slip.reaction_time_s() if red else 0.0,
		"dnf": not red and not complete,
		"reason": "Red light" if red else reason,
	}


static func rank(lanes: Array[DragRun]) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for i in lanes.size():
		entries.append(entry_for(lanes[i], i))
	return rank_entries(entries)


static func rank_entries(entries: Array) -> Array[Dictionary]:
	var sorted := entries.duplicate()
	sorted.sort_custom(_better)
	var out: Array[Dictionary] = []
	for i in sorted.size():
		var e: Dictionary = sorted[i].duplicate()
		e.place = i + 1
		out.append(e)
	return out


static func _group(e: Dictionary) -> int:
	if e.red_light:
		return 1
	if e.dnf:
		return 2
	return 0


static func _better(a: Dictionary, b: Dictionary) -> bool:
	var ga := _group(a)
	var gb := _group(b)
	if ga != gb:
		return ga < gb
	if ga == 0 and a.total_s != b.total_s:
		return a.total_s < b.total_s
	if ga == 1 and a.foul_s != b.foul_s:
		return a.foul_s < b.foul_s
	return a.lane < b.lane
