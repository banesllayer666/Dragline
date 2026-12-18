extends SceneTree
## Writes the AI driver profiles to data/drivers/*.tres.
## Run headless:  godot --headless --path . -s tools/gen_drivers.gd

const STREET := ["street_cam", "ported_heads", "long_runner", "perf_ignition"]
const TURBO := ["street_cam", "ported_heads", "perf_ignition", "t61_turbo", "high_flow_fuel", "drag_radial", "drag_shocks", "ceramic_clutch"]

# [id, name, reaction mean, spread, shift error rpm, nos from gear, parts, boost, skill]
const DRIVERS := [
	["rookie", "Rusty Dekker", 0.22, 0.07, 400.0, 0, [], 0.0, 1],
	["regular", "Lou Marsh", 0.15, 0.045, 250.0, 0, STREET, 0.0, 2],
	["wildcard", "Ziggy Flint", 0.13, 0.11, 300.0, 0, ["roots_blower", "high_flow_fuel", "drag_radial"], 8.0, 2],
	["sharp", "Kit Navarro", 0.10, 0.03, 150.0, 0, STREET + ["drag_radial"], 0.0, 3],
	["hothead", "Jax Rourke", 0.10, 0.085, 200.0, 2, TURBO, 12.0, 3],
	["veteran", "Old Man Pike", 0.095, 0.012, 60.0, 3, STREET + ["drag_radial", "forged_54"], 0.0, 4],
	["pro", "Dana Voss", 0.085, 0.015, 80.0, 3, TURBO, 12.0, 4],
	["champ", "Ren Takeda", 0.075, 0.012, 50.0, 0, ["forged_54", "race_cam", "race_heads", "single_plane", "race_fuel", "t76_turbo", "drag_4spd", "spool_diff", "ladder_bar", "drag_struts", "wheelie_bars", "et_slick", "twin_disc"], 22.0, 5],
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
		["cal_ortega", "Cal Ortega", 0.12, 0.05, 220.0, 0, B_STREET, 0.0, 2, "Runs a tyre shop, races for the shop sign"],
		["dusty_rhoades", "Dusty Rhoades", 0.112, 0.06, 200.0, 0, B_BLOWER, 8.0, 2, "Blower whine you hear a mile off"],
		["mina_kowalski", "Mina Kowalski", 0.104, 0.04, 160.0, 0, TURBO, 12.0, 3, "Engineer, never smiles at the tree"],
		["sid_barlow", "Sid Barlow", 0.096, 0.05, 180.0, 0, TURBO, 12.0, 3, "Talks a big game"],
		["hector_vail", "Hector Vail", 0.089, 0.03, 140.0, 3, B_T61N, 12.0, 3, "Loves the button"],
		["jolene_pratt", "Jolene Pratt", 0.081, 0.025, 110.0, 0, B_T76, 15.0, 4, "Quiet, consistent, dangerous"],
		["rex_calder", "Rex Calder", 0.073, 0.02, 100.0, 0, B_T76, 18.0, 4, "Desert king for ten years"],
		["ivy_santos", "Ivy Santos", 0.065, 0.015, 80.0, 3, B_BOSS + ["nos_single"], 20.0, 5, "Slicks, wheelie bars and a grudge"],
	],
	"minato": [
		["kenji_mori", "Kenji Mori", 0.10, 0.04, 150.0, 3, B_T61N, 12.0, 3, "Delivers noodles by day"],
		["aya_fujita", "Aya Fujita", 0.094, 0.03, 120.0, 0, B_T76, 15.0, 3, "Builds her own wiring looms"],
		["taro_ishida", "Taro Ishida", 0.087, 0.03, 110.0, 0, B_T76, 18.0, 4, "Highway legend, hates strips"],
		["yuki_nagano", "Yuki Nagano", 0.081, 0.02, 100.0, 0, B_T76S, 18.0, 4, "Never misses a shift"],
		["daisuke_ota", "Daisuke Ota", 0.074, 0.02, 90.0, 0, B_T76S, 22.0, 4, "All boost, all the time"],
		["rina_kato", "Rina Kato", 0.068, 0.015, 80.0, 0, B_T76S, 22.0, 5, "Container-yard queen"],
		["sho_hayama", "Sho Hayama", 0.061, 0.012, 70.0, 3, B_BOSS + ["nos_dual"], 18.0, 5, "Ex-pro, back for the money"],
		["mei_tanabe", "Mei Tanabe", 0.055, 0.01, 60.0, 2, B_BOSS + ["nos_dual"], 22.0, 5, "Bay-side champion"],
	],
	"alpenfeld": [
		["lukas_brenner", "Lukas Brenner", 0.085, 0.02, 100.0, 0, B_T76S, 22.0, 4, "Airfield mechanic"],
		["greta_vogt", "Greta Vogt", 0.08, 0.015, 90.0, 0, B_RACE, 18.0, 4, "Cold-weather specialist"],
		["matteo_ricci", "Matteo Ricci", 0.075, 0.015, 80.0, 0, B_RACE, 20.0, 5, "Came over the pass for this"],
		["sven_aalto", "Sven Aalto", 0.07, 0.012, 70.0, 0, B_RACE, 22.0, 5, "Says nothing, wins a lot"],
		["elise_moreau", "Elise Moreau", 0.065, 0.012, 70.0, 0, B_RACE, 22.0, 5, "Runs the old-runway meets"],
		["jonas_keller", "Jonas Keller", 0.06, 0.01, 60.0, 2, B_BOSS + ["nos_dual"], 22.0, 5, "Precision, no drama"],
		["anke_weiss", "Anke Weiss", 0.055, 0.01, 55.0, 2, B_BOSS + ["nos_triple"], 22.0, 5, "Mountain-pass record holder"],
		["viktor_hale", "Viktor Hale", 0.05, 0.008, 50.0, 1, B_BOSS + ["nos_triple"], 22.0, 5, "The one everyone wants to beat"],
	],
	"puerto": [
		["nico_salazar", "Nico Salazar", 0.075, 0.015, 80.0, 0, B_T76S, 22.0, 4, "Laughs all the way down the strip"],
		["paloma_reyes", "Paloma Reyes", 0.071, 0.014, 75.0, 0, B_RACE, 20.0, 4, "Drives the beach bus in the mornings"],
		["tiago_marques", "Tiago Marques", 0.066, 0.013, 70.0, 0, B_RACE, 22.0, 5, "Never in a hurry, except here"],
		["luz_herrera", "Luz Herrera", 0.062, 0.012, 65.0, 2, B_BOSS + ["nos_single"], 22.0, 5, "Rebuilds an engine between two songs"],
		["eddy_duarte", "Big Eddy Duarte", 0.058, 0.012, 65.0, 2, B_BOSS + ["nos_dual"], 22.0, 5, "Carries his own gearbox to the pits"],
		["carmen_vidal", "Carmen Vidal", 0.054, 0.01, 60.0, 2, B_BOSS + ["nos_dual"], 22.0, 5, "The fastest thing on Cane Road"],
		["rafa_montoya", "Rafa Montoya", 0.049, 0.01, 55.0, 1, B_BOSS + ["nos_triple"], 22.0, 5, "Owns the hotel, the bar and the record"],
		["dona_estrella", "Dona Estrella", 0.045, 0.008, 50.0, 1, B_BOSS + ["nos_triple"], 22.0, 5, "Seventy years old, fifty of them undefeated"],
	],
	"karsk": [
		["pavel_orlov", "Pavel Orlov", 0.065, 0.012, 70.0, 0, B_RACE, 22.0, 4, "Warms his hands on the exhaust"],
		["inga_halvorsen", "Inga Halvorsen", 0.061, 0.012, 65.0, 0, B_RACE, 22.0, 5, "Drives on ice for fun"],
		["dmitri_kask", "Dmitri Kask", 0.058, 0.011, 60.0, 2, B_BOSS + ["nos_single"], 22.0, 5, "Refinery night shift, fuel expert"],
		["sanna_virtanen", "Sanna Virtanen", 0.054, 0.01, 60.0, 2, B_BOSS + ["nos_dual"], 22.0, 5, "Rally champion, bored of corners"],
		["bogdan_zima", "Bogdan Zima", 0.051, 0.01, 55.0, 2, B_BOSS + ["nos_dual"], 22.0, 5, "Pulled a locomotive once"],
		["yelena_moroz", "Yelena Moroz", 0.047, 0.009, 50.0, 1, B_BOSS + ["nos_triple"], 22.0, 5, "As cold as the track"],
		["aksel_thorne", "Aksel Thorne", 0.044, 0.008, 45.0, 1, B_BOSS + ["nos_triple"], 22.0, 5, "Waits for spring by winning"],
		["ruslan_karelin", "Ruslan Karelin", 0.04, 0.007, 40.0, 1, B_BOSS + ["nos_triple"], 22.0, 5, "They call him the Colonel"],
	],
	"under": [
		["moth", "Moth", 0.065, 0.015, 80.0, 0, B_T76S, 22.0, 4, "Nobody knows where she lives"],
		["sal_crane", "Sal Crane", 0.058, 0.013, 70.0, 2, B_BOSS + ["nos_dual"], 22.0, 5, "Has never lost a car he owned"],
		["deacon", "Deacon", 0.05, 0.01, 60.0, 2, B_BOSS + ["nos_dual"], 22.0, 5, "Blesses your car before he beats it"],
		["needle", "Needle", 0.043, 0.009, 50.0, 1, B_BOSS + ["nos_triple"], 22.0, 5, "Mixes his own fuel. Don't smoke near him"],
		["mister_night", "Mister Night", 0.035, 0.007, 40.0, 1, B_BOSS + ["nos_triple"], 22.0, 5, "Owns everything down here"],
	],
}
## The cars the new ones turn up in. (The others keep what is in their file.)
const CARS := {
	"nico_salazar": "brennwald_perle", "paloma_reyes": "brennwald_kasten", "tiago_marques": "kanzai_kite", "luz_herrera": "corvara_lancetta", "eddy_duarte": "vortek_hauler", "carmen_vidal": "kanzai_rotor",
	"rafa_montoya": "vortek_starliner", "dona_estrella": "corvara_cuneo", "pavel_orlov": "brennwald_stark", "inga_halvorsen": "nordvik_elk", "dmitri_kask": "ashdown_drover", "sanna_virtanen": "kanzai_arashi",
	"bogdan_zima": "vortek_ox", "yelena_moroz": "nordvik_volt", "aksel_thorne": "nordvik_skoll", "ruslan_karelin": "kanzai_shogun", "moth": "kanzai_pixel", "sal_crane": "vortek_rattler", "deacon": "ashdown_requiem",
	"needle": "ashdown_bluebird", "mister_night": "nocturne",
}


