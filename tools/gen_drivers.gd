extends SceneTree
## Writes the AI driver profiles to data/drivers/*.tres.
## Run headless:  godot --headless --path . -s tools/gen_drivers.gd

const STREET := ["street_cam", "ported_heads", "long_runner", "perf_ignition"]
const TURBO := ["street_cam", "ported_heads", "perf_ignition", "t61_turbo", "high_flow_fuel", "drag_radial", "drag_shocks", "ceramic_clutch"]

# [id, name, reaction mean, spread, shift error rpm, nos from gear, parts, boost, skill]
const DRIVERS := [
	["rookie", "Rusty Dekker", 0.25, 0.08, 400.0, 0, [], 0.0, 1],
	["regular", "Lou Marsh", 0.12, 0.05, 250.0, 0, STREET, 0.0, 2],
	["wildcard", "Ziggy Flint", 0.08, 0.12, 300.0, 0, ["roots_blower", "high_flow_fuel", "drag_radial"], 8.0, 2],
	["sharp", "Kit Navarro", 0.05, 0.03, 150.0, 0, STREET + ["drag_radial"], 0.0, 3],
	["hothead", "Jax Rourke", 0.02, 0.03, 200.0, 2, TURBO, 12.0, 3],
	["veteran", "Old Man Pike", 0.04, 0.01, 60.0, 3, STREET + ["drag_radial", "forged_54"], 0.0, 4],
	["pro", "Dana Voss", 0.03, 0.012, 80.0, 3, TURBO, 12.0, 4],
	["champ", "Ren Takeda", 0.025, 0.01, 50.0, 0, ["forged_54", "race_cam", "race_heads", "single_plane", "race_fuel", "t76_turbo", "drag_4spd", "spool_diff", "ladder_bar", "drag_struts", "wheelie_bars", "et_slick", "twin_disc"], 22.0, 5],
]


const B_STREET := STREET + ["drag_radial"]
const B_BLOWER := ["roots_blower", "high_flow_fuel", "drag_radial"]
const B_T61N := TURBO + ["nos_dual"]
const B_T76 := ["street_cam", "ported_heads", "perf_ignition", "t76_turbo", "race_fuel", "et_slick", "drag_shocks", "twin_disc"]
const B_T76S := ["forged_54", "street_cam", "ported_heads", "perf_ignition", "t76_turbo", "race_fuel", "et_slick", "ladder_bar", "drag_struts", "wheelie_bars", "twin_disc"]
const B_RACE := ["forged_54", "race_cam", "race_heads", "single_plane", "race_fuel", "t76_turbo", "drag_4spd", "spool_diff", "ladder_bar", "drag_struts", "wheelie_bars", "et_slick", "triple_disc"]
## Region bosses: Ren Takeda's race build (no twin-disc) with nitrous.
const B_BOSS := ["forged_54", "race_cam", "race_heads", "single_plane", "race_fuel", "t76_turbo", "drag_4spd", "spool_diff", "ladder_bar", "drag_struts", "wheelie_bars", "pro_slick", "triple_disc", "sequential"]

# Regional rosters: [id, name, reaction mean, spread, shift error, nos from, parts, boost, skill, personality]
const REGIONAL := {
	"sundown": [
		["cal_ortega", "Cal Ortega", 0.10, 0.05, 220.0, 0, B_STREET, 0.0, 2, "Runs a tyre shop, races for the shop sign"],
		["dusty_rhoades", "Dusty Rhoades", 0.09, 0.06, 200.0, 0, B_BLOWER, 8.0, 2, "Blower whine you hear a mile off"],
		["mina_kowalski", "Mina Kowalski", 0.07, 0.04, 160.0, 0, TURBO, 12.0, 3, "Engineer, never smiles at the tree"],
		["sid_barlow", "Sid Barlow", 0.06, 0.05, 180.0, 0, TURBO, 12.0, 3, "Talks a big game"],
		["hector_vail", "Hector Vail", 0.05, 0.03, 140.0, 3, B_T61N, 12.0, 3, "Loves the button"],
		["jolene_pratt", "Jolene Pratt", 0.045, 0.025, 110.0, 0, B_T76, 15.0, 4, "Quiet, consistent, dangerous"],
		["rex_calder", "Rex Calder", 0.04, 0.02, 100.0, 0, B_T76, 18.0, 4, "Desert king for ten years"],
		["ivy_santos", "Ivy Santos", 0.035, 0.015, 80.0, 3, B_BOSS + ["nos_single"], 20.0, 5, "Slicks, wheelie bars and a grudge"],
	],
	"minato": [
		["kenji_mori", "Kenji Mori", 0.06, 0.04, 150.0, 3, B_T61N, 12.0, 3, "Delivers noodles by day"],
		["aya_fujita", "Aya Fujita", 0.05, 0.03, 120.0, 0, B_T76, 15.0, 3, "Builds her own wiring looms"],
		["taro_ishida", "Taro Ishida", 0.045, 0.03, 110.0, 0, B_T76, 18.0, 4, "Highway legend, hates strips"],
		["yuki_nagano", "Yuki Nagano", 0.04, 0.02, 100.0, 0, B_T76S, 18.0, 4, "Never misses a shift"],
		["daisuke_ota", "Daisuke Ota", 0.035, 0.02, 90.0, 0, B_T76S, 22.0, 4, "All boost, all the time"],
		["rina_kato", "Rina Kato", 0.03, 0.015, 80.0, 0, B_T76S, 22.0, 5, "Container-yard queen"],
		["sho_hayama", "Sho Hayama", 0.03, 0.012, 70.0, 3, B_BOSS + ["nos_dual"], 18.0, 5, "Ex-pro, back for the money"],
		["mei_tanabe", "Mei Tanabe", 0.025, 0.01, 60.0, 2, B_BOSS + ["nos_dual"], 22.0, 5, "Bay-side champion"],
	],
	"alpenfeld": [
		["lukas_brenner", "Lukas Brenner", 0.04, 0.02, 100.0, 0, B_T76S, 22.0, 4, "Airfield mechanic"],
		["greta_vogt", "Greta Vogt", 0.035, 0.015, 90.0, 0, B_RACE, 18.0, 4, "Cold-weather specialist"],
		["matteo_ricci", "Matteo Ricci", 0.03, 0.015, 80.0, 0, B_RACE, 20.0, 5, "Came over the pass for this"],
		["sven_aalto", "Sven Aalto", 0.03, 0.012, 70.0, 0, B_RACE, 22.0, 5, "Says nothing, wins a lot"],
		["elise_moreau", "Elise Moreau", 0.028, 0.012, 70.0, 0, B_RACE, 22.0, 5, "Runs the old-runway meets"],
		["jonas_keller", "Jonas Keller", 0.026, 0.01, 60.0, 2, B_BOSS + ["nos_dual"], 22.0, 5, "Precision, no drama"],
		["anke_weiss", "Anke Weiss", 0.024, 0.01, 55.0, 2, B_BOSS + ["nos_triple"], 22.0, 5, "Mountain-pass record holder"],
		["viktor_hale", "Viktor Hale", 0.02, 0.008, 50.0, 1, B_BOSS + ["nos_triple"], 22.0, 5, "The one everyone wants to beat"],
	],
}


