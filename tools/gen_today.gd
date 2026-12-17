extends SceneTree
## Prints the table of today's runs (CARS in src/today/todays_run.gd): every car with its two kits, set up once by the tuner, so
## that the settings are numbers in a file and never change with the data. It needs a save folder of its own, like the preview:
## run it with the same override.cfg as tools/preview.ps1.

const KITS := {
	"street": ["drag_radial", "perf_ignition", "sport_exhaust"],
	"nitrous": ["drag_radial", "perf_ignition", "nos_single", "street_clutch", "drag_shocks"],
	"turbo": ["drag_radial", "t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_shocks"],
	"strip": ["et_slick", "race_cam", "ported_heads", "perf_ignition", "ceramic_clutch", "six_speed", "limited_slip", "drag_shocks"],
}
const CARS := {
	"vortek_stinger_gt": ["street", "turbo"], "vortek_hauler": ["nitrous", "strip"], "vortek_deuce": ["street", "nitrous"], "vortek_interceptor": ["street", "turbo"],
	"vortek_regent": ["nitrous", "turbo"], "vortek_warden": ["street", "strip"], "vortek_ox": ["turbo", "nitrous"], "vortek_spectre": ["street", "nitrous"],
	"kanzai_gale": ["street", "turbo"], "kanzai_kite": ["strip", "turbo"], "kanzai_raijin": ["street", "nitrous"], "kanzai_shiro": ["strip", "turbo"],
	"kanzai_pixel": ["nitrous", "turbo"], "kanzai_oni": ["street", "strip"], "brennwald_stark": ["street", "strip"], "brennwald_kurz": ["street", "nitrous"],
	"brennwald_perle": ["strip", "turbo"], "brennwald_sturm": ["street", "turbo"], "corvara_lancetta": ["street", "nitrous"], "corvara_fulmine": ["street", "strip"],
	"corvara_tempesta": ["street", "nitrous"], "ashdown_falconer": ["street", "strip"], "ashdown_requiem": ["nitrous", "turbo"], "ashdown_paragon": ["street", "strip"],
	"nordvik_elk": ["street", "turbo"], "delorme_puce": ["nitrous", "turbo"],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var fields := ["launch_rpm", "final_drive", "shift_light_rpm", "rev_limiter_rpm", "boost_psi", "afr", "ignition_adv_deg"]
	for id in CARS:
		for kit in CARS[id]:
			var m = load("res://src/garage/car_catalog.gd").get_model(id)
			var b = load("res://src/garage/car_build.gd").stock(m)
			var cat = load("res://src/garage/part_catalog.gd")
			var fitted := []
			for pid in KITS[kit]:
				var p = cat.equivalent(cat.get_part(pid), m)
				if p != null and b.install(p) == "":
					fitted.append(p.id)
			var fuel = load("res://src/garage/fuel.gd")
			b.tune = load("res://src/garage/tuner.gd").best(b, 402.336, null, 2).tune
			var frame: String = load("res://src/garage/chassis.gd").needed(b)
			if frame != "":
				b.install(cat.get_part(frame))
				fitted.append(frame)
			b.apply_clamp()
			var t := {}
			for f in fields:
				t[f] = snappedf(b.tune.get(f), {"final_drive": 0.01, "boost_psi": 0.1, "afr": 0.1, "ignition_adv_deg": 0.5}.get(f, 50.0))
			t.shift_light_rpm = minf(t.shift_light_rpm, t.rev_limiter_rpm - 150.0)  # the lamp comes before the limiter
			if b.tune.fuel != 0:
				t["fuel"] = b.tune.fuel
			var et: float = load("res://src/race/ai_driver.gd").typical_et(load("res://src/race/ai_profile.gd").get_profile("veteran"), b.to_spec())
			print("%s\t[%s, %s],\t# %.2f s" % [id, JSON.stringify(fitted), JSON.stringify(t), et])
	quit()
