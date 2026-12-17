class_name ShiftRow
extends RefCounted
## Perfect shifts in a row: counted from the car's own list of gear changes (CarSim.shift_log). It is only for the pleasure of
## it: no money, and nothing in the race knows about it.


## {"now": in a row at this moment, "best": most in a row, "good": perfect ones, "of": all that counted}. A gear counts the first
## time you get to it, so going down and up again earns nothing; going down ends the row.
static func of(log: Array) -> Dictionary:
	var out := {"now": 0, "best": 0, "good": 0, "of": 0}
	var top := 1
	for s in log:
		if s.quality == "down":
			out.now = 0
			continue
		if int(s.to_gear) <= top:
			continue
		top = int(s.to_gear)
		out.of += 1
		if s.quality == "perfect":
			out.good += 1
			out.now += 1
			out.best = maxi(out.best, out.now)
		else:
			out.now = 0
	return out


## How a pass keeps it in the notebook: [best, good, of], [] with nothing to shift.
static func note(run: DragRun) -> Array:
	var r := of(run.car.shift_log)
	return [r.best, r.good, r.of] if r.of > 0 else []


## The same from a save, [] when it can't be.
static func clean(raw) -> Array:
	if not (raw is Array) or raw.size() != 3 or not raw.all(func(x): return Career._num(x)):
		return []
	var best := int(raw[0])
	var good := int(raw[1])
	var all := int(raw[2])
	return [best, good, all] if best >= 0 and best <= good and good <= all and all >= 1 and all <= NetProtocol.MAX_GEARS else []


## A notebook entry's shifts in words, "" without any.
static func words(e: Dictionary) -> String:
	if not e.has("row"):
		return ""
	return "%d of %d good shifts, %d in a row" % [e.row[1], e.row[2], e.row[0]] if int(e.row[0]) > 1 else "%d of %d good shifts" % [e.row[1], e.row[2]]
