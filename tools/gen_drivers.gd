extends SceneTree
## Writes the AI driver profiles to data/drivers/*.tres.
## Run headless:  godot --headless --path . -s tools/gen_drivers.gd

const STREET := ["street_cam", "ported_heads", "long_runner", "perf_ignition"]
const TURBO := ["street_cam", "ported_heads", "perf_ignition", "t61_turbo", "high_flow_fuel", "drag_radial", "drag_shocks"]

# [id, name, reaction mean, spread, shift error rpm, nos from gear, parts, boost, skill]
const DRIVERS := [
	["rookie", "Rusty Dekker", 0.15, 0.08, 400.0, 0, [], 0.0, 1],
	["regular", "Lou Marsh", 0.0, 0.05, 250.0, 0, STREET, 0.0, 2],
	["wildcard", "Ziggy Flint", -0.05, 0.12, 300.0, 0, ["roots_blower", "high_flow_fuel", "drag_radial"], 8.0, 2],
	["sharp", "Kit Navarro", -0.12, 0.04, 150.0, 0, STREET + ["drag_radial"], 0.0, 3],
	["hothead", "Jax Rourke", -0.25, 0.05, 200.0, 2, TURBO, 12.0, 3],
	["veteran", "Old Man Pike", -0.15, 0.015, 60.0, 3, STREET + ["drag_radial", "forged_54"], 0.0, 4],
	["pro", "Dana Voss", -0.2, 0.03, 80.0, 3, TURBO, 12.0, 4],
	["champ", "Ren Takeda", -0.22, 0.02, 50.0, 0, ["forged_54", "race_cam", "race_heads", "single_plane", "race_fuel", "t76_turbo", "drag_4spd", "spool_diff", "ladder_bar", "drag_struts", "wheelie_bars", "et_slick"], 22.0, 5],
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://data/drivers")
	var failures := 0
	for d in DRIVERS:
		var p := AiProfile.new()
		p.id = d[0]
		p.display_name = d[1]
		p.reaction_mean_s = d[2]
		p.reaction_spread_s = d[3]
		p.shift_error_rpm = d[4]
		p.nos_from_gear = d[5]
		p.parts = PackedStringArray(d[6])
		p.boost_psi = d[7]
		p.skill = d[8]
		if ResourceSaver.save(p, "res://data/drivers/%s.tres" % p.id) != OK:
			failures += 1
	print("gen_drivers: %d drivers, %d failures" % [DRIVERS.size(), failures])
	quit(1 if failures > 0 else 0)
