class_name CarSave
extends RefCounted
## One car as saved data: model, parts and their lines, tune, wear, faults and paint. Used for the car
## being driven, the cars stored in a career's garage and cars for sale.


static func to_dict(build: CarBuild, livery: Livery) -> Dictionary:
	var parts := {}
	for slot in build.parts:
		parts[slot] = build.parts[slot].id
	var faults := []
	for f in build.faults:
		faults.append({"id": f.id, "diagnosed": f.diagnosed, "at_m": f.at_m})
	var d := {"model": build.model.id, "parts": parts, "lines": build.lines.duplicate(), "tune": build.tune.to_dict(),
		"wear": build.wear.duplicate(), "faults": faults, "livery": livery.to_dict(), "km": build.km, "warranty_day": build.warranty_day, "origin": build.origin}
	if build.shell > 0.0:
		d["shell"] = build.shell
	if build.apart:
		d["apart"] = true
	if not build.plugs.is_empty():
		d["plugs"] = build.plugs.duplicate()
	if not build.honours.is_empty():
		d["honours"] = build.honours.duplicate(true)
	if not build.notebook.is_empty():
		d["notebook"] = build.notebook.duplicate()
	d.livery.erase("wins")
	if build.wins > 0:
		d["wins"] = build.wins
		d["fame"] = build.fame
		d.livery["wins"] = build.wins  # the marks on its side count them
	return d


## The car of `d` (to_dict) as it is put up against a friend's: with its notebook in brief.
static func for_stake(d: Dictionary) -> Dictionary:
	var out := d.duplicate()
	if out.get("notebook") is Array:
		out["notebook"] = Notebook.in_brief(out.notebook)
	return out


## The car in `d`, or null if its model, parts or tune can't be used.
static func parse(d) -> CarBuild:
	if not (d is Dictionary):
		return null
	var m := CarCatalog.get_model(d.get("model"))
	if m == null or not (d.get("parts") is Dictionary) or not (d.get("tune") is Dictionary):
		return null
	var b := CarBuild.new()
	b.model = m
	b.tune = Tune.new()
	for slot in d.parts:
		var part := PartCatalog.get_part(str(d.parts[slot]))
		if part == null or part.slot != slot:
			return null
		b.parts[slot] = PartCatalog.equivalent(part, m)
	for slot in Part.SLOTS:
		if not b.parts.has(slot) and not CarBuild.OPTIONAL_SLOTS.has(slot):
			return null
	if d.get("lines") is Dictionary:
		for slot in d.lines:
			if b.parts.has(slot):
				b.set_line(slot, d.lines[slot])
	for field in Tune.FIELDS:
		if not d.tune.has(field):
			continue
		var v = d.tune[field]
		var current = b.tune.get(field)
		if current is PackedFloat32Array or current is PackedInt32Array:
			if not (v is Array):
				return null
			b.tune.set(field, PackedFloat32Array(v) if current is PackedFloat32Array else PackedInt32Array(v))
		elif current is int:
			if not (v is float or v is int):
				return null
			b.tune.set(field, int(v))
		elif current is float:
			if not (v is float or v is int):
				return null
			b.tune.set(field, float(v))
	if not d.tune.has("fuel") and b.parts.has("power_adder"):  # tuned before engines could knock: just on the safe side
		b.tune.boost_psi = minf(b.tune.boost_psi, Knock.safe_boost(b, Conditions.standard(), false))
	_parse_wear_and_faults(b, d)
	b.apply_clamp()
	b.notebook = Notebook.clean(d.get("notebook"))
	b.honours = RoadWeek.clean_cups(d.get("honours")).slice(-20)  # a car can come from a friend, so it has a size
	CarWins.parse(b, d)
	return b


## The same car again, to try things on. Its notebook stays with the real one.
static func twin(b: CarBuild) -> CarBuild:
	var d := to_dict(b, Livery.new())
	d.erase("notebook")
	return parse(d)


## Wear clamped to 0..100 for fitted slots; faults kept only if known (where clamped to the strip).
static func _parse_wear_and_faults(b: CarBuild, d: Dictionary) -> void:
	var w = d.get("wear")
	if w is Dictionary:
		for slot in w:
			var v = w[slot]
			if b.parts.has(slot) and (v is float or v is int) and is_finite(float(v)):
				b.wear[slot] = clampf(float(v), 0.0, 100.0)
	for k in ["km", "warranty_day"]:  # cars from before version 0.9 have neither
		var v = d.get(k)
		if (v is float or v is int) and is_finite(float(v)):
			b.set(k, clampi(int(v), 0, CarAge.MAX_KM))
	if d.get("origin") in ["new", "classified", "junkyard", "hot", "papered"]:
		b.origin = d.origin
	b.apart = d.get("apart") is bool and d.apart
	b.plugs = Plugs.clean(d.get("plugs"))
	var shell = d.get("shell")
	if (shell is float or shell is int) and is_finite(float(shell)):
		b.shell = clampf(float(shell), 0.0, 100.0)
	var fl = d.get("faults")
	if not (fl is Array):
		return
	for f in fl:
		if not (f is Dictionary) or not (f.get("id") is String) or FaultCatalog.get_fault(f.id) == null:
			continue
		var at = f.get("at_m")
		var at_m := clampf(float(at), 0.0, Timeslip.QUARTER_M) if (at is float or at is int) and is_finite(float(at)) else Timeslip.QUARTER_M * 0.5
		b.add_fault(f.id, at_m)
		b.faults[-1].diagnosed = f.get("diagnosed") is bool and f.diagnosed
