extends SceneTree
## Writes the parts catalogue and car models as .tres from the tables below.
## Run headless:  godot --headless --path . -s tools/gen_parts.gd
## The generated .tres files are the content; edit the table and re-run to change them.

const V8 := ["vortek_v8"]
const ANY := []

# [slot, id, display_name, effects, price, hours, tool, quality, families]
const PARTS := [
	["short_block", "stock_short_block", "Vortek 5.0 block", {"rev_limiter_max": 7200.0}, 0, 0.0, "", 1, V8],
	["cams", "stock_cams", "Stock cams", {"rev_limiter_max": 7000.0}, 0, 0.0, "", 1, V8],
	["cams", "race_cam", "Race grind", {"torque_mult": 1.07, "rpm_shift": 700.0, "rev_limiter_max": 7800.0}, 900, 6.0, "", 3, V8],
	["heads", "stock_heads", "Stock heads", {}, 0, 0.0, "", 1, V8],
	["intake", "stock_intake", "Stock intake", {}, 0, 0.0, "", 1, V8],
	["fuel_system", "stock_fuel", "Stock fuel", {"fuel_support_hp": 420.0}, 0, 0.0, "", 1, ANY],
	["ignition", "stock_ignition", "Stock ignition", {}, 0, 0.0, "", 1, ANY],
	["power_adder", "t61_turbo", "Spoolfast T61 turbo", {"boost_max_psi": 12.0, "spool_rpm": 3800.0, "mass_kg": 20.0}, 3800, 12.0, "lift", 2, ANY],
	["power_adder", "t76_turbo", "Spoolfast T76 turbo", {"boost_max_psi": 22.0, "spool_rpm": 4600.0, "mass_kg": 26.0}, 5600, 14.0, "lift", 3, ANY],
	["nos", "nos_single", "Single-stage nitrous", {"nos_stages": 1, "nos_max_jet_hp": 100.0, "nos_capacity_s": 8.0}, 700, 3.0, "", 1, ANY],
	["nos", "nos_dual", "Dual-stage nitrous", {"nos_stages": 2, "nos_max_jet_hp": 80.0, "nos_capacity_s": 8.5}, 2200, 4.0, "", 2, ANY],
	["gearbox", "stock_5spd", "Factory gearbox", {"gear_ratios": [3.35, 1.99, 1.33, 1.0, 0.68], "shift_time_s": 0.25}, 0, 0.0, "", 1, ANY],
	["gearbox", "drag_4spd", "Dog-box 4-speed", {"gear_ratios": [2.60, 1.75, 1.29, 1.0], "shift_time_s": 0.12, "mass_kg": -8.0, "efficiency_add": 0.028}, 5200, 9.0, "lift", 3, ANY],
	["differential", "stock_diff", "Stock diff", {"final_drive_default": 3.73, "final_drive_min": 3.27, "final_drive_max": 4.10}, 0, 0.0, "", 1, ANY],
	["clutch", "stock_clutch", "Stock clutch", {"clutch_lock_rpm_s": 3500.0, "clutch_holds": 1.25}, 0, 0.0, "", 1, ANY],
	["suspension_front", "stock_front", "Stock front", {}, 0, 0.0, "", 1, ANY],
	["suspension_rear", "stock_rear", "Stock rear", {}, 0, 0.0, "", 1, ANY],
	["tyres", "street_radial", "Street radials", {"tyre_grip": 1.45, "tyre_radius_m": 0.32, "tyre_opt_psi": 18.0, "tyre_opt_c": 58.0, "tyre_window_c": 12.0}, 0, 0.0, "", 1, ANY],
	# Upgrades
	["short_block", "forged_54", "Forged 5.4 stroker", {"torque_mult": 1.1, "mass_kg": 5.0, "rev_limiter_max": 7600.0}, 4200, 14.0, "engine_hoist", 2, V8],
	["short_block", "stroker_58", "Brute 5.8 stroker", {"torque_mult": 1.2, "rpm_shift": -200.0, "mass_kg": 8.0, "rev_limiter_max": 7000.0}, 6900, 16.0, "engine_hoist", 3, V8],
	["cams", "street_cam", "Street grind", {"torque_mult": 1.04, "rpm_shift": 300.0, "rev_limiter_max": 7300.0}, 450, 5.0, "", 2, V8],
	["heads", "ported_heads", "Ported heads", {"torque_mult": 1.06, "rpm_shift": 200.0}, 1500, 8.0, "", 2, V8],
	["heads", "race_heads", "Alloy race heads", {"torque_mult": 1.11, "rpm_shift": 400.0, "mass_kg": -6.0}, 3200, 9.0, "", 3, V8],
	["intake", "long_runner", "Long-runner intake", {"torque_mult": 1.05, "rpm_shift": -100.0}, 600, 3.0, "", 2, V8],
	["intake", "single_plane", "Single-plane intake", {"torque_mult": 1.06, "rpm_shift": 400.0}, 850, 3.0, "", 3, V8],
	["fuel_system", "high_flow_fuel", "High-flow pump & injectors", {"fuel_support_hp": 640.0}, 800, 4.0, "lift", 2, ANY],
	["fuel_system", "race_fuel", "Race fuel system", {"fuel_support_hp": 1080.0}, 2100, 6.0, "lift", 3, ANY],
	["ignition", "perf_ignition", "Performance ignition", {"torque_mult": 1.025}, 350, 2.0, "", 2, ANY],
	["power_adder", "roots_blower", "Brennwald roots blower", {"boost_max_psi": 8.0, "spool_rpm": 0.0, "mass_kg": 30.0, "drag_area_m2": 0.03}, 4500, 10.0, "engine_hoist", 2, ANY],
	["nos", "nos_triple", "Triple-stage nitrous", {"nos_stages": 3, "nos_max_jet_hp": 100.0, "nos_capacity_s": 10.0}, 5200, 5.0, "", 3, ANY],
	["gearbox", "close_ratio_5", "Close-ratio 5-speed", {"gear_ratios": [2.95, 1.94, 1.34, 1.0, 0.80], "shift_time_s": 0.18, "mass_kg": -3.0, "efficiency_add": 0.008}, 2400, 8.0, "lift", 2, ANY],
	["differential", "spool_diff", "Spool rear end", {"handling_add": 0.03, "final_drive_default": 3.73, "final_drive_min": 3.27, "final_drive_max": 4.56, "efficiency_add": 0.03}, 1600, 6.0, "lift", 3, ANY],
	["clutch", "twin_disc", "Twin-disc clutch", {"clutch_lock_rpm_s": 2700.0, "clutch_holds": 2.6}, 1100, 5.0, "lift", 2, ANY],
	["suspension_front", "drag_struts", "Drag front struts", {"handling_add": 0.05, "weight_transfer_add": 0.13}, 900, 4.0, "", 2, ANY],
	["suspension_rear", "drag_shocks", "Drag rear shocks", {"handling_add": 0.04, "weight_transfer_add": 0.18}, 700, 3.0, "", 2, ANY],
	["suspension_rear", "ladder_bar", "Ladder-bar rear", {"handling_add": 0.07, "weight_transfer_add": 0.3, "mass_kg": 10.0}, 2200, 10.0, "welder", 3, ANY, ["live_axle"]],
	["wheelie_bars", "wheelie_bars", "Wheelie bars", {"wheelie_bars": true, "mass_kg": 6.0}, 500, 3.0, "welder", 2, ANY],
	["tyres", "drag_radial", "Drag radials", {"tyre_grip": 1.70, "tyre_radius_m": 0.325, "tyre_opt_psi": 20.0, "tyre_opt_c": 68.0, "tyre_window_c": 9.0}, 900, 1.0, "", 2, ANY],
	["short_block", "blueprint_50", "Blueprinted 5.0", {"torque_mult": 1.05, "rev_limiter_max": 7500.0}, 1900, 12.0, "engine_hoist", 1, V8],
	["short_block", "alloy_58", "Alloy 5.8 race block", {"torque_mult": 1.26, "mass_kg": -14.0, "rev_limiter_max": 7800.0}, 11500, 16.0, "engine_hoist", 3, V8],
	["cams", "torque_cam", "Torque grind", {"torque_mult": 1.06, "rpm_shift": -200.0, "rev_limiter_max": 7000.0}, 550, 5.0, "", 2, V8],
	["cams", "roller_cam", "Solid roller", {"torque_mult": 1.1, "rpm_shift": 800.0, "rev_limiter_max": 8200.0}, 1900, 7.0, "", 3, V8],
	["heads", "big_valve_heads", "Big-valve heads", {"torque_mult": 1.085, "rpm_shift": 300.0}, 2300, 8.0, "", 2, V8],
	["heads", "cnc_heads", "CNC race heads", {"torque_mult": 1.15, "rpm_shift": 500.0, "mass_kg": -8.0}, 5400, 9.0, "", 3, V8],
	["intake", "dual_plane", "Dual-plane intake", {"torque_mult": 1.055, "rpm_shift": 100.0}, 700, 3.0, "", 2, V8],
	["intake", "tunnel_ram", "Tunnel ram", {"torque_mult": 1.09, "rpm_shift": 600.0, "mass_kg": 3.0}, 1900, 4.0, "", 3, V8],
	["tyres", "et_slick", "ET slicks", {"tyre_grip": 2.02, "tyre_radius_m": 0.34, "tyre_opt_psi": 12.0, "tyre_opt_c": 82.0, "tyre_window_c": 9.0}, 1300, 1.0, "", 3, ANY],
	# Choices for every slot (stage 14c): at least five that fit any car.
	["fuel_system", "return_line_fuel", "Return-line kit", {"fuel_support_hp": 500.0}, 350, 3.0, "", 1, ANY],
	["fuel_system", "twin_pump_fuel", "Twin-pump system", {"fuel_support_hp": 820.0}, 1400, 5.0, "lift", 2, ANY],
	["fuel_system", "methanol_fuel", "Methanol injection", {"fuel_support_hp": 1550.0, "mass_kg": 8.0}, 4400, 7.0, "lift", 3, ANY],
	["ignition", "coil_on_plug", "Coil-on-plug kit", {"torque_mult": 1.04}, 700, 3.0, "", 2, ANY],
	["ignition", "magneto", "Race magneto", {"torque_mult": 1.055, "rpm_shift": 100.0}, 1200, 3.0, "", 3, ANY],
	["ignition", "prog_ignition", "Programmable ignition", {"torque_mult": 1.075}, 2000, 4.0, "", 3, ANY],
	["power_adder", "t51_turbo", "Spoolfast T51 turbo", {"boost_max_psi": 8.0, "spool_rpm": 3000.0, "mass_kg": 16.0}, 2600, 11.0, "lift", 1, ANY],
	["power_adder", "centrifugal", "Centrifugal supercharger", {"boost_max_psi": 10.0, "spool_rpm": 3400.0, "mass_kg": 18.0}, 4200, 9.0, "lift", 2, ANY],
	["power_adder", "twin_t58", "Spoolfast twin T58", {"boost_max_psi": 18.0, "spool_rpm": 3500.0, "mass_kg": 34.0}, 7400, 16.0, "lift", 3, ANY],
	["nos", "nos_dry", "Dry-shot kit", {"nos_stages": 1, "nos_max_jet_hp": 60.0, "nos_capacity_s": 7.0}, 450, 2.0, "", 1, ANY],
	["nos", "nos_port", "Direct-port nitrous", {"nos_stages": 2, "nos_max_jet_hp": 110.0, "nos_capacity_s": 9.0}, 3600, 6.0, "", 3, ANY],
	["gearbox", "short_throw_5", "Short-throw 5-speed", {"gear_ratios": [3.35, 1.99, 1.33, 1.0, 0.68], "shift_time_s": 0.21}, 900, 6.0, "lift", 1, ANY],
	["gearbox", "six_speed", "Close 6-speed", {"gear_ratios": [2.97, 2.07, 1.53, 1.21, 1.0, 0.82], "shift_time_s": 0.16, "efficiency_add": 0.014}, 3500, 9.0, "lift", 2, ANY],
	["gearbox", "sequential", "Sequential race box", {"gear_ratios": [2.80, 1.95, 1.46, 1.15, 0.94], "shift_time_s": 0.09, "mass_kg": -6.0, "efficiency_add": 0.036}, 8200, 10.0, "lift", 3, ANY],
	["differential", "limited_slip", "Limited-slip diff", {"handling_add": 0.05, "final_drive_default": 3.73, "final_drive_min": 3.27, "final_drive_max": 4.30, "efficiency_add": 0.01}, 700, 5.0, "lift", 1, ANY],
	["differential", "locker", "Locking diff", {"handling_add": 0.04, "final_drive_default": 3.73, "final_drive_min": 3.08, "final_drive_max": 4.56, "efficiency_add": 0.018}, 1100, 6.0, "lift", 2, ANY],
	["differential", "quick_change", "Quick-change rear", {"handling_add": 0.06, "final_drive_default": 3.73, "final_drive_min": 2.90, "final_drive_max": 5.00, "efficiency_add": 0.038}, 2700, 6.0, "lift", 3, ANY],
	["clutch", "street_clutch", "Street/strip clutch", {"clutch_lock_rpm_s": 3300.0, "clutch_holds": 1.55}, 400, 4.0, "lift", 1, ANY],
	["clutch", "ceramic_clutch", "Ceramic clutch", {"clutch_lock_rpm_s": 3000.0, "clutch_holds": 1.95}, 750, 4.0, "lift", 2, ANY],
	["clutch", "triple_disc", "Triple-disc clutch", {"clutch_lock_rpm_s": 2300.0, "clutch_holds": 4.0}, 2500, 5.0, "lift", 3, ANY],
	["suspension_front", "front_springs", "Soft front springs", {"handling_add": 0.02, "weight_transfer_add": 0.04}, 250, 3.0, "", 1, ANY],
	["suspension_front", "front_coilovers", "Adjustable coilovers", {"handling_add": 0.07, "weight_transfer_add": 0.08}, 550, 4.0, "", 2, ANY],
	["suspension_front", "tubular_front", "Tubular front end", {"handling_add": 0.1, "weight_transfer_add": 0.16, "mass_kg": -12.0}, 2200, 8.0, "welder", 3, ANY],
	["suspension_rear", "traction_bars", "Traction bars", {"handling_add": 0.03, "weight_transfer_add": 0.12, "mass_kg": 4.0}, 350, 3.0, "", 1, ANY, ["live_axle"]],
	["suspension_rear", "four_link", "Four-link rear", {"handling_add": 0.11, "weight_transfer_add": 0.36, "mass_kg": 8.0}, 3600, 12.0, "welder", 3, ANY, ["live_axle"]],
	["suspension_rear", "rear_bushings", "Race bushings", {"handling_add": 0.04, "weight_transfer_add": 0.1}, 300, 3.0, "", 1, ANY, ["independent"]],
	["suspension_rear", "rear_arms", "Adjustable rear arms", {"handling_add": 0.08, "weight_transfer_add": 0.24}, 1400, 6.0, "", 2, ANY, ["independent"]],
	["suspension_rear", "drag_irs", "Drag IRS kit", {"handling_add": 0.11, "weight_transfer_add": 0.31, "mass_kg": 6.0}, 2900, 10.0, "welder", 3, ANY, ["independent"]],
	["wheelie_bars", "wheelie_short", "Short wheelie bars", {"wheelie_bars": true, "mass_kg": 10.0}, 300, 3.0, "welder", 1, ANY],
	["wheelie_bars", "wheelie_adjust", "Adjustable wheelie bars", {"wheelie_bars": true, "mass_kg": 5.0}, 850, 3.0, "welder", 2, ANY],
	["wheelie_bars", "wheelie_chromoly", "Chromoly wheelie bars", {"wheelie_bars": true, "mass_kg": 4.0}, 1300, 3.0, "welder", 3, ANY],
	["wheelie_bars", "wheelie_carbon", "Carbon wheelie bars", {"wheelie_bars": true, "mass_kg": 2.5}, 2400, 3.0, "welder", 3, ANY],
	["tyres", "sport_radial", "Sport radials", {"tyre_grip": 1.54, "tyre_radius_m": 0.32, "tyre_opt_psi": 18.0, "tyre_opt_c": 60.0, "tyre_window_c": 12.0}, 400, 1.0, "", 1, ANY],
	["tyres", "semi_slick", "Semi-slicks", {"tyre_grip": 1.62, "tyre_radius_m": 0.322, "tyre_opt_psi": 19.0, "tyre_opt_c": 64.0, "tyre_window_c": 10.0}, 650, 1.0, "", 2, ANY],
	["body", "stripped", "Stripped interior", {"mass_kg": -45.0, "rigidity_add": -0.05}, 250, 4.0, "", 1, ANY],
	["body", "light_panels", "Fibreglass panels", {"mass_kg": -75.0, "rigidity_add": -0.06}, 1400, 6.0, "", 2, ANY],
	["body", "aero_kit", "Front dam and skirts", {"mass_kg": -20.0, "drag_area_m2": -0.07}, 1900, 5.0, "", 2, ANY],
	["body", "carbon_panels", "Carbon panels", {"mass_kg": -125.0, "drag_area_m2": -0.02, "rigidity_add": -0.08}, 5200, 8.0, "", 3, ANY],
	["body", "slippery", "Wind-tunnel body", {"mass_kg": -95.0, "drag_area_m2": -0.14, "rigidity_add": -0.08}, 8800, 12.0, "welder", 3, ANY],
	["tyres", "pro_slick", "Pro slicks", {"tyre_grip": 2.2, "tyre_radius_m": 0.34, "tyre_opt_psi": 11.0, "tyre_opt_c": 88.0, "tyre_window_c": 7.0}, 2200, 1.0, "", 3, ANY],
	# What holds the car together (stage 21): stiffer, and nearly always heavier.
	["frame", "frame_connectors", "Frame connectors", {"rigidity_add": 0.25, "mass_kg": 14.0}, 350, 5.0, "welder", 1, ANY],
	["frame", "welded_shell", "Seam-welded shell", {"rigidity_add": 0.45, "mass_kg": 9.0}, 800, 24.0, "welder", 2, ANY],
	["frame", "roll_bar", "Roll bar", {"rigidity_add": 0.5, "mass_kg": 36.0, "handling_add": 0.02, "protection": 1}, 1100, 10.0, "welder", 2, ANY],
	["frame", "roll_cage", "Roll cage", {"rigidity_add": 0.95, "mass_kg": 68.0, "handling_add": 0.04, "protection": 2}, 2800, 18.0, "welder", 3, ANY],
	["frame", "tube_chassis", "Tube chassis", {"rigidity_add": 1.9, "mass_kg": -40.0, "handling_add": 0.06, "protection": 2}, 14500, 40.0, "welder", 3, ANY],
	# Automatic gearboxes (stage 22): a converter instead of a clutch.
	["gearbox", "auto_3", "Three-speed automatic", {"gear_ratios": [2.48, 1.48, 1.0], "shift_time_s": 0.16, "mass_kg": 22.0, "efficiency_add": -0.03, "automatic": true, "stall_min": 1800.0, "stall_max": 2800.0, "converter_mult": 1.9}, 1400, 9.0, "lift", 1, ANY],
	["gearbox", "auto_6", "Six-speed automatic", {"gear_ratios": [4.06, 2.37, 1.55, 1.16, 0.85, 0.67], "shift_time_s": 0.09, "mass_kg": 34.0, "efficiency_add": -0.01, "automatic": true, "stall_min": 2000.0, "stall_max": 3600.0, "converter_mult": 1.8}, 4800, 11.0, "lift", 2, ANY],
	["gearbox", "auto_2", "Race two-speed automatic", {"gear_ratios": [1.8, 1.0], "shift_time_s": 0.07, "mass_kg": -2.0, "efficiency_add": 0.01, "automatic": true, "stall_min": 3600.0, "stall_max": 6200.0, "converter_mult": 2.1}, 7200, 11.0, "lift", 3, ANY],
	["exhaust", "sport_exhaust", "Sport exhaust", {"torque_mult": 1.015, "mass_kg": -4.0, "exhaust_open": 0.45}, 450, 2.5, "lift", 1, ANY],
	["exhaust", "long_headers", "Long-tube headers", {"torque_mult": 1.035, "rpm_shift": 100.0, "mass_kg": -8.0, "exhaust_open": 0.6}, 1300, 6.0, "lift", 2, ANY],
	["exhaust", "side_pipes", "Side pipes", {"torque_mult": 1.03, "mass_kg": -14.0, "exhaust_open": 0.8}, 900, 5.0, "lift", 2, ANY],
	["exhaust", "titanium_exhaust", "Titanium system", {"torque_mult": 1.045, "rpm_shift": 150.0, "mass_kg": -19.0, "exhaust_open": 0.7}, 4200, 6.0, "lift", 3, ANY],
	["exhaust", "open_zoomies", "Open zoomies", {"torque_mult": 1.05, "rpm_shift": 250.0, "mass_kg": -24.0, "exhaust_open": 1.0}, 1600, 5.0, "welder", 3, ANY],
	["cooling", "big_radiator", "Large radiator", {"mass_kg": 5.0, "cool_rate_add": 0.35, "heat_add": -0.15}, 300, 3.0, "", 1, ANY],
	["cooling", "electric_fans", "Electric fans and pump", {"mass_kg": 3.0, "cool_rate_add": 0.9, "heat_add": -0.05}, 550, 3.0, "", 2, ANY],
	["cooling", "front_intercooler", "Front intercooler", {"mass_kg": 12.0, "knock_margin": 1.5, "drag_area_m2": 0.015}, 1100, 5.0, "", 2, ANY],
	["cooling", "ice_box", "Ice-box intercooler", {"mass_kg": 24.0, "knock_margin": 3.0, "cool_rate_add": 0.3, "ice": true}, 1900, 6.0, "", 3, ANY],
	["cooling", "race_cooling", "Race cooling pack", {"mass_kg": 14.0, "knock_margin": 2.0, "cool_rate_add": 1.0, "heat_add": -0.25}, 4600, 8.0, "", 3, ANY],
	["driveshaft", "steel_shaft", "Heavy-duty steel shaft", {"mass_kg": 5.0, "driveline_holds": 1.35, "wheel_inertia_add": 3.0}, 350, 3.0, "lift", 1, ANY],
	["driveshaft", "alloy_shaft", "Alloy driveshaft", {"mass_kg": -6.0, "driveline_holds": 1.15, "wheel_inertia_add": -6.0}, 700, 3.0, "lift", 2, ANY],
	["driveshaft", "race_axles", "Forged axles", {"mass_kg": 4.0, "driveline_holds": 1.8, "wheel_inertia_add": 2.0}, 1800, 7.0, "lift", 2, ANY],
	["driveshaft", "chromoly_shaft", "Chromoly shaft and yokes", {"mass_kg": -1.0, "driveline_holds": 1.5, "wheel_inertia_add": -2.0}, 1150, 5.0, "lift", 2, ANY],
	["driveshaft", "carbon_shaft", "Carbon shaft, gun-drilled axles", {"mass_kg": -11.0, "driveline_holds": 1.9, "wheel_inertia_add": -14.0}, 5200, 8.0, "lift", 3, ANY],
	["wheels", "alloy_wheels", "Light alloys", {"mass_kg": -10.0, "wheel_inertia_add": -8.0}, 800, 1.0, "", 1, ANY],
	["wheels", "forged_wheels", "Forged wheels", {"mass_kg": -18.0, "wheel_inertia_add": -15.0}, 2200, 1.0, "", 2, ANY],
	["wheels", "skinnies", "Drag wheels, skinny fronts", {"mass_kg": -22.0, "wheel_inertia_add": -12.0, "drag_area_m2": -0.02, "handling_add": -0.06}, 1500, 1.0, "", 2, ANY],
	["wheels", "beadlock_wheels", "Beadlock drag wheels", {"mass_kg": 8.0, "wheel_inertia_add": 7.0, "handling_add": 0.12}, 1200, 1.0, "", 2, ANY],
	["wheels", "carbon_wheels", "Carbon wheels", {"mass_kg": -30.0, "wheel_inertia_add": -26.0}, 7800, 1.0, "", 3, ANY],
	["electronics", "boost_controller", "Boost controller", {"boost_by_gear": true}, 600, 2.0, "", 1, ANY],
	["electronics", "timing_box", "Ignition box by gear", {"timing_by_gear": true}, 500, 2.0, "", 1, ANY],
	["electronics", "sport_chip", "Sport chip", {"torque_mult": 1.03, "knock_margin": -1.0}, 700, 1.0, "", 1, ANY],
	["electronics", "race_ecu", "Race engine computer", {"boost_by_gear": true, "timing_by_gear": true, "torque_mult": 1.01}, 2600, 4.0, "", 2, ANY],
	["electronics", "traction_box", "Traction control", {"traction_control": 1.0, "timing_by_gear": true, "strip_banned": true}, 3400, 4.0, "", 3, ANY],
]

