class_name Tune
extends Resource
## Everything adjustable in the garage. Limits come from the installed parts (CarBuild.clamped_tune).
## 0 / empty means "use the part's default" where noted.

const FIELDS: PackedStringArray = ["afr", "ignition_adv_deg", "boost_psi", "nos_jets_hp",
	"nos_stage_from_gear", "gear_ratios", "final_drive", "launch_rpm", "rev_limiter_rpm",
	"shift_light_rpm", "tyre_pressure_psi", "ballast_kg", "front_shock", "rear_shock"]

@export var afr: float = 12.8
@export var ignition_adv_deg: float = 0.0
@export var boost_psi: float = 0.0
@export var nos_jets_hp: PackedFloat32Array = PackedFloat32Array()
@export var nos_stage_from_gear: PackedInt32Array = PackedInt32Array()
## Empty = gearbox default.
@export var gear_ratios: PackedFloat32Array = PackedFloat32Array()
## 0 = differential default.
@export var final_drive: float = 0.0
@export var launch_rpm: float = 5500.0
@export var rev_limiter_rpm: float = 7000.0
@export var shift_light_rpm: float = 6600.0
## 0 = tyre optimum.
@export var tyre_pressure_psi: float = 0.0
@export var ballast_kg: float = 0.0
@export var front_shock: int = 5
@export var rear_shock: int = 5


func copy() -> Tune:
	var t := Tune.new()
	for f in FIELDS:
		var v = get(f)
		t.set(f, v.duplicate() if v is PackedFloat32Array or v is PackedInt32Array else v)
	return t


func to_dict() -> Dictionary:
	var d := {}
	for f in FIELDS:
		var v = get(f)
		d[f] = Array(v) if v is PackedFloat32Array or v is PackedInt32Array else v
	return d
