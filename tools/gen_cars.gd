extends SceneTree
## Writes the stage-14 car models to data/cars/*.tres (spec) and data/cars/models/*.tres (model), and sets
## the category of the four older ones.
## Run headless:  godot --headless --path . -s tools/gen_cars.gd
## Prints every car's stock quarter mile, cheapest first.

const BOT := preload("res://tests/helpers/bot_driver.gd")
const RPM := [1000, 2000, 3000, 4000, 5000, 6000, 6800, 7000]
## Torque curve shapes, as a share of the peak at each RPM point.
const SHAPE := {
	"torque": [0.74, 0.93, 1.0, 0.97, 0.84, 0.68, 0.54, 0.5],
	"broad": [0.62, 0.79, 0.93, 1.0, 0.98, 0.89, 0.78, 0.74],
	"revs": [0.5, 0.68, 0.83, 0.94, 1.0, 0.98, 0.92, 0.89],
	"turbo": [0.4, 0.62, 0.88, 1.0, 1.0, 0.95, 0.86, 0.82],
	"diesel": [0.7, 1.0, 1.0, 0.93, 0.82, 0.68, 0.5, 0.42],
	"electric": [1.0, 1.0, 1.0, 1.0, 0.86, 0.72, 0.62, 0.58],
}
## Factory gearboxes (1st to top) and how long a change takes.
const GEARS := {
	"1": [[1.18], 0.1],
	"2": [[1.76, 1.0], 0.14],
	"3": [[2.46, 1.46, 1.0], 0.34],
	"4": [[2.52, 1.88, 1.46, 1.0], 0.28],
	"4w": [[3.0, 1.95, 1.35, 1.0], 0.3],
	"5": [[3.35, 1.99, 1.33, 1.0, 0.68], 0.25],
	"5s": [[3.17, 2.05, 1.48, 1.16, 0.97], 0.22],
	"6": [[3.6, 2.2, 1.57, 1.21, 0.97, 0.76], 0.2],
	"6d": [[3.4, 2.18, 1.59, 1.23, 0.99, 0.8], 0.12],
}
## What else makes a car itself: driven wheels (0 rear, 1 front, 2 all), gearbox, final drive, extra revs, tyre width, handling, durability.
const OWN := {
	"vortek_stinger_gt": [0, "5", 3.73, 0, 1.0, 0.5, 1.0],
	"vortek_hauler": [0, "3", 3.9, -800, 0.98, 0.35, 1.4],
	"brennwald_kurz": [1, "5s", 3.9, 200, 1.02, 0.62, 1.15],
	"kanzai_shiro": [0, "5", 4.0, 400, 1.02, 0.66, 1.0],
	"vortek_regent": [0, "3", 3.0, -1200, 0.94, 0.25, 1.45],
	"delorme_puce": [1, "5s", 4.1, 0, 0.96, 0.6, 0.85],
	"brennwald_perle": [0, "4w", 4.1, -900, 0.94, 0.45, 1.5],
	"kanzai_pixel": [1, "5s", 4.6, 1500, 0.94, 0.58, 0.8],
	"kanzai_kite": [0, "5s", 4.3, 700, 0.97, 0.74, 1.1],
	"vortek_bullnose": [0, "3", 4.1, -1300, 0.93, 0.3, 1.5],
	"vortek_hopper": [0, "4", 4.1, 0, 1.04, 0.28, 0.85],
	"brennwald_stark": [0, "5s", 3.9, 300, 1.0, 0.72, 1.2],
	"ashdown_falconer": [0, "4", 3.6, -300, 0.96, 0.55, 0.7],
	"vortek_rattler": [0, "3", 3.8, -300, 1.02, 0.25, 0.65],
	"kanzai_gale": [1, "5s", 4.4, 1500, 1.03, 0.78, 1.1],
	"vortek_kestrel": [0, "4", 3.6, -200, 1.04, 0.55, 0.9],
	"ashdown_wisp": [0, "5s", 4.2, 900, 1.02, 0.92, 0.75],
	"vortek_warden": [0, "6", 3.6, -300, 1.04, 0.5, 1.1],
	"brennwald_kolibri": [2, "6d", 4.0, -200, 1.03, 0.76, 1.05],
	"kanzai_raijin": [2, "6", 4.0, 500, 1.05, 0.76, 1.15],
	"brennwald_heck": [0, "6", 3.7, 900, 1.08, 0.74, 1.2],
	"vortek_mauler": [2, "6d", 4.1, -900, 1.06, 0.42, 1.35],
	"brennwald_sturm": [0, "6d", 3.6, 200, 1.07, 0.78, 1.0],
	"vortek_stinger_r": [0, "6", 3.73, 300, 1.1, 0.72, 0.95],
	"kanzai_kaminari": [0, "6d", 4.2, 1400, 1.14, 0.9, 0.7],
	"kanzai_oni": [2, "6d", 3.8, 0, 1.1, 0.84, 1.0],
	"corvara_fulmine": [0, "6", 3.7, 1400, 1.08, 0.78, 0.6],
	"brennwald_blitz": [0, "6d", 3.9, 1900, 1.13, 0.94, 0.9],
	"brennwald_rakete": [2, "6d", 3.5, 1800, 1.13, 0.92, 0.8],
	"corvara_tempesta": [2, "6d", 3.7, 1500, 1.14, 0.82, 0.65],
	"vortek_spectre": [0, "6d", 3.5, 0, 1.14, 0.84, 0.85],
	"vortek_reaper": [0, "4", 3.6, 400, 1.2, 0.45, 0.45],
	"ashdown_paragon": [0, "6", 3.4, 500, 1.1, 0.86, 0.7],
	"nordvik_skoll": [0, "6d", 3.4, 1000, 1.15, 0.86, 0.7],
	"corvara_zenit": [0, "6d", 3.5, 1500, 1.16, 0.88, 0.55],
	"brennwald_kasten": [0, "4w", 4.6, -1200, 0.92, 0.22, 1.4],
	"kanzai_mame": [0, "5s", 4.1, 500, 0.98, 0.86, 1.3],
	"vortek_starliner": [0, "3", 3.2, -1000, 0.95, 0.24, 1.2],
	"ashdown_drover": [2, "4w", 4.3, -1200, 0.95, 0.2, 1.7],
	"kanzai_tabi": [2, "5", 3.9, 0, 1.02, 0.66, 1.3],
	"vortek_marshal": [0, "4", 3.9, -300, 1.06, 0.4, 0.9],
	"corvara_lancetta": [2, "5s", 4.0, 0, 1.02, 0.84, 0.6],
	"vortek_deuce": [0, "3", 3.7, -200, 1.08, 0.3, 0.75],
	"kanzai_arashi": [2, "5s", 4.1, 500, 1.04, 0.82, 1.0],
	"corvara_cuneo": [0, "5s", 3.6, 600, 1.12, 0.6, 0.45],
	"nordvik_volt": [2, "1", 3.6, 2500, 1.05, 0.64, 1.6],
	"ashdown_meteor": [2, "6d", 3.6, 1500, 1.22, 0.98, 0.5],
	"vortek_rail": [0, "2", 3.4, 600, 1.3, 0.3, 0.35],
	"vortek_outlaw": [0, "3", 3.8, 700, 1.28, 0.42, 0.38],
	"vortek_interceptor": [0, "4", 3.4, -400, 1.02, 0.58, 1.8],
	"ashdown_requiem": [0, "3", 3.3, -1300, 0.93, 0.15, 1.6],
	"corvara_gelato": [1, "4w", 4.7, -900, 0.9, 0.18, 1.1],
	"corvara_pulce": [0, "4w", 4.8, -400, 0.86, 0.52, 1.0],
	"kanzai_rotor": [0, "5s", 4.2, 2300, 1.03, 0.84, 0.5],
	"vortek_ox": [0, "6", 3.6, -2600, 1.12, 0.16, 2.0],
	"nordvik_elk": [1, "5", 3.8, -600, 1.0, 0.5, 1.9],
	"kanzai_shogun": [2, "6d", 3.5, -200, 1.05, 0.48, 1.7],
	"ashdown_bluebird": [0, "4w", 3.2, -2200, 0.84, 0.28, 0.8],
	"nordvik_lyn": [2, "1", 3.9, 2800, 1.0, 0.8, 1.4],
	"brennwald_droschke": [0, "4w", 3.5, -2400, 0.9, 0.34, 2.0],
	"kanzai_bongo": [0, "5s", 5.2, 1400, 0.86, 0.4, 1.1],
	"nordvik_kloss": [0, "4w", 3.7, -700, 0.96, 0.42, 1.8],
	"vortek_caravan": [1, "5", 3.9, -600, 1.0, 0.36, 1.2],
	"brennwald_duene": [0, "4w", 4.2, -700, 1.06, 0.52, 1.2],
	"vortek_vandal": [0, "5", 3.6, -200, 1.0, 0.46, 0.9],
	"nordvik_mus": [1, "1", 4.3, 800, 0.95, 0.5, 1.5],
	"vortek_drifter": [0, "4", 3.4, -500, 1.04, 0.38, 1.1],
	"brennwald_winter": [2, "5", 3.9, 0, 1.0, 0.58, 1.2],
	"kanzai_suzume": [0, "5s", 4.1, 500, 1.02, 0.6, 0.95],
	"vortek_bellaire": [0, "3", 3.4, -1000, 0.98, 0.26, 1.0],
	"brennwald_konsul": [0, "5", 3.2, -100, 1.06, 0.44, 0.45],
	"kanzai_tombo": [0, "5", 3.9, 300, 0.98, 0.62, 1.0],
	"delorme_mistral": [0, "5s", 4.2, 600, 0.98, 0.68, 0.8],
	"vortek_shade": [0, "4", 3.4, -900, 1.04, 0.42, 1.0],
	"ashdown_rogue": [0, "4", 3.5, -100, 1.1, 0.44, 0.75],
	"brennwald_baron": [0, "6d", 3.7, 1600, 1.1, 0.76, 0.5],
	"vortek_behemoth": [2, "6d", 3.6, -600, 1.14, 0.46, 1.1],
	"kanzai_kamakiri": [1, "5s", 3.6, 1500, 1.24, 0.5, 0.5],
	"vortek_longnose": [0, "4", 3.9, 200, 1.16, 0.34, 0.6],
	"delorme_tonnerre": [2, "5s", 3.9, 800, 1.12, 0.86, 0.4],
	"nordvik_storm": [2, "1", 3.0, 4200, 1.22, 0.84, 1.2],
	"nocturne": [2, "6d", 3.3, 1200, 1.26, 0.9, 1.1],
}
## Factory parts that differ from the stock set.
const FIT := {
	"stock": {},
	"sport": {"fuel_system": "high_flow_fuel", "tyres": "drag_radial", "gearbox": "close_ratio_5"},
	"super": {"fuel_system": "race_fuel", "tyres": "drag_radial", "gearbox": "close_ratio_5", "clutch": "twin_disc", "suspension_rear": "drag_shocks"},
	"hyper": {"fuel_system": "race_fuel", "tyres": "et_slick", "gearbox": "drag_4spd", "clutch": "twin_disc", "suspension_rear": "ladder_bar",
		"suspension_front": "drag_struts"},
}

