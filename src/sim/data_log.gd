class_name DataLog
extends RefCounted
## What the car did during a pass, sampled at 20 Hz from launch. Shift points are in car.shift_log.

const SAMPLE_HZ := 20.0
const FLOAT_KEYS: PackedStringArray = ["t_s", "rpm", "speed_mph", "boost_psi", "afr", "distance_m"]
const BOOL_KEYS: PackedStringArray = ["wheelspin", "nos", "wheelie"]

var t_s := PackedFloat32Array()
var rpm := PackedFloat32Array()
var speed_mph := PackedFloat32Array()
var boost_psi := PackedFloat32Array()
var afr := PackedFloat32Array()
var distance_m := PackedFloat32Array()
var gear := PackedInt32Array()
var wheelspin: Array[bool] = []
var nos: Array[bool] = []
var wheelie: Array[bool] = []
## The most the body was twisted (see CarSim.twist).
var peak_twist := 0.0
## How far past knocking the engine was, 0 = it didn't (see Knock).
var knock := 0.0
## Fault symptoms during the run: {"t", "text"}.
var events: Array[Dictionary] = []


func size() -> int:
	return t_s.size()


func record(t_since_launch: float, car: CarSim) -> void:
	peak_twist = maxf(peak_twist, car.peak_twist)
	knock = Knock.over(car.spec.knock_room)
	if t_since_launch + 1e-6 < size() / SAMPLE_HZ:
		return
	t_s.append(size() / SAMPLE_HZ)
	rpm.append(car.engine_rpm)
	speed_mph.append(car.speed_mps * Timeslip.MPS_TO_MPH)
	boost_psi.append(car.spec.boost_in(car.engine_rpm, car.gear))
	afr.append(car.spec.afr)
	distance_m.append(car.distance_m)
	gear.append(car.gear)
	wheelspin.append(car.wheelspin)
	nos.append(car.nos_active)
	wheelie.append(car.wheelie)


func to_dict() -> Dictionary:
	var d := {"gear": Array(gear)}
	d["events"] = events.duplicate(true)
	for k in FLOAT_KEYS:
		d[k] = Array(get(k))
	for k in BOOL_KEYS:
		d[k] = get(k).duplicate()
	return d


## Rebuilds a log from to_dict() output (e.g. after JSON). Anything malformed gives an empty log.
static func from_dict(d: Dictionary) -> DataLog:
	var log := DataLog.new()
	var t = d.get("t_s")
	if not (t is Array):
		return log
	var n: int = t.size()
	for k in FLOAT_KEYS + BOOL_KEYS + PackedStringArray(["gear"]):
		var v = d.get(k)
		if not (v is Array) or v.size() != n:
			return DataLog.new()
	for k in FLOAT_KEYS:
		log.set(k, PackedFloat32Array(d[k]))
	log.gear = PackedInt32Array(d.gear)
	for k in BOOL_KEYS:
		var arr: Array[bool] = []
		for v in d[k]:
			arr.append(bool(v))
		log.set(k, arr)
	var ev = d.get("events")
	if ev is Array:
		for e in ev:
			if e is Dictionary and e.get("text") is String and (e.get("t") is float or e.get("t") is int):
				log.events.append({"t": float(e.t), "text": e.text})
	return log
