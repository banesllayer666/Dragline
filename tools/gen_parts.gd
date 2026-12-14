extends SceneTree
## Writes the parts catalogue and car models as .tres from the tables below.
## Run headless:  godot --headless --path . -s tools/gen_parts.gd
## The generated .tres files are the content; edit the table and re-run to change them.

const V8 := ["vortek_v8"]

# [slot, id, display_name, effects, price, hours, tool, quality, families]
const PARTS := [
	["short_block", "stock_short_block", "Vortek 5.0 block", {"rev_limiter_max": 7200.0}, 0, 0.0, "", 1, V8],
	["cams", "stock_cams", "Stock cams", {"rev_limiter_max": 7000.0}, 0, 0.0, "", 1, V8],
	["cams", "race_cam", "Race grind", {"torque_mult": 1.06, "rpm_shift": 700.0, "rev_limiter_max": 7800.0}, 900, 6.0, "", 3, V8],
	["heads", "stock_heads", "Stock heads", {}, 0, 0.0, "", 1, V8],
	["intake", "stock_intake", "Stock intake", {}, 0, 0.0, "", 1, V8],
	["intake", "kanzai_i6_manifold", "Kanzai I6 manifold", {"torque_mult": 1.04}, 700, 3.0, "", 2, ["kanzai_i6"]],
	["fuel_system", "stock_fuel", "Stock fuel", {"fuel_support_hp": 380.0}, 0, 0.0, "", 1, V8],
	["ignition", "stock_ignition", "Stock ignition", {}, 0, 0.0, "", 1, V8],
	["power_adder", "t61_turbo", "Spoolfast T61 turbo", {"boost_max_psi": 12.0, "spool_rpm": 3800.0, "mass_kg": 20.0}, 3800, 12.0, "lift", 2, V8],
	["power_adder", "t76_turbo", "Spoolfast T76 turbo", {"boost_max_psi": 22.0, "spool_rpm": 4600.0, "mass_kg": 26.0}, 5600, 14.0, "lift", 3, V8],
	["nos", "nos_single", "Single-stage nitrous", {"nos_stages": 1, "nos_max_jet_hp": 100.0, "nos_capacity_s": 10.0}, 700, 3.0, "", 1, V8],
	["nos", "nos_dual", "Dual-stage nitrous", {"nos_stages": 2, "nos_max_jet_hp": 125.0, "nos_capacity_s": 12.0}, 1400, 4.0, "", 2, V8],
	["gearbox", "stock_5spd", "Stock 5-speed", {"gear_ratios": [3.35, 1.99, 1.33, 1.0, 0.68], "shift_time_s": 0.25}, 0, 0.0, "", 1, V8],
	["gearbox", "drag_4spd", "Dog-box 4-speed", {"gear_ratios": [2.60, 1.75, 1.29, 1.0], "shift_time_s": 0.12, "mass_kg": -8.0}, 5200, 9.0, "lift", 3, V8],
	["differential", "stock_diff", "Stock diff", {"final_drive_default": 3.73, "final_drive_min": 3.27, "final_drive_max": 4.10}, 0, 0.0, "", 1, V8],
	["clutch", "stock_clutch", "Stock clutch", {"clutch_lock_rpm_s": 3500.0}, 0, 0.0, "", 1, V8],
	["suspension_front", "stock_front", "Stock front", {}, 0, 0.0, "", 1, V8],
	["suspension_rear", "stock_rear", "Stock rear", {}, 0, 0.0, "", 1, V8],
	["tyres", "street_radial", "Street radials", {"tyre_grip": 1.45, "tyre_radius_m": 0.32, "tyre_opt_psi": 18.0}, 0, 0.0, "", 1, V8],
	# Upgrades
	["short_block", "forged_54", "Forged 5.4 stroker", {"torque_mult": 1.06, "mass_kg": 5.0, "rev_limiter_max": 7600.0}, 4200, 14.0, "engine_hoist", 2, V8],
	["short_block", "stroker_58", "Brute 5.8 stroker", {"torque_mult": 1.14, "rpm_shift": -200.0, "mass_kg": 8.0, "rev_limiter_max": 7000.0}, 6900, 16.0, "engine_hoist", 3, V8],
	["cams", "street_cam", "Street grind", {"torque_mult": 1.03, "rpm_shift": 300.0, "rev_limiter_max": 7300.0}, 450, 5.0, "", 2, V8],
	["heads", "ported_heads", "Ported heads", {"torque_mult": 1.05, "rpm_shift": 200.0}, 1500, 8.0, "", 2, V8],
	["heads", "race_heads", "Alloy race heads", {"torque_mult": 1.09, "rpm_shift": 400.0, "mass_kg": -6.0}, 3200, 9.0, "", 3, V8],
	["intake", "long_runner", "Long-runner intake", {"torque_mult": 1.03, "rpm_shift": -100.0}, 600, 3.0, "", 2, V8],
	["intake", "single_plane", "Single-plane intake", {"torque_mult": 1.05, "rpm_shift": 400.0}, 850, 3.0, "", 3, V8],
	["fuel_system", "high_flow_fuel", "High-flow pump & injectors", {"fuel_support_hp": 550.0}, 800, 4.0, "lift", 2, V8],
	["fuel_system", "race_fuel", "Race fuel system", {"fuel_support_hp": 900.0}, 2100, 6.0, "lift", 3, V8],
	["ignition", "perf_ignition", "Performance ignition", {"torque_mult": 1.02}, 350, 2.0, "", 2, V8],
	["power_adder", "roots_blower", "Brennwald roots blower", {"boost_max_psi": 8.0, "spool_rpm": 0.0, "mass_kg": 30.0, "drag_area_m2": 0.03}, 4500, 10.0, "engine_hoist", 2, V8],
	["nos", "nos_triple", "Triple-stage nitrous", {"nos_stages": 3, "nos_max_jet_hp": 150.0, "nos_capacity_s": 15.0}, 2600, 5.0, "", 3, V8],
	["gearbox", "close_ratio_5", "Close-ratio 5-speed", {"gear_ratios": [2.95, 1.94, 1.34, 1.0, 0.80], "shift_time_s": 0.18, "mass_kg": -3.0}, 2400, 8.0, "lift", 2, V8],
	["differential", "spool_diff", "Spool rear end", {"final_drive_default": 3.73, "final_drive_min": 3.27, "final_drive_max": 4.56, "efficiency_add": 0.01}, 1600, 6.0, "lift", 3, V8],
	["clutch", "twin_disc", "Twin-disc clutch", {"clutch_lock_rpm_s": 5500.0}, 1100, 5.0, "lift", 2, V8],
	["suspension_front", "drag_struts", "Drag front struts", {"weight_transfer_add": 0.10}, 900, 4.0, "", 2, V8],
	["suspension_rear", "drag_shocks", "Drag rear shocks", {"weight_transfer_add": 0.15}, 700, 3.0, "", 2, V8],
	["suspension_rear", "ladder_bar", "Ladder-bar rear", {"weight_transfer_add": 0.25, "mass_kg": 10.0}, 2200, 10.0, "welder", 3, V8],
	["wheelie_bars", "wheelie_bars", "Wheelie bars", {"wheelie_bars": true, "mass_kg": 6.0}, 500, 3.0, "welder", 2, V8],
	["tyres", "drag_radial", "Drag radials", {"tyre_grip": 1.70, "tyre_radius_m": 0.325, "tyre_opt_psi": 20.0}, 900, 1.0, "", 2, V8],
	["tyres", "et_slick", "ET slicks", {"tyre_grip": 2.0, "tyre_radius_m": 0.34, "tyre_opt_psi": 12.0}, 1300, 1.0, "", 3, V8],
]