## The black market's: [slot, id, name, effects, price, hours, tool].
const BLACK := [
	["nos", "bm_nos", "Widowmaker nitrous", {"nos_stages": 3, "nos_max_jet_hp": 140.0, "nos_capacity_s": 12.0}, 9500, 5.0, ""],
	["tyres", "bm_tyres", "Ghost compound slicks", {"tyre_grip": 2.42, "tyre_radius_m": 0.34, "tyre_opt_psi": 10.0, "tyre_opt_c": 96.0, "tyre_window_c": 6.0}, 4200, 1.0, ""],
	["power_adder", "bm_turbo", "Stolen prototype turbo", {"boost_max_psi": 28.0, "spool_rpm": 4000.0, "mass_kg": 18.0}, 13500, 14.0, "lift"],
	["ignition", "bm_ecu", "Cracked race computer", {"torque_mult": 1.115}, 5200, 3.0, ""],
	["fuel_system", "bm_fuel", "Rocket mix injection", {"torque_mult": 1.04, "fuel_support_hp": 2200.0, "mass_kg": 4.0}, 7800, 6.0, "lift"],
	["gearbox", "bm_gearbox", "Air-shift race box", {"gear_ratios": [2.75, 1.92, 1.45, 1.15, 0.92], "shift_time_s": 0.05, "mass_kg": -10.0, "efficiency_add": 0.042}, 14500, 10.0, "lift"],
	["clutch", "bm_clutch", "Factory-team clutch", {"clutch_lock_rpm_s": 2000.0, "clutch_holds": 6.0}, 4800, 5.0, "lift"],
	["body", "bm_panels", "Stealth panels", {"mass_kg": -150.0, "drag_area_m2": -0.18, "rigidity_add": -0.1}, 15500, 12.0, "welder"],
]