## What everyone runs over the quarter mile, weakest first: an even climb, each region starting a little easier than the last one ended.
const PACE := {
	"harlan": [13.1, 12.6, 12.2, 11.9, 11.65, 11.48, 11.32, 11.17],
	"sundown": [11.2, 11.07, 10.94, 10.82, 10.7, 10.58, 10.46, 10.35],
	"minato": [10.35, 10.23, 10.12, 10.02, 9.92, 9.82, 9.73, 9.64],
	"alpenfeld": [9.62, 9.54, 9.46, 9.38, 9.31, 9.24, 9.17, 9.1],
	"puerto": [9.15, 9.08, 9.01, 8.95, 8.89, 8.84, 8.79, 8.74],
	"karsk": [8.8, 8.74, 8.68, 8.62, 8.57, 8.52, 8.46, 8.4],
}
## Under the town they are timed over the distance of their own place: three in the Storm Drain, two in the Long Tunnel.
const UNDER_PACE := [6.5, 6.2, 5.95, 14.6, 13.9]
## And the seven of the Grand Finals, in the order of AiProfile.finals_field().
const FINALS_PACE := [8.75, 8.65, 8.55, 8.5, 8.4, 8.25, 8.35]


## The power that makes this driver run `et` in their car, shifting and launching as they do.
static func _tweak_for(p: AiProfile, et: float, finish := Timeslip.QUARTER_M) -> float:
	if p.launch_rpm == 0.0:
		var best := Tuner.best(p.build(), finish, null, 1)
		p.launch_rpm = roundf(best.tune.launch_rpm / 100.0) * 100.0
		p.final_drive = snappedf(best.tune.final_drive, 0.01)
	var lo := 0.4
	var hi := 2.6
	for i in 14:
		p.tweak = (lo + hi) / 2.0
		if AiDriver.typical_et(p, p.build().to_spec(), finish) > et:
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
			p.car = CARS.get(p.id, _car_now("res://data/drivers/%s/%s.tres" % [region, p.id]))
			if region == "under":
				p.hireable = false
				p.tweak = _tweak_for(p, UNDER_PACE[p.rank], WorldData.venue("storm_drain" if p.rank < 3 else "long_tunnel").finish_m)
				print("  under: %s x%.2f" % [p.display_name, p.tweak])
			else:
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
