extends SceneTree
## Writes the fault catalogue as .tres from the table below.
## Run headless:  godot --headless --path . -s tools/gen_faults.gd

# [id, name, category, slot, test, effects, clue]
const FAULTS := [
	["head_gasket", "Leaking head gasket", "mechanical", "heads", "compression", {"power_mult": 0.88},
		"Cylinder 3 low on compression - head gasket leaking"],
	["valve_float", "Weak valve springs", "mechanical", "cams", "compression", {"misfire_frac": 0.85},
		"Valves not seating at high rpm - weak valve springs"],
	["driveshaft_crack", "Cracked driveshaft", "mechanical", "differential", "inspect", {"break_part": "driveshaft"},
		"Hairline crack in the driveshaft"],
	["clutch_slip", "Slipping clutch", "mechanical", "clutch", "inspect", {"clutch_lock_mult": 0.4, "efficiency_add": -0.05},
		"Clutch friction plate glazed and worn"],
	["worn_bearings", "Worn main bearings", "mechanical", "short_block", "compression", {"power_mult": 0.94},
		"Low oil pressure, bearing noise - worn main bearings"],
	["ignition_coil", "Failing ignition coil", "electrical", "ignition", "multimeter", {"misfire_frac": 0.7},
		"Coil 5 out of spec - failing ignition coil"],
	["sensor_fault", "Faulty MAP sensor", "electrical", "fuel_system", "scan", {"power_mult": 0.92},
		"MAP sensor reading off - engine running rich"],
	["nos_solenoid", "Dead NOS solenoid", "electrical", "nos", "multimeter", {"nos_fail": true},
		"NOS solenoid coil open circuit"],
	["fuel_pump_relay", "Sticking fuel pump relay", "electrical", "fuel_system", "multimeter", {"cutout": true},
		"Fuel pump relay contacts burnt - cuts out under load"],
	["flat_spot", "Flat-spotted tyres", "tyres", "tyres", "inspect", {"grip_mult": 0.94},
		"Flat spots on both rear tyres"],
	["heat_damage", "Heat-damaged tyres", "tyres", "tyres", "inspect", {"grip_mult": 0.9},
		"Rear tyres blistered from heat"],
	["boost_leak", "Boost leak", "mechanical", "power_adder", "inspect", {"boost_mult": 0.6},
		"Split intercooler hose - boost leak"],
	["broken_piston", "Broken piston", "mechanical", "short_block", "compression", {"break_part": "piston"},
		"No compression in one cylinder - a piston is breaking up", true],
	# What a breakdown on the road leaves behind (Mishap.after): never hidden, as you were there.
	["burst_tyre", "Burst tyre", "tyres", "tyres", "inspect", {"grip_mult": 0.75},
		"One tyre is in shreds - the car stands on its spare wheel", true],
	["blown_engine", "Ruined engine", "mechanical", "short_block", "compression", {"break_part": "engine"},
		"A hole in the block and oil everywhere", true],
	["broken_gearbox", "Damaged gearbox", "mechanical", "gearbox", "inspect", {"shift_mult": 1.8},
		"Bent shift forks - every shift takes much longer", true],
	["dead_turbo", "Dead turbo", "mechanical", "power_adder", "inspect", {"boost_mult": 0.0},
		"The shaft is broken - no boost at all", true],
	["fouled_plug", "Fouled spark plug", "electrical", "ignition", "inspect", {"one_cylinder": true},
		"One plug is black and wet - that cylinder doesn't fire", true],
	["snapped_axle", "Snapped axle", "mechanical", "differential", "inspect", {"break_part": "axle"},
		"One half of the axle turns, the other doesn't", true],
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://data/faults")
	for row in FAULTS:
		var f := Fault.new()
		f.id = row[0]
		f.display_name = row[1]
		f.category = row[2]
		f.slot = row[3]
		f.test = row[4]
		f.effects = row[5]
		f.clue = row[6]
		f.earned = row.size() > 7 and row[7]
		if ResourceSaver.save(f, "res://data/faults/%s.tres" % f.id) != OK:
			printerr("failed to save ", f.id)
	print("wrote %d faults" % FAULTS.size())
	quit()
