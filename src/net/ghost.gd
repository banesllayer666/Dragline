class_name Ghost
extends RefCounted
## A complete quarter-mile pass as data: its times, the car and look, and 20 samples a second of where the
## car was and how fast. Kept on the friends ladder and replayed by GhostRun.
## {"name", "et", "rt" (leaving the beam, from green), "mph", "car" (spec), "look", "fit" (tyre and wheel parts, as
## WheelArt.clean_fit), "start" (launch, from green), "front0" (car's front at launch), "d" (metres since launch),
## "v" (mph)}

const CLASSES: PackedStringArray = ["Street", "Sport", "Open"]
## Upper limits in hp per tonne; anything above is Open.
const STREET_MAX := 375.0  ## every everyday car is Street as it leaves the factory
const SPORT_MAX := 520.0
const MAX_SAMPLES := 1300


static func power_index(spec: CarSpec) -> float:
	var nos := spec.nos_hp
	for hp in spec.nos_hp_by_gear:
		nos = maxf(nos, hp)
	return (CarBuild.peak_hp(spec) + nos) / maxf(spec.mass_kg, 1.0) * 1000.0


static func car_class(spec: CarSpec) -> String:
	var i := power_index(spec)
	return "Street" if i < STREET_MAX else ("Sport" if i < SPORT_MAX else "Open")


## When the run left the beam, counted from green (negative = red light).
static func from_green_s(run: DragRun) -> float:
	return run.timeslip.reaction_time_s() + run.tree.reference_time_s() - run.tree.green_time_s()


## The ghost of a finished quarter-mile, or {} (another distance, not finished, red light).
static func from_run(run: DragRun, look: Livery, fit: Array = ["", ""]) -> Dictionary:
	if run == null or run.tree == null or run.timeslip == null or run.finish_m != Timeslip.QUARTER_M \
			or not run.timeslip.is_complete() or from_green_s(run) < 0.0 or run.data_log.size() < 10:
		return {}
	var d := []
	var v := []
	for i in run.data_log.size():
		d.append(snappedf(run.data_log.distance_m[i], 0.01))
		v.append(snappedf(run.data_log.speed_mph[i], 0.1))
	var green := run.tree.green_time_s()
	return {"name": "", "et": run.timeslip.et_s(), "rt": from_green_s(run),
		"mph": run.timeslip.mph(), "car": NetProtocol.spec_to_dict(Trouble.without(run.car.spec)), "look": look.to_dict(), "fit": WheelArt.clean_fit(fit),
		"start": run.launch_time_s() - green, "front0": run.launch_front_m(), "d": d, "v": v}


## A ghost from a file or the network with every field checked, or {}.
static func clean(g) -> Dictionary:
	if not (g is Dictionary):
		return {}
	for k in ["et", "rt", "mph", "start", "front0"]:
		if not NetProtocol.is_number(g.get(k)):
			return {}
	if NetProtocol.check_result({"dnf": false, "red_light": false, "rt": maxf(0.0, float(g.rt)), "et": g.et, "mph": g.mph}) != "" \
			or float(g.rt) < 0.0 or absf(float(g.start)) > 10.0 or absf(float(g.front0)) > 2.0:
		return {}
	var spec := NetProtocol.spec_from_dict(g.get("car"))
	if spec == null or not (g.get("d") is Array) or not (g.get("v") is Array):
		return {}
	if g.d.size() != g.v.size() or g.d.size() < 10 or g.d.size() > MAX_SAMPLES:
		return {}
	var last := 0.0
	for i in g.d.size():
		if not NetProtocol.is_number(g.d[i]) or not NetProtocol.is_number(g.v[i]) or float(g.d[i]) < last or float(g.d[i]) > 1000.0 or absf(float(g.v[i])) > 1000.0:
			return {}
		last = float(g.d[i])
	spec.mishap = 0.0  # what the car can do, not what happened to it
	var d: Array = g.d.map(func(x): return snappedf(float(x), 0.01))  # as from_run writes them: no digits that only take room
	var v: Array = g.v.map(func(x): return snappedf(float(x), 0.1))
	return {"name": str(g.get("name", "")).left(16), "et": float(g.et), "rt": float(g.rt), "mph": float(g.mph), "car": NetProtocol.spec_to_dict(spec),
		"look": Livery.from_dict(g.get("look")).to_dict(), "fit": WheelArt.clean_fit(g.get("fit")), "start": float(g.start), "front0": float(g.front0), "d": d, "v": v}
