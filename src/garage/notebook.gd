class_name Notebook
extends RefCounted
## The notebook that lies in the car: every timed pass with the night it was on, the settings it was run with and what went
## wrong. It is part of the car's save data (CarBuild.notebook, CarSave), so it goes along when the car is stored, sold or won.
## An entry: {"day" (0 = no calendar), "venue", "air", "track", "wet", "street", "tyre" (°C at the launch), "finish" (m), "s18",
## "s201", "s402" (s; 0 = past the line), "et", "mph", "wrong": [texts], "by" (who drove, "" = you), "tune": {field: value, only what isn't the default},
## "swapped": [part ids fitted since the pass before, "-slot" for what came off]}; the newest one also has "parts": {slot: id}.
## With gears to shift and you at the wheel also "row": [perfect shifts in a row, perfect ones, all] (ShiftRow).

const KEEP := 60
const DISTANCES := [Timeslip.EIGHTH_M, Timeslip.QUARTER_M, Timeslip.HALF_M, Timeslip.MILE_M]
const MAX_WRONG := 4
const TEXT_LEN := 60
## Shorter than this isn't worth writing down.
const SPIN_S := 0.4

## A setting's name, its unit and how it is written.
const WORDS := {"afr": ["Air / fuel", "", "%.1f"], "ignition_adv_deg": ["Ignition advance", "°", "%+.0f"], "boost_psi": ["Boost", " bar", "%.2f"],
	"final_drive": ["Final drive", "", "%.2f"], "launch_rpm": ["Launch at", " rpm", "%.0f"], "rev_limiter_rpm": ["Rev limiter", " rpm", "%.0f"],
	"shift_light_rpm": ["Shift light", " rpm", "%.0f"], "tyre_pressure_psi": ["Tyres", " bar", "%.2f"], "ballast_kg": ["Ballast", " kg", "%.0f"],
	"front_shock": ["Front shock", "", "%.0f"], "rear_shock": ["Rear shock", "", "%.0f"], "stall_rpm": ["Stall speed", " rpm", "%.0f"],
	"traction_control": ["Traction control", "%", "%.0f"], "fuel": ["Fuel", "", ""], "front_rebound": ["Front rebound", "", "%.0f"],
	"rear_rebound": ["Rear rebound", "", "%.0f"], "wheelie_bar": ["Wheelie bar height", "", "%.0f"],
	"gear_ratios": ["Gear %d", "", "%.2f"], "boost_by_gear": ["Boost in gear %d", "%", "%.0f"], "timing_by_gear": ["Ignition out in gear %d", "°", "%.0f"],
	"nos_jets_hp": ["Nitrous stage %d", " hp", "%.0f"], "nos_stage_from_gear": ["Stage %d from gear", "", "%.0f"]}
## Kept as a share, read as a percentage.
const SHARES: PackedStringArray = ["traction_control", "boost_by_gear"]


## Writes a pass down, if it got to the line. `night` = the conditions it ran in, `venue` = where, `by` = a hired driver's name.
static func write(b: CarBuild, run: DragRun, night: Conditions, venue := "", day := 0, by := "") -> void:
	if run == null or run.timeslip == null or not run.timeslip.is_complete():
		return
	var slip := run.timeslip
	var c := night if night != null else Conditions.standard()
	var parts := {}
	for slot in b.parts:
		parts[slot] = b.parts[slot].id
	var e := {"day": day, "venue": venue, "air": snappedf(c.air_c, 0.5), "track": snappedf(c.track_c, 0.5), "wet": c.wet, "street": not c.prepped,
		"tyre": roundf(run.launch_tyre_c), "finish": run.finish_m, "s18": snappedf(slip.sixty_ft_s(), 0.001),
		"s201": snappedf(maxf(0.0, slip.eighth_et_s()), 0.001), "s402": snappedf(maxf(0.0, slip.quarter_et_s()), 0.001), "et": snappedf(slip.et_s(), 0.001), "mph": snappedf(slip.mph(), 0.1), "wrong": went_wrong(run), "by": by.left(TEXT_LEN), "tune": short_tune(b.clamped_tune()), "swapped": [], "parts": parts}
	if by == "" and not ShiftRow.note(run).is_empty():
		e["row"] = ShiftRow.note(run)
	var book := b.notebook.duplicate()
	if not book.is_empty():
		var before: Dictionary = book[-1].duplicate()
		e.swapped = _swapped(before.get("parts", parts), parts)
		before.erase("parts")  # only the newest one has to know them all
		book[-1] = before
	book.append(e)
	if book.size() > KEEP:
		book.remove_at(_oldest(book))
	b.notebook = book