## Engine parts of the other families: prefix, then the names of each slot's five parts. What they do comes from
## ENGINE_STEPS, shaped by the family's character.
const FAMILIES := {
	"kanzai_i6": {"prefix": "k6", "rpm": 250.0, "price": 1.1, "names": {
		"short_block": ["Kanzai 2.8 six", "Balanced 2.8 six", "Forged 3.0 six", "Iron 3.2 stroker", "Billet 3.4 six"],
		"cams": ["Stock twin cams", "Kanzai step-1 cams", "Kanzai step-2 cams", "High-lift cams", "Circuit cams"],
		"heads": ["Stock 24-valve head", "Cleaned-up 24-valve", "Ported 24-valve", "Big-valve 24", "Works race head"],
		"intake": ["Stock plenum", "Larger throttle body", "Kanzai I6 manifold", "Front-facing plenum", "Six throttle bodies"]}},
	"euro_six": {"prefix": "e6", "rpm": 150.0, "price": 1.2, "names": {
		"short_block": ["Brennwald 3.0 six", "Blueprinted 3.0 six", "Forged 3.2 six", "Motorsport 3.4 six", "Motorsport 3.8 six"],
		"cams": ["Stock euro cams", "Sport cams", "Rally cams", "Motorsport cams", "DTR race cams"],
		"heads": ["Stock euro head", "Skimmed head", "Gas-flowed head", "Motorsport head", "Titanium-valve head"],
		"intake": ["Stock airbox", "Open airbox", "Split plenum", "Carbon airbox", "Slide throttles"]}},
	"exotic_v12": {"prefix": "v12", "rpm": 350.0, "price": 2.4, "names": {
		"short_block": ["Corvara V12 block", "Balanced V12", "Titanium-rod V12", "Corsa 6.5 V12", "Le Mans V12"],
		"cams": ["Stock V12 cams", "Sport V12 cams", "Corsa cams", "Evoluzione cams", "Prototype cams"],
		"heads": ["Stock V12 heads", "Polished V12 heads", "Corsa heads", "Evoluzione heads", "Prototype heads"],
		"intake": ["Stock V12 plenums", "Magnesium plenums", "Corsa trumpets", "Carbon plenums", "Twelve throttles"]}},
	"electric": {"prefix": "ev", "rpm": 200.0, "price": 1.5, "names": {
		"short_block": ["Drive motor", "Rewound motor", "Twin-rotor motor", "Carbon-sleeve motor", "Race motor"],
		"cams": ["Motor controller", "Sport controller", "Track controller", "Open controller", "Prototype controller"],
		"heads": ["Inverter", "High-current inverter", "Silicon inverter", "Race inverter", "Twin race inverter"],
		"intake": ["Cooling loop", "Larger radiator", "Two-loop cooling", "Chilled battery", "Ice-box cooling"]}},
}
## slot -> five steps: [torque ×, rpm shift, rev limit (0 = none), mass, price, hours, tool, quality].
const ENGINE_STEPS := {
	"short_block": [[1.0, 0.0, 7200.0, 0.0, 0, 0.0, "", 1], [1.05, 0.0, 7500.0, 0.0, 1900, 12.0, "engine_hoist", 1],
		[1.1, 0.0, 7700.0, 3.0, 4200, 14.0, "engine_hoist", 2], [1.18, -100.0, 7500.0, 5.0, 6900, 16.0, "engine_hoist", 3],
		[1.26, 0.0, 7900.0, -8.0, 11500, 16.0, "engine_hoist", 3]],
	"cams": [[1.0, 0.0, 7000.0, 0.0, 0, 0.0, "", 1], [1.035, 200.0, 7300.0, 0.0, 450, 5.0, "", 1], [1.05, 300.0, 7500.0, 0.0, 650, 5.0, "", 2],
		[1.07, 500.0, 7900.0, 0.0, 950, 6.0, "", 3], [1.1, 600.0, 8300.0, 0.0, 1900, 7.0, "", 3]],
	"heads": [[1.0, 0.0, 0.0, 0.0, 0, 0.0, "", 1], [1.04, 100.0, 0.0, 0.0, 800, 7.0, "", 1], [1.065, 200.0, 0.0, 0.0, 1500, 8.0, "", 2],
		[1.11, 300.0, 0.0, -4.0, 3200, 9.0, "", 3], [1.15, 400.0, 0.0, -6.0, 5400, 9.0, "", 3]],
	"intake": [[1.0, 0.0, 0.0, 0.0, 0, 0.0, "", 1], [1.03, 0.0, 0.0, 0.0, 350, 2.0, "", 1], [1.05, 100.0, 0.0, 0.0, 700, 3.0, "", 2],
		[1.065, 250.0, 0.0, 0.0, 950, 3.0, "", 3], [1.09, 400.0, 0.0, 0.0, 1900, 4.0, "", 3]],
}

