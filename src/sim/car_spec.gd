class_name CarSpec
extends Resource
## Every number that defines a car's performance. Units: kg, m, N·m, rpm, s, hp.

@export var display_name: String = ""
@export var mass_kg: float = 1400.0
## x = rpm (ascending), y = engine torque in N·m.
@export var torque_curve: PackedVector2Array = PackedVector2Array()
@export var idle_rpm: float = 900.0
@export var rev_limiter_rpm: float = 7000.0
@export var shift_light_rpm: float = 6600.0
@export var launch_rpm: float = 4500.0
@export var gear_ratios: PackedFloat32Array = PackedFloat32Array()
@export var final_drive: float = 3.73
@export var drivetrain_efficiency: float = 0.85
@export var shift_time_s: float = 0.25
@export var tyre_radius_m: float = 0.32
@export var tyre_grip: float = 1.1
@export var rear_weight_fraction: float = 0.48
@export var cg_height_m: float = 0.5
@export var wheelbase_m: float = 2.5
## Drag coefficient × frontal area.
@export var drag_area_m2: float = 0.7
@export var rolling_resistance: float = 0.015
@export var nos_hp: float = 0.0
@export var nos_capacity_s: float = 0.0
@export var nos_min_rpm: float = 3000.0
## Engine rpm drop per second while the clutch slips at launch (higher = harder bite).
@export var clutch_lock_rpm_s: float = 3500.0
## Driven wheels: 0 = rear, 1 = front, 2 = all four.
@export var drive: float = 0.0
## 0..1: how much the tyres still hold when they spin, and how well the driver keeps a car with its front wheels up. 0.5 is average.
@export var handling: float = 0.5
## Torque the clutch holds: what the engine makes beyond it is mostly lost in slip.
@export var clutch_nm: float = 1000000.0
## Scales the weight transferred to the rear under acceleration (suspension).
@export var weight_transfer_mult: float = 1.0
## NOS hp per gear (index 0 = 1st). Empty = nos_hp in every gear.
@export var nos_hp_by_gear: PackedFloat32Array = PackedFloat32Array()
@export var boost_psi: float = 0.0
## Rpm where boost is fully built; 0 = supercharger (always full).
@export var spool_rpm: float = 0.0
## Air/fuel ratio of the tune (shown in the data log; power effect is baked into the curve).
@export var afr: float = 12.8
@export var wheelie_bars: bool = false
## Air density in kg/m³ (aero drag); Conditions.apply() changes it for the night.
@export var air_density: float = 1.2
## Fault symptoms during a run (set by CarBuild from its faults). 0 / -1 = none.
@export var misfire_rpm: float = 0.0
@export var cutout_at_m: float = -1.0
@export var break_at_m: float = -1.0
@export var break_reason: String = ""
@export var nos_disabled: bool = false

## Torque at the driven wheels the body takes before it twists (see Chassis).
@export var rigidity_nm: float = 10000000.0
## The track tonight, and the temperature these tyres like: best grip within tyre_window_c of tyre_opt_c.
@export var track_c: float = 35.0
@export var tyre_opt_c: float = 58.0
@export var tyre_window_c: float = 10.0

## Turning parts between engine and road (wheels, shafts), as weight the engine has to spin up.
@export var wheel_inertia_kg: float = 150.0
## 1 = automatic: a torque converter instead of a clutch, letting go at stall_rpm and multiplying torque while it slips.
@export var automatic: float = 0.0
@export var stall_rpm: float = 0.0
@export var converter_mult: float = 1.0
## × boost and × torque in every gear (index 0 = 1st). Empty = all of it.
@export var boost_by_gear: PackedFloat32Array = PackedFloat32Array()
@export var torque_by_gear: PackedFloat32Array = PackedFloat32Array()
## 0 = none .. 1 = cuts at the first slip.
@export var traction_control: float = 0.0
## The engine's temperature at the start of a run, and how its power takes it (see EngineHeat).
@export var engine_c: float = 90.0
## 0 = silenced .. 1 = open pipes (what you hear, and what the neighbours hear).
@export var exhaust_open: float = 0.2
## 0 low .. 1 high: how far the nose may come up before the wheelie bars catch it.
@export var bar_height: float = 0.5
## How hard the weight goes back when the car leaves; 1 = as ever.
@export var settle_rate: float = 1.0
## How long it stays on the rear tyres afterwards; 1 = as ever.
@export var hold_rate: float = 1.0
## What tonight's track does to grip (Conditions.grip_factor); 1 = a prepared strip on a normal night.
@export var track_grip: float = 1.0

const BOOST_EFFICIENCY := 0.7
const ATMOSPHERE_PSI := 14.7


## Engine torque at `rpm`, linearly interpolated, clamped to the curve's end values.
func torque_at(rpm: float) -> float:
	var n := torque_curve.size()
	if n == 0:
		return 0.0
	if rpm <= torque_curve[0].x:
		return torque_curve[0].y
	if rpm >= torque_curve[n - 1].x:
		return torque_curve[n - 1].y
	for i in range(1, n):
		var b := torque_curve[i]
		if rpm <= b.x:
			var a := torque_curve[i - 1]
			return lerpf(a.y, b.y, (rpm - a.x) / (b.x - a.x))
	return torque_curve[n - 1].y


func gear_count() -> int:
	return gear_ratios.size()


## Boost at `rpm`: ramps in over the 1000 rpm below spool_rpm.
func boost_at(rpm: float) -> float:
	return boost_psi * clampf((rpm - spool_rpm + 1000.0) / 1000.0, 0.0, 1.0)


## Torque including boost.
func engine_torque_at(rpm: float) -> float:
	return torque_at(rpm) * (1.0 + boost_at(rpm) / ATMOSPHERE_PSI * BOOST_EFFICIENCY)


func nos_hp_for_gear(g: int) -> float:
	if nos_hp_by_gear.is_empty():
		return nos_hp
	if g - 1 < nos_hp_by_gear.size():
		return nos_hp_by_gear[g - 1]
	return nos_hp_by_gear[nos_hp_by_gear.size() - 1]