## The one to make room with: the oldest, but never the best time over its distance.
static func _oldest(book: Array) -> int:
	for i in book.size():
		for other in book:
			if other.finish == book[i].finish and other.et < book[i].et:
				return i
	return 0


static func _swapped(was: Dictionary, now: Dictionary) -> Array:
	var out := []
	for slot in Part.SLOTS:
		if now.has(slot) and now[slot] != was.get(slot):
			out.append(now[slot])
		elif was.has(slot) and not now.has(slot):
			out.append("-" + slot)
	return out


## What to tell about a pass, in a few words each; the first four.
static func went_wrong(run: DragRun) -> Array:
	var out := []
	if run.timeslip != null and run.timeslip.red_light():
		out.append("Red light")
	for e in run.data_log.events:
		out.append(str(e.text).left(TEXT_LEN))
	var spin := run.data_log.wheelspin.count(true) / DataLog.SAMPLE_HZ
	var air := run.data_log.wheelie.count(true) / DataLog.SAMPLE_HZ
	if spin >= SPIN_S:
		out.append("Wheelspin for %.1f s" % spin)
	if air >= SPIN_S:
		out.append("Front wheels up for %.1f s" % air)
	var shifts := {"early": 0, "late": 0, "over_rev": 0}
	for s in run.car.shift_log:
		if shifts.has(s.quality):
			shifts[s.quality] += 1
	if shifts.early > 0:
		out.append("Shifted too early: %d times" % shifts.early if shifts.early > 1 else "Shifted too early once")
	if shifts.late + shifts.over_rev > 0:
		out.append("Shifted too late: %d times" % (shifts.late + shifts.over_rev) if shifts.late + shifts.over_rev > 1 else "Shifted too late once")
	return out.slice(0, MAX_WRONG)


## What goes along when the car is at stake: the best pass over every distance and the newest ones. (The whole book would be too
## big to send, and a server would have to keep it.)
const BRIEF := 10


static func in_brief(book: Array) -> Array:
	var best := {}
	for i in book.size():
		var d: float = book[i].finish
		if not best.has(d) or book[i].et < book[best[d]].et:
			best[d] = i
	var out := []
	for i in book.size():
		if i >= book.size() - BRIEF or best.values().has(i):
			out.append(book[i])
	return out


# --- settings -------------------------------------------------------------------

## A tune as it is kept: only what isn't the default, rounded.
static func short_tune(t: Tune) -> Dictionary:
	var usual := Tune.new()
	var out := {}
	for f in Tune.FIELDS:
		var v = t.get(f)
		if v is PackedFloat32Array or v is PackedInt32Array:
			if not v.is_empty():
				out[f] = Array(v).map(func(x): return snappedf(x, 0.001) if x is float else x)
		elif v != usual.get(f):
			out[f] = snappedf(v, 0.001) if v is float else v
	return out


static func tune_of(e: Dictionary) -> Tune:
	var t := Tune.new()
	for f in e.tune:
		var v = e.tune[f]
		if v is Array:
			t.set(f, PackedInt32Array(v) if t.get(f) is PackedInt32Array else PackedFloat32Array(v))
		else:
			t.set(f, v)
	return t


