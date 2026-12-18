class_name NetProtocol
extends RefCounted
## Online messages: one JSON object per WebSocket text frame, its type in "t". Also the car
## snapshot (a CarSpec as plain JSON) and a sanity check for reported results.

## Content + physics version: only matching builds can race each other.
const VERSION := "rg-0.19"
const DEFAULT_PORT := 7777


## What this build says it speaks. A preview (tools/build.ps1 -Preview) is never let in by a stable server, nor the other way round:
## a career that is only tried out must not race for somebody's real car.
static func version(preview := Preview.on()) -> String:
	return VERSION + ("-preview" if preview else "")


const FLOAT_FIELDS: PackedStringArray = ["mass_kg", "idle_rpm", "rev_limiter_rpm", "shift_light_rpm",
	"launch_rpm", "final_drive", "drivetrain_efficiency", "shift_time_s", "tyre_radius_m", "tyre_grip",
	"rear_weight_fraction", "cg_height_m", "wheelbase_m", "drag_area_m2", "rolling_resistance", "nos_hp",
	"nos_capacity_s", "nos_min_rpm", "clutch_lock_rpm_s", "weight_transfer_mult", "boost_psi", "spool_rpm",
	"afr", "air_density", "misfire_rpm", "cutout_at_m", "break_at_m", "drive", "handling", "clutch_nm",
	"rigidity_nm", "track_c", "tyre_opt_c", "tyre_window_c",
	"wheel_inertia_kg", "automatic", "stall_rpm", "converter_mult", "traction_control", "engine_c", "exhaust_open", "bar_height", "settle_rate", "knock_room", "hold_rate", "track_grip", "lane_grip", "bump_at_m",
	"mishap", "mishap_at_m", "mishap_strength"]
const FLOAT_ARRAY_FIELDS: PackedStringArray = ["gear_ratios", "nos_hp_by_gear", "boost_by_gear", "torque_by_gear"]


static func encode(msg: Dictionary) -> String:
	# Full precision so a car snapshot reproduces the exact same run on the other side.
	return JSON.stringify(msg, "", false, true)


