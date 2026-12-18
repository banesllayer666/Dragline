class_name PartText
extends RefCounted
## Parts in plain words: what a place on the car is called, and what a part does for it.

const SLOT_NAMES := {"short_block": "Engine block", "cams": "Camshafts", "heads": "Cylinder heads", "intake": "Intake", "fuel_system": "Fuel system",
	"ignition": "Ignition", "power_adder": "Turbo / blower", "nos": "Nitrous", "gearbox": "Gearbox", "differential": "Differential", "clutch": "Clutch",
	"suspension_front": "Front suspension", "suspension_rear": "Rear suspension", "wheelie_bars": "Wheelie bars", "tyres": "Tyres", "body": "Bodywork", "frame": "Chassis",
	"exhaust": "Exhaust", "cooling": "Cooling", "driveshaft": "Shafts and axles", "wheels": "Wheels", "electronics": "Electronics"}
## Part.SLOTS as the drawers stand in the garage: the engine, what feeds it, what carries its power, what it stands on, the body.
const ORDER: PackedStringArray = ["short_block", "cams", "heads", "intake", "fuel_system", "ignition", "exhaust", "cooling", "power_adder", "nos",
	"clutch", "gearbox", "driveshaft", "differential", "suspension_front", "suspension_rear", "wheelie_bars", "tyres", "wheels", "body", "frame", "electronics"]
## The same places on an electric car.
const ELECTRIC_NAMES := {"short_block": "Motor", "cams": "Controller", "heads": "Inverter", "intake": "Cooling", "gearbox": "Reduction gear", "fuel_system": "Battery", "ignition": "Software"}
const TOOL_NAMES := {"lift": "Car lift", "welder": "Welder", "engine_hoist": "Engine hoist", "dyno": "Dyno", "bay_3": "Garage bay 3", "bay_4": "Garage bay 4"}
const TOOL_USES := {"lift": "Work under the car: gearbox, differential, suspension", "welder": "Fit parts that have to be welded in",
	"engine_hoist": "Take the engine out to change the block", "dyno": "Measure your engine's power", "bay_3": "Room for one more car", "bay_4": "Room for one more car"}


static func slot(id: String) -> String:
	return SLOT_NAMES.get(id, id.replace("_", " ").capitalize())


static func tool(id: String) -> String:
	return TOOL_NAMES.get(id, id.replace("_", " ").capitalize())


## "an engine hoist"
static func a_tool(id: String) -> String:
	var n := tool(id).to_lower()
	return ("an " if n.left(1) in ["a", "e", "i", "o", "u"] else "a ") + n


## "+12% torque, revs to 7,500, 8 kg lighter"
static func effects(p: Part) -> String:
	var out: Array[String] = []
	for k in p.effects:
		var v = p.effects[k]
		match k:
			"exhaust_open":
				out.append("%s, %d%% more police heat on the street" % ["a little louder" if float(v) < 0.5 else ("loud" if float(v) < 0.75 else "very loud"), roundi((float(v) - Career.FACTORY_OPEN) / (1.0 - Career.FACTORY_OPEN) * Career.NOISE_HEAT * 100.0)])
			"heat_add":
				out.append("a run heats the engine %d%% less" % roundi(-float(v) * 100.0))
			"cool_rate_add":
				out.append("cools %d%% faster between rounds" % roundi(float(v) * 100.0))
			"knock_margin":
				out.append("takes %s boost before it knocks" % ("a little more" if float(v) < 1.8 else ("more" if float(v) < 2.5 else "much more")))
			"ice":
				out.append("can be filled with ice in the pits")
			"torque_mult":
				if absf(float(v) - 1.0) > 0.001:
					out.append("%+d%% torque" % roundi((float(v) - 1.0) * 100.0))
			"rpm_shift":
				if float(v) != 0.0:
					out.append("power %d rpm %s" % [absi(int(v)), "higher" if float(v) > 0.0 else "lower"])
			"rev_limiter_max":
				out.append("revs to %d" % int(v))
			"mass_kg":
				if float(v) != 0.0:
					out.append("%d kg %s" % [absi(roundi(float(v))), "lighter" if float(v) < 0.0 else "heavier"])
			"fuel_support_hp":
				out.append("feeds %d hp" % int(v))
			"boost_max_psi":
				out.append("up to %.2f bar boost" % Units.bar(float(v)))
			"nos_stages":
				out.append("%d stage%s" % [int(v), "" if int(v) == 1 else "s"])
			"nos_max_jet_hp":
				out.append("up to %d hp a stage" % int(v))
			"gear_ratios":
				out.append("%d gears" % v.size())
			"shift_time_s":
				out.append("shifts in %.2f s" % float(v))
			"tyre_grip":
				out.append("grip %.2f" % float(v))
			"weight_transfer_add":
				if float(v) != 0.0:
					out.append("%+d%% weight on the rear tyres" % roundi(float(v) * 100.0))
			"wheelie_bars":
				if v:
					out.append("stops wheelies")
			"clutch_holds":
				out.append("holds %.1f times the factory torque" % float(v))
			"handling_add":
				out.append("%+d handling" % roundi(float(v) * 100.0))
			"efficiency_add":
				out.append("%.1f%% %s lost on the way to the wheels" % [absf(float(v) * 100.0), "less" if float(v) > 0.0 else "more"])
			"automatic":
				out.append("automatic, no clutch")
			"stall_max":
				out.append("leaves at %d to %d rpm, as you set it" % [int(p.effects.get("stall_min", 0.0)), int(v)])
			"converter_mult":
				out.append("up to %.1f times the torque as it leaves" % float(v))
			"driveline_holds":
				out.append("gearbox and differential take %d%% more" % roundi((float(v) - 1.0) * 100.0))
			"wheel_inertia_add":
				out.append("%d kg %s to spin up" % [absi(roundi(float(v))), "less" if float(v) < 0.0 else "more"])
			"boost_by_gear":
				out.append("boost set for each gear")
			"timing_by_gear":
				out.append("ignition set for each gear")
			"traction_control":
				out.append("takes power out when the tyres spin")
			"strip_banned":
				out.append("not allowed on legal strips")
			"rigidity_add":
				out.append("%d%% %s chassis" % [absi(roundi(float(v) * 100.0)), "stiffer" if float(v) > 0.0 else "weaker"])
			"protection":
				out.append("any strip lets it run" if int(v) == Chassis.CAGE else "strips let it run to %.2f s" % Chassis.CAGE_ET)
			"tyre_opt_c":
				out.append("best at %d°C" % roundi(float(v)))
			"drag_area_m2":
				out.append("%d%% %s drag" % [absi(roundi(float(v) / 0.7 * 100.0)), "less" if float(v) < 0.0 else "more"])
	return ", ".join(out) if not out.is_empty() else "as the factory made it"
