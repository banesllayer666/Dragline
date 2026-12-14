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
		"total_s": slip.reaction_time_s() + slip.et_s() if complete else INF,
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


# --- dial-in (handicap) brackets ----------------------------------------------

## Racers dial a little quicker than they expect to run (running under the dial is a breakout).
const DIAL_MARGIN := -0.03

## Tree start offsets: the biggest dial leaves first, each other lane later by the difference.
static func dial_delays(dials: Array) -> Array[float]:
	var out: Array[float] = []
	var slowest := 0.0
	for d in dials:
		slowest = maxf(slowest, float(d))
	for d in dials:
		out.append(slowest - float(d))
	return out


## Ranks a handicap race: clean runs by who reached the line first (delay + reaction + ET), then
## breakouts (ET under the dial; smaller breakout first), then red lights, then no-finishes.
static func rank_dial_in(lanes: Array[DragRun], dials: Array, delays: Array) -> Array[Dictionary]:
	var entries := []
	for i in lanes.size():
		var e := entry_for(lanes[i], i)
		var slip := lanes[i].timeslip
		var clean: bool = not e.dnf and not e.red_light
		e.dial = float(dials[i])
		e.at_line = float(delays[i]) + slip.reaction_time_s() + slip.et_s() if clean else INF
		e.breakout = maxf(0.0, e.dial - slip.et_s()) if clean else 0.0
		e.et = slip.et_s() if clean else -1.0
		if clean:
			e.total_s = e.at_line
		if e.breakout > 0.0:
			e.reason = "Breakout (-%.3f)" % e.breakout
		entries.append(e)
	return rank_dial_in_entries(entries)


static func rank_dial_in_entries(entries: Array) -> Array[Dictionary]:
	var sorted := entries.duplicate()
	sorted.sort_custom(_better_dial)
	var out: Array[Dictionary] = []
	for i in sorted.size():
		var e: Dictionary = sorted[i].duplicate()
		e.place = i + 1
		out.append(e)
	return out


static func _dial_group(e: Dictionary) -> int:
	if e.dnf:
		return 3
	if e.red_light:
		return 2
	if e.breakout > 0.0:
		return 1
	return 0


static func _better_dial(a: Dictionary, b: Dictionary) -> bool:
	var ga := _dial_group(a)
	var gb := _dial_group(b)
	if ga != gb:
		return ga < gb
	if ga == 0 and a.at_line != b.at_line:
		return a.at_line < b.at_line
	if ga == 1 and a.breakout != b.breakout:
		return a.breakout < b.breakout
	if ga == 2 and a.foul_s != b.foul_s:
		return a.foul_s < b.foul_s
	return a.lane < b.lane