const STOCK_PARTS := {
	"short_block": "stock_short_block", "cams": "stock_cams", "heads": "stock_heads",
	"intake": "stock_intake", "fuel_system": "stock_fuel", "ignition": "stock_ignition",
	"nos": "nos_single", "gearbox": "stock_5spd", "differential": "stock_diff",
	"clutch": "stock_clutch", "suspension_front": "stock_front", "suspension_rear": "stock_rear",
	"tyres": "street_radial",
}


# Car models: id, name, price, stock final drive in the tune (0 = the differential's default), and how the
# factory spec differs from the Stinger GT's. All take the Vortek V8 parts (everyone swaps in the small-block).
const CARS := [
	{"id": "vortek_stinger_gt", "name": "Vortek Stinger GT", "price": 6500, "final_drive": 0.0, "spec": {}},
	{"id": "vortek_hauler", "name": "Vortek Hauler", "price": 3500, "final_drive": 0.0, "spec": {
		"mass_kg": 1750.0, "torque": [1000, 340, 2000, 430, 3000, 470, 4000, 460, 5000, 405, 6000, 330, 6800, 265, 7000, 245],
		"drag_area_m2": 0.95, "rear_weight_fraction": 0.43, "cg_height_m": 0.6, "wheelbase_m": 3.0}},
	{"id": "brennwald_kurz", "name": "Brennwald Kurz", "price": 5000, "final_drive": 4.1, "spec": {
		"mass_kg": 1060.0, "torque": [1000, 165, 2000, 220, 3000, 265, 4000, 290, 5000, 292, 6000, 275, 6800, 245, 7000, 235],
		"drag_area_m2": 0.62, "rear_weight_fraction": 0.45, "cg_height_m": 0.5, "wheelbase_m": 2.4}},
	{"id": "kanzai_shiro", "name": "Kanzai Shiro", "price": 8000, "final_drive": 0.0, "launch_rpm": 4200.0, "spec": {
		"mass_kg": 1250.0, "torque": [1000, 200, 2000, 265, 3000, 325, 4000, 370, 5000, 392, 6000, 385, 6800, 360, 7000, 350],
		"drag_area_m2": 0.58, "rear_weight_fraction": 0.5, "cg_height_m": 0.48, "wheelbase_m": 2.55}},
]