# [id, name, category, price, mass, peak torque Nm, shape, rear weight, cg height, wheelbase, drag area, fit]
const CARS := [
	["vortek_regent", "Vortek Regent", "Classic", 2500, 1980.0, 500, "torque", 0.44, 0.56, 3.1, 0.98, "stock"],
	["delorme_puce", "Delorme Puce", "Hot hatch", 3000, 870.0, 205, "revs", 0.42, 0.5, 2.4, 0.6, "stock"],
	["brennwald_perle", "Brennwald Perle", "Classic", 3200, 830.0, 205, "broad", 0.58, 0.52, 2.4, 0.68, "stock"],
	["kanzai_pixel", "Kanzai Pixel", "Hot hatch", 3800, 840.0, 225, "turbo", 0.43, 0.55, 2.3, 0.64, "stock"],
	["kanzai_kite", "Kanzai Kite", "Sports", 4000, 960.0, 270, "revs", 0.46, 0.48, 2.4, 0.6, "stock"],
	["vortek_bullnose", "Vortek Bullnose", "Truck", 4500, 1480.0, 420, "torque", 0.46, 0.62, 2.9, 0.98, "stock"],
	["vortek_hopper", "Vortek Hopper", "Classic", 5500, 1290.0, 385, "broad", 0.5, 0.66, 2.75, 0.92, "stock"],
	["brennwald_stark", "Brennwald Stark", "Sports", 7200, 1200.0, 376, "revs", 0.48, 0.5, 2.56, 0.66, "stock"],
	["ashdown_falconer", "Ashdown Falconer", "Classic", 8500, 1180.0, 385, "broad", 0.49, 0.48, 2.5, 0.62, "stock"],
	["vortek_rattler", "Vortek Rattler", "Classic", 9000, 1010.0, 350, "broad", 0.54, 0.52, 2.7, 0.9, "stock"],
	["kanzai_gale", "Kanzai Gale", "Modern", 10500, 1350.0, 440, "turbo", 0.5, 0.5, 2.55, 0.68, "sport"],
	["vortek_kestrel", "Vortek Kestrel", "Classic", 11000, 1350.0, 470, "broad", 0.52, 0.46, 2.49, 0.64, "sport"],
	["ashdown_wisp", "Ashdown Wisp", "Track", 12000, 640.0, 235, "revs", 0.58, 0.42, 2.3, 0.6, "sport"],
	["vortek_warden", "Vortek Warden", "Muscle", 12500, 1580.0, 580, "broad", 0.48, 0.52, 2.75, 0.74, "sport"],
	["brennwald_kolibri", "Brennwald Kolibri", "Hot hatch", 13500, 1390.0, 530, "turbo", 0.49, 0.5, 2.62, 0.68, "sport"],
	["kanzai_raijin", "Kanzai Raijin", "Sports", 14500, 1430.0, 575, "turbo", 0.49, 0.48, 2.55, 0.62, "sport"],
	["brennwald_heck", "Brennwald Heck", "Sports", 15400, 1300.0, 490, "revs", 0.6, 0.47, 2.35, 0.6, "sport"],
	["vortek_mauler", "Vortek Mauler", "Truck", 17600, 1950.0, 860, "torque", 0.47, 0.6, 3.1, 0.95, "super"],
	["brennwald_sturm", "Brennwald Sturm", "Modern", 20000, 1620.0, 760, "turbo", 0.5, 0.48, 2.8, 0.66, "super"],
	["vortek_stinger_r", "Vortek Stinger R", "Muscle", 22500, 1640.0, 820, "broad", 0.49, 0.5, 2.75, 0.7, "super"],
	["kanzai_kaminari", "Kanzai Kaminari", "Track", 26500, 1180.0, 660, "revs", 0.52, 0.43, 2.6, 0.72, "super"],
	["kanzai_oni", "Kanzai Oni", "Modern", 29500, 1690.0, 1000, "turbo", 0.54, 0.47, 2.78, 0.66, "super"],
	["corvara_fulmine", "Corvara Fulmine", "Supercar", 34500, 1430.0, 880, "revs", 0.58, 0.42, 2.5, 0.64, "super"],
	["brennwald_blitz", "Brennwald Blitz", "Track", 39500, 1290.0, 860, "revs", 0.62, 0.42, 2.46, 0.68, "super"],
	["brennwald_rakete", "Brennwald Rakete", "Supercar", 46500, 1500.0, 960, "revs", 0.6, 0.43, 2.65, 0.64, "super"],
	["corvara_tempesta", "Corvara Tempesta", "Supercar", 64000, 1410.0, 1060, "revs", 0.6, 0.42, 2.66, 0.62, "super"],
	["vortek_spectre", "Vortek Spectre", "Supercar", 72000, 1420.0, 1160, "broad", 0.6, 0.41, 2.71, 0.6, "super"],
	["vortek_reaper", "Vortek Reaper", "Track", 88000, 1150.0, 1050, "broad", 0.56, 0.46, 2.9, 0.62, "hyper"],
	["ashdown_paragon", "Ashdown Paragon", "Hypercar", 115000, 1400.0, 1100, "turbo", 0.59, 0.4, 2.8, 0.5, "hyper"],
	["nordvik_skoll", "Nordvik Skoll", "Hypercar", 140000, 1360.0, 1110, "turbo", 0.6, 0.4, 2.67, 0.56, "hyper"],
	["corvara_zenit", "Corvara Zenit", "Hypercar", 165000, 1280.0, 1120, "turbo", 0.61, 0.39, 2.7, 0.55, "hyper"],
	# Stage 16
	["brennwald_kasten", "Brennwald Kasten", "Truck", 4800, 1230.0, 320, "torque", 0.55, 0.68, 2.4, 1.15, "stock"],
	["kanzai_mame", "Kanzai Mame", "Sports", 6000, 950.0, 290, "revs", 0.49, 0.45, 2.27, 0.6, "stock"],
	["vortek_starliner", "Vortek Starliner", "Classic", 7800, 1720.0, 540, "torque", 0.46, 0.58, 3.0, 1.0, "stock"],
	["ashdown_drover", "Ashdown Drover", "Truck", 9800, 1850.0, 500, "torque", 0.5, 0.72, 2.6, 1.1, "stock"],
	["kanzai_tabi", "Kanzai Tabi", "Modern", 13000, 1470.0, 550, "turbo", 0.5, 0.5, 2.7, 0.74, "sport"],
	["vortek_marshal", "Vortek Marshal", "Muscle", 14000, 1610.0, 650, "broad", 0.46, 0.52, 2.8, 0.8, "sport"],
	["corvara_lancetta", "Corvara Lancetta", "Hot hatch", 15500, 1200.0, 500, "turbo", 0.46, 0.52, 2.48, 0.74, "sport"],
	["vortek_deuce", "Vortek Deuce", "Classic", 16500, 980.0, 520, "broad", 0.55, 0.52, 2.7, 0.95, "sport"],
	["kanzai_arashi", "Kanzai Arashi", "Modern", 14800, 1310.0, 590, "turbo", 0.47, 0.5, 2.52, 0.72, "sport"],
	["corvara_cuneo", "Corvara Cuneo", "Supercar", 43000, 1480.0, 940, "revs", 0.59, 0.41, 2.5, 0.68, "super"],
	["nordvik_volt", "Nordvik Volt", "Modern", 60000, 2050.0, 1980, "electric", 0.52, 0.42, 2.9, 0.58, "super"],
	["ashdown_meteor", "Ashdown Meteor", "Track", 125000, 1000.0, 950, "turbo", 0.6, 0.38, 2.9, 0.56, "hyper"],
	# Stage 18: kinds of car there were none of
	["corvara_pulce", "Corvara Pulce", "Classic", 2200, 530.0, 135, "broad", 0.6, 0.5, 1.85, 0.58, "stock"],
	["corvara_gelato", "Corvara Gelato", "Truck", 4300, 1420.0, 330, "torque", 0.46, 0.75, 2.6, 1.3, "stock"],
	["ashdown_requiem", "Ashdown Requiem", "Classic", 5200, 2250.0, 620, "torque", 0.52, 0.62, 3.6, 1.02, "stock"],
	["vortek_interceptor", "Vortek Interceptor", "Muscle", 10200, 1830.0, 640, "broad", 0.46, 0.53, 2.95, 0.82, "sport"],
	["nordvik_elk", "Nordvik Elk", "Modern", 11500, 1480.0, 560, "turbo", 0.42, 0.54, 2.66, 0.76, "sport"],
	["kanzai_rotor", "Kanzai Rotor", "Sports", 15800, 1230.0, 420, "revs", 0.5, 0.44, 2.43, 0.58, "sport"],
	["vortek_ox", "Vortek Ox", "Truck", 19800, 2950.0, 1750, "diesel", 0.5, 0.7, 3.9, 1.35, "super"],
	["nordvik_lyn", "Nordvik Lyn", "Hot hatch", 21500, 1380.0, 1010, "electric", 0.5, 0.42, 2.6, 0.64, "sport"],
	["kanzai_shogun", "Kanzai Shogun", "Modern", 24500, 2100.0, 1010, "broad", 0.48, 0.52, 3.1, 0.74, "super"],
	["ashdown_bluebird", "Ashdown Bluebird", "Classic", 38000, 1650.0, 1100, "torque", 0.55, 0.6, 3.3, 1.15, "sport"],
	["vortek_rail", "Vortek Rail", "Track", 68000, 640.0, 760, "broad", 0.72, 0.34, 4.6, 0.8, "hyper"],
	["vortek_outlaw", "Vortek Outlaw", "Track", 98000, 1150.0, 1180, "broad", 0.55, 0.48, 2.9, 0.72, "hyper"],
	# Stage 23: the gaps (docs/superpowers/specs/2026-12-17-twenty-cars-design.md)
	["brennwald_droschke", "Brennwald Droschke", "Classic", 1900, 1390.0, 300, "diesel", 0.47, 0.56, 2.8, 0.86, "stock"],
	["kanzai_bongo", "Kanzai Bongo", "Truck", 2600, 690.0, 150, "revs", 0.52, 0.66, 1.9, 0.95, "stock"],
	["nordvik_kloss", "Nordvik Kloss", "Classic", 2900, 1430.0, 390, "turbo", 0.5, 0.58, 2.65, 0.92, "stock"],
	["vortek_caravan", "Vortek Caravan", "Modern", 3600, 1560.0, 440, "turbo", 0.4, 0.64, 2.85, 1.0, "stock"],
	["brennwald_duene", "Brennwald Düne", "Classic", 4100, 600.0, 195, "broad", 0.64, 0.5, 2.0, 0.9, "stock"],
	["vortek_vandal", "Vortek Vandal", "Muscle", 5800, 1330.0, 400, "broad", 0.44, 0.52, 2.55, 0.78, "stock"],
	["nordvik_mus", "Nordvik Mus", "Hot hatch", 6800, 1480.0, 560, "electric", 0.46, 0.5, 2.6, 0.72, "stock"],
	["vortek_drifter", "Vortek Drifter", "Truck", 6900, 1610.0, 560, "torque", 0.41, 0.53, 2.95, 0.88, "stock"],
	["brennwald_winter", "Brennwald Winter", "Modern", 8200, 1490.0, 470, "turbo", 0.42, 0.54, 2.6, 0.78, "stock"],
	["kanzai_suzume", "Kanzai Suzume", "Sports", 8900, 1170.0, 340, "turbo", 0.58, 0.46, 2.4, 0.62, "stock"],
	["vortek_bellaire", "Vortek Bellaire", "Classic", 9200, 1780.0, 560, "torque", 0.45, 0.55, 2.95, 0.96, "stock"],
	["brennwald_konsul", "Brennwald Konsul", "Modern", 9900, 1960.0, 640, "broad", 0.48, 0.52, 3.05, 0.76, "sport"],
	["kanzai_tombo", "Kanzai Tombo", "Classic", 10800, 1080.0, 390, "revs", 0.48, 0.47, 2.3, 0.64, "sport"],
	["delorme_mistral", "Delorme Mistral", "Sports", 12400, 800.0, 270, "revs", 0.62, 0.44, 2.1, 0.56, "sport"],
	["vortek_shade", "Vortek Shade", "Muscle", 13800, 1600.0, 690, "turbo", 0.45, 0.52, 2.75, 0.8, "sport"],
	["ashdown_rogue", "Ashdown Rogue", "Sports", 25500, 1060.0, 640, "broad", 0.52, 0.46, 2.3, 0.74, "sport"],
	["brennwald_baron", "Brennwald Baron", "Modern", 33500, 1780.0, 900, "revs", 0.49, 0.5, 2.9, 0.72, "super"],
	["vortek_behemoth", "Vortek Behemoth", "Truck", 41000, 2400.0, 1380, "broad", 0.48, 0.62, 2.95, 0.98, "super"],
	["kanzai_kamakiri", "Kanzai Kamakiri", "Track", 46000, 820.0, 900, "turbo", 0.34, 0.44, 2.6, 0.6, "hyper"],
	["vortek_longnose", "Vortek Longnose", "Muscle", 52000, 1400.0, 1020, "broad", 0.56, 0.6, 2.8, 0.9, "super"],
	["delorme_tonnerre", "Delorme Tonnerre", "Track", 79000, 950.0, 900, "turbo", 0.57, 0.42, 2.45, 0.72, "super"],
	["nordvik_storm", "Nordvik Storm", "Hypercar", 155000, 2150.0, 2900, "electric", 0.52, 0.38, 2.75, 0.56, "hyper"],
	# In no shop: Mister Night's
	["nocturne", "Nocturne", "Hypercar", 190000, 1120.0, 1240, "broad", 0.58, 0.4, 3.0, 0.42, "hyper"],
]
const OLDER := {"vortek_stinger_gt": "Muscle", "vortek_hauler": "Truck", "brennwald_kurz": "Hot hatch", "kanzai_shiro": "Sports"}