## Puts the settings of a pass back, inside what the fitted parts allow now. Returns whether all of them still fit.
static func use(b: CarBuild, e: Dictionary) -> bool:
	b.tune = tune_of(e)
	b.apply_clamp()
	return short_tune(b.tune).hash() == e.tune.hash()


## A setting in words: "4500 rpm", "best", "Race fuel".
static func value_text(f: String, v: float) -> String:
	if f == "fuel":
		return AdvancedPage.fuel_name(int(v))
	if f == "tyre_pressure_psi" and v == 0.0:
		return "best"
	if f == "ignition_adv_deg" and v == 0.0:
		return "0°"
	var w: Array = WORDS[f]
	if f.ends_with("_psi"):
		v = Units.bar(v)
	return w[2] % (v * 100.0 if SHARES.has(f) else v) + w[1]


## The quickest time over that distance with the parts the car has now: the passes since the last change of parts. INF when none.
static func best_now(b: CarBuild, finish_m: float) -> float:
	var book: Array = b.notebook
	if book.is_empty():
		return INF
	var now := {}
	for slot in b.parts:
		now[slot] = b.parts[slot].id
	if book[-1].get("parts", {}) != now:
		return INF
	var best := INF
	for i in range(book.size() - 1, -1, -1):
		var e: Dictionary = book[i]
		if absf(float(e.get("finish", 0.0)) - finish_m) < 1.0 and float(e.get("et", 0.0)) > 0.0:
			best = minf(best, float(e.et))
		if not (e.get("swapped", []) as Array).is_empty():
			break
	return best


## What was changed for pass `i` since the one before: ["Launch at 4500 rpm (was 4800 rpm)", "Fitted: Race camshaft", ...].
static func changes(book: Array, i: int) -> Array[String]:
	var out: Array[String] = []
	if i <= 0 or i >= book.size():
		return out
	for id in book[i].swapped:
		if id.begins_with("-"):
			out.append("Taken off: " + PartText.slot(id.substr(1)))
		else:
			var p := PartCatalog.get_part(id)
			if p != null:
				out.append("Fitted: " + p.display_name)
	var now := tune_of(book[i])
	var was := tune_of(book[i - 1])
	for f in Tune.FIELDS:
		var a = now.get(f)
		var z = was.get(f)
		if a is PackedFloat32Array or a is PackedInt32Array:
			if a.size() != z.size():
				continue  # another gearbox or kit: said above
			for k in a.size():
				_change(out, f, WORDS[f][0] % (k + 1), float(a[k]), float(z[k]))
		else:
			_change(out, f, WORDS[f][0], float(a), float(z))
	return out


static func _change(out: Array[String], f: String, what: String, now: float, was: float) -> void:
	if absf(now - was) > 0.0005:
		out.append("%s: %s" % [Lang.t(what), Lang.t("%s (was %s)" % [value_text(f, now), value_text(f, was)])])


## The settings that matter most, each "name value".
static func in_short(e: Dictionary) -> Array[String]:
	var t := tune_of(e)
	var out: Array[String] = []
	for f in ["launch_rpm", "shift_light_rpm", "final_drive", "boost_psi", "afr", "ignition_adv_deg", "tyre_pressure_psi", "front_shock", "rear_shock", "ballast_kg"] + Array(Tune.ADVANCED):
		var v = t.get(f)
		if v is PackedFloat32Array or v is PackedInt32Array:
			continue
		if f in ["boost_psi", "ballast_kg", "stall_rpm", "traction_control", "fuel"] and float(v) == 0.0:
			continue
		if f in ["front_shock", "rear_shock", "front_rebound", "rear_rebound", "wheelie_bar"] and v == 5:
			continue
		out.append("%s %s" % [Lang.t(WORDS[f][0]), Lang.t(value_text(f, float(v)))])
	return out


# --- order ------------------------------------------------------------------------