func _init() -> void:
	var failures := 0
	var rows := PARTS.duplicate(true)
	for fam in FAMILIES:
		rows.append_array(_family_rows(fam))
	for row in BLACK:
		rows.append(row + [3, ANY])
	for row in rows:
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
		p.chassis = PackedStringArray(row[9]) if row.size() > 9 else PackedStringArray()
		p.weight_kg = float(p.effects.get("mass_kg", 0.0))
		p.black = p.id.begins_with("bm_")
		var dir := "res://data/parts/%s" % p.slot
		DirAccess.make_dir_recursive_absolute(dir)
		if ResourceSaver.save(p, "%s/%s.tres" % [dir, p.id]) != OK:
			failures += 1
	for row in CARS:
		failures += _write_car(row)
	print("gen_parts: %d parts, %d cars, %d failures" % [rows.size(), CARS.size(), failures])
	quit(1 if failures > 0 else 0)


## The twenty engine parts of a family, as rows like PARTS.
func _family_rows(fam: String) -> Array:
	var out := []
	var d: Dictionary = FAMILIES[fam]
	for slot in ENGINE_STEPS:
		for i in 5:
			var st: Array = ENGINE_STEPS[slot][i]
			var fx := {}
			if st[0] != 1.0:
				fx["torque_mult"] = st[0]
				fx["rpm_shift"] = st[1] + d.rpm * i / 4.0 * (1.0 if slot == "cams" else 0.25)
			if st[2] > 0.0:
				fx["rev_limiter_max"] = st[2]
			if st[3] != 0.0:
				fx["mass_kg"] = st[3]
			var id := "%s_%s" % [d.prefix, slot] + ("" if i == 0 else "_%d" % i)
			if slot == "intake" and fam == "kanzai_i6" and i == 2:
				id = "kanzai_i6_manifold"  # in the catalogue since stage 2
			out.append([slot, id, d.names[slot][i], fx, roundi(st[4] * d.price / 50.0) * 50, st[5], st[6], st[7], [fam]])
	return out


