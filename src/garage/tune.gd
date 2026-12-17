class_name Tune
extends Resource
## Everything adjustable in the garage. Limits come from the installed parts (CarBuild.clamped_tune).
## 0 / empty means "use the part's default" where noted.

const FIELDS: PackedStringArray = ["afr", "ignition_adv_deg", "boost_psi", "nos_jets_hp",
	"nos_stage_from_gear", "gear_ratios", "final_drive", "launch_rpm", "rev_limiter_rpm",
	"shift_light_rpm", "tyre_pressure_psi", "ballast_kg", "front_shock", "rear_shock",
	"stall_rpm", "boost_by_gear", "timing_by_gear", "traction_control", "fuel", "front_rebound", "rear_rebound", "wheelie_bar"]
## The ones on the Advanced page. Their defaults here are the "usual settings".
const ADVANCED: PackedStringArray = ["stall_rpm", "traction_control", "boost_by_gear", "timing_by_gear", "fuel", "front_rebound", "rear_rebound", "wheelie_bar"]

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
## Automatic gearboxes: where the torque converter lets go (clamped to what the box offers; 0 without one).
@export var stall_rpm: float = 0.0
## Share of the boost and degrees of ignition taken out, per gear. Empty = not adjustable with what is fitted.
@export var boost_by_gear: PackedFloat32Array = PackedFloat32Array()
@export var timing_by_gear: PackedFloat32Array = PackedFloat32Array()
## 0 = off .. 1 = cuts at the first slip.
@export var traction_control: float = 0.0
## 0 pump petrol, 1 race fuel, 2 E85, 3 methanol.
@export var fuel: int = 0
## How fast the springs let go again, 0 soft .. 10 stiff; 5 = as before.
@export var front_rebound: int = 5
@export var rear_rebound: int = 5
## Height of the wheelie bars' wheels, 0 low .. 10 high.
@export var wheelie_bar: int = 5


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