## The places of the passes in `book`, newest first, or the quickest first (the distance run last comes first).
static func order(book: Array, best_first: bool) -> Array:
	var out := range(book.size() - 1, -1, -1)
	if best_first and not book.is_empty():
		var now: float = book[-1].finish
		out.sort_custom(func(a, b):
			var x: Dictionary = book[a]
			var y: Dictionary = book[b]
			if x.finish != y.finish:
				return x.finish == now or (y.finish != now and x.finish < y.finish)
			return x.et < y.et if x.et != y.et else a > b)
	return out


# --- saved data ---------------------------------------------------------------------

## Whatever was in the save: what can be read of it is kept, in full and in range; the rest is left out.
static func clean(raw) -> Array:
	var out := []
	if not (raw is Array):
		return out
	for d in raw.slice(-KEEP):
		var e := _clean_entry(d)
		if not e.is_empty():
			out.append(e)
	for i in out.size() - 1:
		out[i].erase("parts")
	return out


static func _clean_entry(d) -> Dictionary:
	if not (d is Dictionary) or _num(d, "et", 0.0, 100.0) <= 0.0:
		return {}
	var finish := 0.0
	for m in DISTANCES:
		if absf(_num(d, "finish", 0.0, 2000.0) - m) < 0.01:
			finish = m
	if finish == 0.0:
		return {}
	var e := {"day": int(_num(d, "day", 0.0, 1000000.0)), "venue": _text(d.get("venue")), "air": _num(d, "air", -60.0, 80.0), "track": _num(d, "track", -60.0, 120.0),
		"wet": d.get("wet") is bool and d.wet, "street": d.get("street") is bool and d.street, "tyre": _num(d, "tyre", -60.0, 250.0), "finish": finish, "s18": _num(d, "s18", 0.0, 100.0),
		"s201": _num(d, "s201", 0.0, 100.0), "s402": _num(d, "s402", 0.0, 100.0), "et": _num(d, "et", 0.0, 100.0), "mph": _num(d, "mph", 0.0, 1000.0), "wrong": [], "by": _text(d.get("by")), "tune": _clean_tune(d.get("tune")), "swapped": []}
	if d.get("wrong") is Array:
		for w in d.wrong.slice(0, MAX_WRONG):
			if w is String and w != "":
				e.wrong.append(_text(w))
	if d.get("swapped") is Array:
		for id in d.swapped.slice(0, Part.SLOTS.size()):
			if id is String and (PartCatalog.get_part(id) != null or (id.begins_with("-") and Part.SLOTS.has(id.substr(1)))):
				e.swapped.append(id)
	var row := ShiftRow.clean(d.get("row"))
	if not row.is_empty():
		e["row"] = row
	if d.get("parts") is Dictionary:
		e["parts"] = {}
		for slot in Part.SLOTS:
			if d.parts.get(slot) is String and PartCatalog.get_part(d.parts[slot]) != null:
				e.parts[slot] = d.parts[slot]
	return e


## The settings of an entry that this version knows and that are what they should be.
static func _clean_tune(d) -> Dictionary:
	var out := {}
	if not (d is Dictionary):
		return out
	var usual := Tune.new()
	for f in Tune.FIELDS:
		if not d.has(f):
			continue
		var like = usual.get(f)
		var v = d[f]
		if like is PackedFloat32Array or like is PackedInt32Array:
			if v is Array and v.size() <= NetProtocol.MAX_GEARS and v.all(func(x): return NetProtocol.is_number(x) and absf(x) < 100000.0):
				out[f] = v.map(func(x): return int(x) if like is PackedInt32Array else float(x))
		elif NetProtocol.is_number(v) and absf(v) < 100000.0:
			out[f] = int(v) if like is int else float(v)
	return out


static func _num(d: Dictionary, k: String, lo: float, hi: float) -> float:
	return clampf(float(d[k]), lo, hi) if NetProtocol.is_number(d.get(k)) else 0.0


static func _text(v) -> String:
	return v.left(TEXT_LEN) if v is String else ""