func _initialize() -> void:
	var stock: CarModel = load("res://data/cars/models/vortek_stinger_gt.tres")
	for c in CARS:
		var s := CarSpec.new()
		s.display_name = c[1]
		s.mass_kg = c[4]
		var curve := PackedVector2Array()
		for i in RPM.size():
			curve.append(Vector2(roundf(RPM[i] * (7000.0 + OWN[c[0]][3]) / 7000.0), roundf(c[5] * SHAPE[c[6]][i])))
		s.torque_curve = curve
		s.tyre_grip = 1.45
		s.launch_rpm = 5500.0
		s.rear_weight_fraction = c[7]
		s.cg_height_m = c[8]
		s.wheelbase_m = c[9]
		s.drag_area_m2 = c[10]
		s.nos_hp = 75.0
		s.nos_capacity_s = 10.0
		_own_spec(s, c[0])
		var spec_path := "res://data/cars/%s.tres" % c[0]
		ResourceSaver.save(s, spec_path)
		var m := CarModel.new()
		_own_model(m, c[0])
		m.id = c[0]
		m.display_name = c[1]
		m.category = c[2]
		m.price = c[3]
		m.secret = c[0] == "nocturne"
		m.engine_family = _family(c[0])
		m.chassis = "live_axle" if (c[2] in ["Classic", "Muscle", "Truck"] or c[0] in ["vortek_reaper", "vortek_rail", "vortek_outlaw"]) and OWN[c[0]][0] != 1 else "independent"
		m.base_spec = load(spec_path)
		m.stock_parts = stock.stock_parts.duplicate()
		m.stock_parts.merge(FIT[c[11]], true)
		_own_parts(m)
		m.stock_tune = stock.stock_tune.duplicate()
		m.stock_tune.rev_limiter_rpm = 7000.0 + m.rev_add
		m.stock_tune.shift_light_rpm = 6600.0 + m.rev_add
		m.stock_tune.launch_rpm = _best_launch(m)
		ResourceSaver.save(m, "res://data/cars/models/%s.tres" % c[0])
	for id in OLDER:
		var m: CarModel = load("res://data/cars/models/%s.tres" % id)
		m.category = OLDER[id]
		m.engine_family = _family(id)
		m.chassis = "live_axle" if OLDER[id] in ["Muscle", "Truck"] else "independent"
		m.stock_parts = m.stock_parts.duplicate()
		_own_parts(m)
		_own_model(m, id)
		_own_spec(m.base_spec, id)
		if id != "vortek_stinger_gt":
			var curve := PackedVector2Array()
			for i in m.base_spec.torque_curve.size():
				curve.append(Vector2(roundf(RPM[i] * (7000.0 + m.rev_add) / 7000.0), m.base_spec.torque_curve[i].y))
			m.base_spec.torque_curve = curve
			m.stock_tune = m.stock_tune.duplicate()
			m.stock_tune.final_drive = 0.0
			m.stock_tune.rev_limiter_rpm = 7000.0 + m.rev_add
			m.stock_tune.shift_light_rpm = 6600.0 + m.rev_add
			m.stock_tune.launch_rpm = _best_launch(m)
			ResourceSaver.save(m.base_spec, "res://data/cars/%s.tres" % id)
		ResourceSaver.save(m, "res://data/cars/models/%s.tres" % id)
	for m in CarCatalog.all():
		var r := _quarter(m)
		print("%-18s %-10s $%6d  ET %5.2f  60' %.2f  %.0f mph  launch %d" % [m.display_name, m.category, m.price, r.et, r.sixty_ft,
			r.mph, int(m.stock_tune.launch_rpm)])
	quit()