const STOCK_PARTS := {
	"short_block": "stock_short_block", "cams": "stock_cams", "heads": "stock_heads",
	"intake": "stock_intake", "fuel_system": "stock_fuel", "ignition": "stock_ignition",
	"nos": "nos_single", "gearbox": "stock_5spd", "differential": "stock_diff",
	"clutch": "stock_clutch", "suspension_front": "stock_front", "suspension_rear": "stock_rear",
	"tyres": "street_radial",
}


func _init() -> void:
	var failures := 0
	for row in PARTS:
		var p := Part.new()
		p.slot = row[0]
		p.id = row[1]
		p.display_name = row[2]
		p.effects = row[3]
		p.price = row[4]
		p.install_hours = row[5]
		p.required_tool = row[6]
		p.quality = row[7]
		p.engine_families = PackedStringArray(row[8])
		p.weight_kg = float(p.effects.get("mass_kg", 0.0))
		var dir := "res://data/parts/%s" % p.slot
		DirAccess.make_dir_recursive_absolute(dir)
		if ResourceSaver.save(p, "%s/%s.tres" % [dir, p.id]) != OK:
			failures += 1
	var model := CarModel.new()
	model.id = "vortek_stinger_gt"
	model.display_name = "Vortek Stinger GT"
	model.engine_family = "vortek_v8"
	model.base_spec = load("res://data/cars/vortek_stinger_gt.tres")
	model.stock_parts = STOCK_PARTS
	var t := Tune.new()
	t.nos_jets_hp = PackedFloat32Array([75.0])
	t.nos_stage_from_gear = PackedInt32Array([1])
	model.stock_tune = t
	DirAccess.make_dir_recursive_absolute("res://data/cars/models")
	if ResourceSaver.save(model, "res://data/cars/models/vortek_stinger_gt.tres") != OK:
		failures += 1
	print("gen_parts: %d parts, %d failures" % [PARTS.size(), failures])
	quit(1 if failures > 0 else 0)