## The factory spec (the Stinger GT's is hand-written and the base of the others) and the model. Returns failures.
func _write_car(row: Dictionary) -> int:
	var failures := 0
	var spec_path := "res://data/cars/%s.tres" % row.id
	if not row.spec.is_empty():
		var s: CarSpec = load("res://data/cars/vortek_stinger_gt.tres").duplicate(true)
		s.display_name = row.name
		for k in row.spec:
			if k == "torque":
				var curve := PackedVector2Array()
				for i in range(0, row.spec.torque.size(), 2):
					curve.append(Vector2(row.spec.torque[i], row.spec.torque[i + 1]))
				s.torque_curve = curve
			else:
				s.set(k, row.spec[k])
		if ResourceSaver.save(s, spec_path) != OK:
			failures += 1
	var model := CarModel.new()
	model.id = row.id
	model.display_name = row.name
	model.price = row.price
	var now := load("res://data/cars/models/%s.tres" % row.id) as CarModel  # gen_cars.gd sets these
	model.category = now.category
	model.engine_family = now.engine_family
	model.chassis = now.chassis
	model.durability = now.durability
	model.tyre_width = now.tyre_width
	model.rev_add = now.rev_add
	model.afr_bias = now.afr_bias
	model.adv_bias = now.adv_bias
	model.base_spec = ResourceLoader.load(spec_path, "", ResourceLoader.CACHE_MODE_REPLACE)
	model.stock_parts = now.stock_parts
	var t := Tune.new()
	t.nos_jets_hp = PackedFloat32Array([75.0])
	t.nos_stage_from_gear = PackedInt32Array([1])
	t.final_drive = row.final_drive
	if row.has("launch_rpm"):
		t.launch_rpm = row.launch_rpm
	model.stock_tune = t
	DirAccess.make_dir_recursive_absolute("res://data/cars/models")
	if ResourceSaver.save(model, "res://data/cars/models/%s.tres" % row.id) != OK:
		failures += 1
	return failures