func _own_spec(s: CarSpec, id: String) -> void:
	var o: Array = OWN[id]
	s.drive = float(o[0])
	s.gear_ratios = PackedFloat32Array(GEARS[o[1]][0])
	s.shift_time_s = GEARS[o[1]][1]
	s.final_drive = o[2]
	s.rev_limiter_rpm = 7000.0 + o[3]
	s.shift_light_rpm = 6600.0 + o[3]
	s.handling = o[5]
	s.drivetrain_efficiency = 0.85 if s.drive < 2.0 else 0.8  # more shafts to turn
	if o[1] == "1":
		s.drivetrain_efficiency = 0.93
		s.idle_rpm = 300.0


func _own_model(m: CarModel, id: String) -> void:
	var o: Array = OWN[id]
	m.rev_add = o[3]
	m.tyre_width = o[4]
	m.durability = o[6]
	if id != "vortek_stinger_gt":  # every engine likes it a little different; the first car is by the book
		m.afr_bias = snappedf((absi((id + "afr").hash()) % 61 - 30) / 100.0, 0.05)
		m.adv_bias = float(absi((id + "adv").hash()) % 5 - 2)


## Whose engine it has: Vorteks the V8, Kanzais their straight-six, the mid-engined exotics a V12, other Europeans a six.
func _family(id: String) -> String:
	if id in ["nordvik_volt", "nordvik_lyn", "nordvik_mus", "nordvik_storm"]:
		return "electric"
	if id in ["corvara_fulmine", "corvara_tempesta", "corvara_zenit", "brennwald_rakete", "nordvik_skoll", "ashdown_paragon", "corvara_cuneo", "ashdown_meteor"]:
		return "exotic_v12"
	if id.begins_with("vortek_"):
		return "vortek_v8"
	return "kanzai_i6" if id.begins_with("kanzai_") else "euro_six"


