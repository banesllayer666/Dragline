class_name NetProtocol
extends RefCounted
## Online messages: one JSON object per WebSocket text frame, its type in "t". Also the car
## snapshot (a CarSpec as plain JSON) and a sanity check for reported results.

## Content + physics version: only matching builds can race each other.
const VERSION := "rg-0.4"
const DEFAULT_PORT := 7777

const FLOAT_FIELDS: PackedStringArray = ["mass_kg", "idle_rpm", "rev_limiter_rpm", "shift_light_rpm",
	"launch_rpm", "final_drive", "drivetrain_efficiency", "shift_time_s", "tyre_radius_m", "tyre_grip",
	"rear_weight_fraction", "cg_height_m", "wheelbase_m", "drag_area_m2", "rolling_resistance", "nos_hp",
	"nos_capacity_s", "nos_min_rpm", "clutch_lock_rpm_s", "weight_transfer_mult", "boost_psi", "spool_rpm",
	"afr", "air_density", "misfire_rpm", "cutout_at_m", "break_at_m"]
const FLOAT_ARRAY_FIELDS: PackedStringArray = ["gear_ratios", "nos_hp_by_gear"]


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


## A CarSpec from a snapshot, or null when anything is missing, mistyped or impossible.
static func spec_from_dict(d) -> CarSpec:
	if not (d is Dictionary):
		return null
	var s := CarSpec.new()
	if not (d.get("display_name") is String) or not (d.get("wheelie_bars") is bool):
		return null
	s.display_name = d.display_name
	if not (d.get("break_reason") is String) or not (d.get("nos_disabled") is bool):
		return null
	s.wheelie_bars = d.wheelie_bars
	s.break_reason = d.break_reason.left(32)
	s.nos_disabled = d.nos_disabled
	for f in FLOAT_FIELDS:
		if not _is_number(d.get(f)):
			return null
		s.set(f, float(d[f]))
	for f in FLOAT_ARRAY_FIELDS:
		var arr = d.get(f)
		if not (arr is Array):
			return null
		var packed := PackedFloat32Array()
		for v in arr:
			if not _is_number(v):
				return null
			packed.append(float(v))
		s.set(f, packed)
	var curve = d.get("torque_curve")
	if not (curve is Array) or curve.is_empty():
		return null
	var points := PackedVector2Array()
	for p in curve:
		if not (p is Array) or p.size() != 2 or not _is_number(p[0]) or not _is_number(p[1]):
			return null
		if not points.is_empty() and float(p[0]) <= points[points.size() - 1].x:
			return null
		points.append(Vector2(float(p[0]), float(p[1])))
	s.torque_curve = points
	if s.gear_ratios.is_empty() or s.mass_kg <= 0.0 or s.tyre_radius_m <= 0.0:
		return null
	return s


## "" when a reported result is plausible, else why not. Finishers need 0 ≤ rt ≤ 10 s,
## 2 ≤ ET ≤ 60 s and 0 < mph ≤ 400.
static func check_result(d: Dictionary) -> String:
	if not (d.get("dnf") is bool) or not (d.get("red_light") is bool):
		return "Bad result"
	if d.dnf or d.red_light:
		return ""
	for f in ["rt", "et", "mph"]:
		if not _is_number(d.get(f)):
			return "Bad result"
	if d.rt < 0.0 or d.rt > 10.0 or d.et < 2.0 or d.et > 60.0 or d.mph <= 0.0 or d.mph > 400.0:
		return "Bad result"
	return ""


static func _is_number(v) -> bool:
	return (v is float or v is int) and is_finite(float(v))
