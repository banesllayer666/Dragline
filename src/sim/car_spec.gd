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
