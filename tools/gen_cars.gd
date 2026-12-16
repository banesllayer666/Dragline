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
	["brennwald_heck", "Brennwald Heck", "Sports", 18000, 1300.0, 490, "revs", 0.6, 0.47, 2.35, 0.6, "sport"],
	["vortek_mauler", "Vortek Mauler", "Truck", 21000, 1950.0, 860, "torque", 0.47, 0.6, 3.1, 0.95, "super"],
	["brennwald_sturm", "Brennwald Sturm", "Modern", 24000, 1620.0, 760, "turbo", 0.5, 0.48, 2.8, 0.66, "super"],
	["vortek_stinger_r", "Vortek Stinger R", "Muscle", 27000, 1640.0, 820, "broad", 0.49, 0.5, 2.75, 0.7, "super"],
	["kanzai_kaminari", "Kanzai Kaminari", "Track", 32000, 1180.0, 660, "revs", 0.52, 0.43, 2.6, 0.72, "super"],
	["kanzai_oni", "Kanzai Oni", "Modern", 36000, 1690.0, 1000, "turbo", 0.54, 0.47, 2.78, 0.66, "super"],
	["corvara_fulmine", "Corvara Fulmine", "Supercar", 42000, 1430.0, 880, "revs", 0.58, 0.42, 2.5, 0.64, "super"],
	["brennwald_blitz", "Brennwald Blitz", "Track", 48000, 1290.0, 860, "revs", 0.62, 0.42, 2.46, 0.68, "super"],
	["brennwald_rakete", "Brennwald Rakete", "Supercar", 56000, 1500.0, 960, "revs", 0.6, 0.43, 2.65, 0.64, "super"],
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
	["kanzai_arashi", "Kanzai Arashi", "Modern", 17500, 1310.0, 590, "turbo", 0.47, 0.5, 2.52, 0.72, "sport"],
	["corvara_cuneo", "Corvara Cuneo", "Supercar", 52000, 1480.0, 940, "revs", 0.59, 0.41, 2.5, 0.68, "super"],
	["nordvik_volt", "Nordvik Volt", "Modern", 60000, 2050.0, 1250, "broad", 0.52, 0.42, 2.9, 0.58, "super"],
	["ashdown_meteor", "Ashdown Meteor", "Track", 125000, 1000.0, 950, "turbo", 0.6, 0.38, 2.9, 0.56, "hyper"],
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
			curve.append(Vector2(RPM[i], roundf(c[5] * SHAPE[c[6]][i])))
		s.torque_curve = curve
		s.gear_ratios = PackedFloat32Array([3.35, 1.99, 1.33, 1.0, 0.68])
		s.tyre_grip = 1.45
		s.launch_rpm = 5500.0
		s.rear_weight_fraction = c[7]
		s.cg_height_m = c[8]
		s.wheelbase_m = c[9]
		s.drag_area_m2 = c[10]
		s.nos_hp = 75.0
		s.nos_capacity_s = 10.0
		var spec_path := "res://data/cars/%s.tres" % c[0]
		ResourceSaver.save(s, spec_path)
		var m := CarModel.new()
		m.id = c[0]
		m.display_name = c[1]
		m.category = c[2]
		m.price = c[3]
		m.engine_family = _family(c[0])
		m.chassis = "live_axle" if c[2] in ["Classic", "Muscle", "Truck"] or c[0] == "vortek_reaper" else "independent"
		m.base_spec = load(spec_path)
		m.stock_parts = stock.stock_parts.duplicate()
		m.stock_parts.merge(FIT[c[11]], true)
		_own_parts(m)
		m.stock_tune = stock.stock_tune.duplicate()
		m.stock_tune.launch_rpm = _best_launch(m)
		ResourceSaver.save(m, "res://data/cars/models/%s.tres" % c[0])
	for id in OLDER:
		var m: CarModel = load("res://data/cars/models/%s.tres" % id)
		m.category = OLDER[id]
		m.engine_family = _family(id)
		m.chassis = "live_axle" if OLDER[id] in ["Muscle", "Truck"] else "independent"
		m.stock_parts = m.stock_parts.duplicate()
		_own_parts(m)
		ResourceSaver.save(m, "res://data/cars/models/%s.tres" % id)
	for m in CarCatalog.all():
		var r := _quarter(m)
		print("%-18s %-10s $%6d  ET %5.2f  60' %.2f  %.0f mph  launch %d" % [m.display_name, m.category, m.price, r.et, r.sixty_ft,
			r.mph, int(m.stock_tune.launch_rpm)])
	quit()


## Whose engine it has: Vorteks the V8, Kanzais their straight-six, the mid-engined exotics a V12, other Europeans a six.
func _family(id: String) -> String:
	if id in ["corvara_fulmine", "corvara_tempesta", "corvara_zenit", "brennwald_rakete", "nordvik_skoll", "ashdown_paragon", "corvara_cuneo", "ashdown_meteor"]:
		return "exotic_v12"
	if id.begins_with("vortek_"):
		return "vortek_v8"
	return "kanzai_i6" if id.begins_with("kanzai_") else "euro_six"


## The car's own family's engine parts, and the rear suspension kit that fits its axle.
func _own_parts(m: CarModel) -> void:
	if m.engine_family != "vortek_v8":
		var prefix: String = {"kanzai_i6": "k6", "euro_six": "e6", "exotic_v12": "v12"}[m.engine_family]
		for slot in ["short_block", "cams", "heads", "intake"]:
			m.stock_parts[slot] = "%s_%s" % [prefix, slot]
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