## The message, or {} unless `text` is a JSON object with a String "t".
static func decode(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	var d = json.data
	if not (d is Dictionary) or not (d.get("t") is String):
		return {}
	return d


static func spec_to_dict(spec: CarSpec) -> Dictionary:
	var d := {"display_name": spec.display_name, "wheelie_bars": spec.wheelie_bars,
		"break_reason": spec.break_reason, "nos_disabled": spec.nos_disabled}
	for f in FLOAT_FIELDS:
		d[f] = spec.get(f)
	for f in FLOAT_ARRAY_FIELDS:
		var arr := []
		for v in spec.get(f):
			arr.append(v)
		d[f] = arr
	var curve := []
	for p in spec.torque_curve:
		curve.append([p.x, p.y])
	d["torque_curve"] = curve
	return d


## What each number of a car may be, with room to spare: anything else is refused (a rev limit of a million million would
## keep the server counting for ever).
const LIMITS := {
	"mass_kg": [150.0, 8000.0], "idle_rpm": [100.0, 5000.0], "rev_limiter_rpm": [1000.0, 20000.0], "shift_light_rpm": [0.0, 25000.0],
	"launch_rpm": [0.0, 20000.0], "final_drive": [0.3, 20.0], "drivetrain_efficiency": [0.1, 1.0], "shift_time_s": [0.0, 5.0],
	"tyre_radius_m": [0.1, 1.5], "tyre_grip": [0.01, 12.0], "rear_weight_fraction": [0.01, 0.99], "cg_height_m": [0.0, 3.0], "wheelbase_m": [0.5, 12.0],
	"drag_area_m2": [0.0, 10.0], "rolling_resistance": [0.0, 1.0], "nos_hp": [0.0, 3000.0], "nos_capacity_s": [0.0, 300.0], "nos_min_rpm": [0.0, 25000.0],
	"clutch_lock_rpm_s": [0.0, 1000000.0], "weight_transfer_mult": [0.0, 20.0], "boost_psi": [0.0, 200.0], "spool_rpm": [-5000.0, 25000.0],
	"afr": [1.0, 40.0], "air_density": [0.3, 3.0], "misfire_rpm": [0.0, 25000.0], "cutout_at_m": [-10.0, 100000.0], "break_at_m": [-10.0, 100000.0],
	"drive": [0.0, 2.0], "handling": [0.0, 1.0], "clutch_nm": [1.0, 10000000.0],
	"rigidity_nm": [50.0, 1000000000.0], "track_c": [-60.0, 120.0], "tyre_opt_c": [0.0, 250.0], "tyre_window_c": [0.5, 100.0],
	"wheel_inertia_kg": [20.0, 1000.0], "automatic": [0.0, 1.0], "stall_rpm": [0.0, 12000.0], "converter_mult": [1.0, 4.0], "traction_control": [0.0, 1.0],
	"engine_c": [-60.0, 250.0], "exhaust_open": [0.0, 1.0], "bar_height": [0.0, 1.0], "settle_rate": [0.1, 5.0], "knock_room": [-100.0, 100.0],
	"hold_rate": [0.1, 5.0], "track_grip": [0.1, 2.0], "lane_grip": [0.5, 1.5], "bump_at_m": [0.0, 1000.0],
	"mishap": [0.0, 9.0], "mishap_at_m": [-10.0, 2000.0], "mishap_strength": [0.0, 1.0],
}
## Shares of what the engine gives; a car's class doesn't look at them, so more than all of it would be a way around it.
const SHARES: PackedStringArray = ["boost_by_gear", "torque_by_gear"]
const MAX_CURVE := 256
const MAX_GEARS := 12


static func _within(f: String, v: float) -> bool:
	return not LIMITS.has(f) or (v >= LIMITS[f][0] and v <= LIMITS[f][1])


## A run saved by an earlier version lacks what cars have learnt since: they get what makes no difference. Only for our own
## files; a car that comes over the network has to be complete.
static func fill_old(car) -> void:
	if car is Dictionary:
		var usual := CarSpec.new()
		for f in ["rigidity_nm", "track_c", "tyre_opt_c", "tyre_window_c", "wheel_inertia_kg", "automatic", "stall_rpm", "converter_mult",
				"traction_control", "engine_c", "exhaust_open", "bar_height", "settle_rate", "knock_room", "hold_rate", "track_grip", "lane_grip", "bump_at_m",
				"mishap", "mishap_at_m", "mishap_strength"]:
			if not car.has(f):
				car[f] = usual.get(f)
		for f in ["boost_by_gear", "torque_by_gear"]:
			if not car.has(f):
				car[f] = []


## A CarSpec from a snapshot, or null when anything is missing, mistyped or impossible.
static func spec_from_dict(d) -> CarSpec:
	if not (d is Dictionary):
		return null
	var s := CarSpec.new()
	if not (d.get("display_name") is String) or not (d.get("wheelie_bars") is bool):
		return null
	s.display_name = d.display_name.left(40)
	if not (d.get("break_reason") is String) or not (d.get("nos_disabled") is bool):
		return null
	s.wheelie_bars = d.wheelie_bars
	s.break_reason = d.break_reason.left(32)
	s.nos_disabled = d.nos_disabled
	for f in FLOAT_FIELDS:
		if not is_number(d.get(f)) or not _within(f, float(d[f])):
			return null
		s.set(f, float(d[f]))
	for f in FLOAT_ARRAY_FIELDS:
		var arr = d.get(f)
		if not (arr is Array) or arr.size() > MAX_GEARS:
			return null
		var packed := PackedFloat32Array()
		for v in arr:
			if not is_number(v) or float(v) < 0.0 or float(v) > (1.0 if SHARES.has(f) else 3000.0):
				return null
			packed.append(float(v))
		s.set(f, packed)
	var curve = d.get("torque_curve")
	if not (curve is Array) or curve.is_empty() or curve.size() > MAX_CURVE:
		return null
	var points := PackedVector2Array()
	for p in curve:
		if not (p is Array) or p.size() != 2 or not is_number(p[0]) or not is_number(p[1]) or absf(float(p[0])) > 30000.0 or absf(float(p[1])) > 20000.0:
			return null
		if not points.is_empty() and float(p[0]) <= points[points.size() - 1].x:
			return null
		points.append(Vector2(float(p[0]), float(p[1])))
	s.torque_curve = points
	if s.gear_ratios.is_empty() or s.mass_kg <= 0.0 or s.tyre_radius_m <= 0.0:
		return null
	return s


## A car's state as it is passed on to the others: only its six fields, in range, and "m" once it has broken down. Or {}.
static func clean_state(s) -> Dictionary:
	if not (s is Dictionary) or not ["f", "v", "w", "p"].all(func(k): return is_number(s.get(k))) or not (s.get("sp") is bool) or not (s.get("n") is bool):
		return {}
	if float(s.f) < -50.0 or float(s.f) > 5000.0 or absf(float(s.v)) > 400.0 or absf(float(s.w)) > 600.0 or absf(float(s.p)) > 100.0:
		return {}
	var out := {"f": s.f, "v": s.v, "w": s.w, "sp": s.sp, "n": s.n, "p": s.p}
	if s.get("m") is bool and s.m:
		out["m"] = true
	return out


## "" when a reported result is plausible, else why not. Finishers need 0 ≤ rt ≤ 10 s,
## 2 ≤ ET ≤ 60 s and 0 < mph ≤ 400.
static func check_result(d: Dictionary) -> String:
	if not (d.get("dnf") is bool) or not (d.get("red_light") is bool):
		return "Bad result"
	if d.dnf or d.red_light:
		return ""
	for f in ["rt", "et", "mph"]:
		if not is_number(d.get(f)):
			return "Bad result"
	if d.rt < 0.0 or d.rt > 10.0 or d.et < 2.0 or d.et > 60.0 or d.mph <= 0.0 or d.mph > 400.0:
		return "Bad result"
	return ""


static func is_number(v) -> bool:
	return (v is float or v is int) and is_finite(float(v))