## The car's own family's engine parts, and the rear suspension kit that fits its axle.
func _own_parts(m: CarModel) -> void:
	if m.engine_family != "vortek_v8":
		var prefix: String = {"kanzai_i6": "k6", "euro_six": "e6", "exotic_v12": "v12", "electric": "ev"}[m.engine_family]
		for slot in ["short_block", "cams", "heads", "intake"]:
			m.stock_parts[slot] = "%s_%s" % [prefix, slot]
	if m.is_electric():
		m.stock_parts.fuel_system = "stock_fuel"
		m.stock_parts.gearbox = "stock_5spd"
		m.stock_parts.erase("nos")
	elif m.stock_parts.gearbox in ["close_ratio_5", "drag_4spd"]:
		m.stock_parts.gearbox = "stock_5spd"  # its own gearbox is the point
	if m.stock_parts.suspension_rear == "ladder_bar" and m.chassis == "independent":
		m.stock_parts.suspension_rear = "drag_irs"


func _quarter(m: CarModel) -> Dictionary:
	return BOT.run_quarter(CarSim.new(CarBuild.stock(m).to_spec()), BOT.new(0))


## The factory launch rpm: the quickest of a few for this car.
func _best_launch(m: CarModel) -> float:
	var best := 4000.0
	var et := 99.0
	for rpm in range(2500, 6001, 500):
		m.stock_tune.launch_rpm = rpm
		var r := _quarter(m)
		if r.et > 0.0 and r.et < et:
			et = r.et
			best = rpm
	return best