## What everyone runs over the quarter mile, weakest first: an even climb, each region starting a little easier than the last one ended.
const PACE := {
	"harlan": [13.1, 12.6, 12.2, 11.9, 11.65, 11.48, 11.32, 11.17],
	"sundown": [11.2, 11.07, 10.95, 10.83, 10.72, 10.61, 10.5, 10.4],
	"minato": [10.55, 10.43, 10.32, 10.21, 10.13, 10.05, 9.97, 9.9],
	"alpenfeld": [9.95, 9.85, 9.75, 9.65, 9.55, 9.46, 9.38, 9.3],
}
## And the seven of the Grand Finals, in the order of AiProfile.finals_field().
const FINALS_PACE := [9.35, 9.3, 9.2, 9.0, 9.1, 9.25, 9.35]


## The power that makes this driver run `et` in their car, shifting and launching as they do.
static func _tweak_for(p: AiProfile, et: float) -> float:
	if p.launch_rpm == 0.0:
		var best := Tuner.best(p.build(), Timeslip.QUARTER_M, null, 1)
		p.launch_rpm = roundf(best.tune.launch_rpm / 100.0) * 100.0
		p.final_drive = snappedf(best.tune.final_drive, 0.01)
	var lo := 0.4
	var hi := 1.9
	for i in 14:
		p.tweak = (lo + hi) / 2.0
		if AiDriver.typical_et(p, p.build().to_spec()) > et:
			lo = p.tweak
		else:
			hi = p.tweak
	return snappedf((lo + hi) / 2.0, 0.001)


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
		p.rank = DRIVERS.find(d)
		p.hireable = p.rank < 5
		p.salary = 150 + 60 * p.skill
		p.car = _car_now("res://data/drivers/%s.tres" % p.id)
		p.tweak = _tweak_for(p, PACE.harlan[p.rank])
		if ResourceSaver.save(p, "res://data/drivers/%s.tres" % p.id) != OK:
			failures += 1
	for region in REGIONAL:
		DirAccess.make_dir_recursive_absolute("res://data/drivers/%s" % region)
		for d in REGIONAL[region]:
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
			p.personality = d[9]
			p.region = region
			p.rank = REGIONAL[region].find(d)
			p.hireable = p.rank < 5
			p.salary = 150 + 60 * p.skill
			p.car = _car_now("res://data/drivers/%s/%s.tres" % [region, p.id])
			p.tweak = _tweak_for(p, PACE[region][p.rank])
			if ResourceSaver.save(p, "res://data/drivers/%s/%s.tres" % [region, p.id]) != OK:
				failures += 1
	var field := AiProfile._finalists()
	for i in field.size():
		var q: AiProfile = ResourceLoader.load(field[i].resource_path, "", ResourceLoader.CACHE_MODE_REPLACE)
		var keep := q.tweak
		q.tweak_finals = _tweak_for(q, FINALS_PACE[i])
		q.tweak = keep
		failures += int(ResourceSaver.save(q, q.resource_path) != OK)
		print("  finals: %s %.2f s (x%.2f)" % [q.display_name, FINALS_PACE[i], q.tweak_finals])
	for region in PACE:
		print("  %s: %s" % [region, ", ".join(AiProfile.for_region(region).map(func(x): return "%s x%.2f" % [x.display_name, x.tweak]))])
	for region in PACE:
		print("  runs %s: %s" % [region, ", ".join(AiProfile.for_region(region).map(func(x): return "%.2f" % AiDriver.typical_et(x, x.build().to_spec())))])
	print("  runs finals: %s" % ", ".join(AiProfile.finals_field().map(func(x): return "%.2f" % AiDriver.typical_et(x, x.build().to_spec()))))
	print("gen_drivers: %d drivers, %d failures" % [DRIVERS.size(), failures])
	quit(1 if failures > 0 else 0)


## The car a driver already has (set by hand in their file): writing them again keeps it.
func _car_now(path: String) -> String:
	var old := load(path) as AiProfile if ResourceLoader.exists(path) else null
	return old.car if old != null else ""
