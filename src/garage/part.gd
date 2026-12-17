class_name Part
extends Resource
## One installable part. Its effect on the car is data (`effects`), applied by CarBuild.to_spec().
## Price, hours, tool and quality are display-only until the economy stage.

const SLOTS: PackedStringArray = ["short_block", "cams", "heads", "intake", "fuel_system", "ignition",
	"power_adder", "nos", "gearbox", "differential", "clutch", "suspension_front", "suspension_rear",
	"wheelie_bars", "tyres", "body", "frame", "exhaust", "cooling", "driveshaft", "wheels", "electronics"]

const EFFECT_KEYS: PackedStringArray = ["torque_mult", "rpm_shift", "rev_limiter_max", "mass_kg",
	"drag_area_m2", "fuel_support_hp", "boost_max_psi", "spool_rpm", "nos_stages", "nos_max_jet_hp",
	"nos_capacity_s", "gear_ratios", "shift_time_s", "final_drive_default", "final_drive_min",
	"final_drive_max", "efficiency_add", "clutch_lock_rpm_s", "weight_transfer_add", "wheelie_bars",
	"tyre_grip", "tyre_radius_m", "tyre_opt_psi", "handling_add", "clutch_holds",
	"rigidity_add", "protection", "tyre_opt_c", "tyre_window_c",
	"automatic", "stall_min", "stall_max", "converter_mult", "driveline_holds", "wheel_inertia_add", "boost_by_gear", "timing_by_gear",
	"traction_control", "strip_banned", "exhaust_open", "cool_rate_add", "heat_add", "knock_margin", "ice"]

@export var id: String = ""
@export var display_name: String = ""
@export var slot: String = ""
## Engine families this fits; empty = fits every car.
@export var engine_families: PackedStringArray = PackedStringArray()
## Rear suspensions this bolts to ("live_axle", "independent"); empty = every car.
@export var chassis: PackedStringArray = PackedStringArray()
@export var effects: Dictionary = {}
@export var price: int = 0
@export var install_hours: float = 0.0
## "" | "lift" | "welder" | "engine_hoist"
@export var required_tool: String = ""
## 1 (street) .. 3 (race)
@export var quality: int = 1
@export var weight_kg: float = 0.0
## Only sold under the counter: more than anything legal gives, worn out twice as fast, and no strip lets it through.
@export var black: bool = false


func invalid_effect_keys() -> PackedStringArray:
	var bad := PackedStringArray()
	for k in effects.keys():
		if not EFFECT_KEYS.has(str(k)):
			bad.append(str(k))
	return bad


func fits(engine_family: String) -> bool:
	return engine_families.is_empty() or engine_families.has(engine_family)


## Whether it goes on that car: its engine family and its rear suspension.
func fits_car(model: CarModel) -> bool:
	if model.is_electric() and price > 0 and CarModel.NOT_ELECTRIC.has(slot):
		return false
	return fits(model.engine_family) and (chassis.is_empty() or chassis.has(model.chassis))


## Why it doesn't go on that car ("" = it does).
func misfit(model: CarModel) -> String:
	if not fits(model.engine_family):
		return "Made for the %s - the %s has a %s" % [CarModel.family_name(engine_families[0]), model.display_name, CarModel.family_name(model.engine_family)]
	if model.is_electric() and CarModel.NOT_ELECTRIC.has(slot):
		return "The %s is electric: there is nothing to put it on" % model.display_name
	if not fits_car(model):
		return "Needs %s - the %s hasn't one" % ["a live rear axle" if chassis[0] == "live_axle" else "independent rear suspension", model.display_name]
	return ""
