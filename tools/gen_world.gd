extends SceneTree
## Writes regions and venues to data/world/*.tres.
## Run headless:  godot --headless --path . -s tools/gen_world.gd

const Q := 402.336
const E := 201.168

# [id, number, name, feel, air min, air max, humidity min, max, altitude, rain chance]
const REGIONS := [
	["harlan", 1, "Harlan County", "Small-town strip and back roads", 8.0, 30.0, 35.0, 75.0, 150.0, 0.15],
	["sundown", 2, "Sundown Basin", "Hot desert, dry lake beds", 24.0, 42.0, 10.0, 35.0, 900.0, 0.03],
	["minato", 3, "Minato Bay", "Humid port city, highway runs at night", 12.0, 30.0, 60.0, 95.0, 0.0, 0.25],
	["alpenfeld", 4, "Alpenfeld", "Cold airfield and mountain passes", 2.0, 20.0, 40.0, 80.0, 1400.0, 0.2],
	["finals", 5, "Grand Finals", "Invitation only", 15.0, 25.0, 40.0, 60.0, 100.0, 0.0],
]

# [id, name, region, legal, distance]
const VENUES := [
	["harlan_dragway", "Harlan Dragway", "harlan", true, Q],
	["mill_road", "Mill Road", "harlan", false, E],
	["truck_stop", "Truck-stop lot", "harlan", false, E],
	["quarry_road", "Quarry Road", "harlan", false, E],
	["county_fair", "County Fairground", "harlan", false, E],
	["sundown_speedway", "Sundown Speedway", "sundown", true, Q],
	["dry_lake", "Dry Lake", "sundown", false, Q],
	["route9", "Route 9 Overpass", "sundown", false, E],
	["ghost_town", "Ghost Town", "sundown", false, E],
	["canyon_dam", "Canyon Dam", "sundown", false, Q],
	["bayside", "Bayside Drag Park", "minato", true, Q],
	["wangan", "Wangan Stretch", "minato", false, Q],
	["container_yard", "Container Yard", "minato", false, E],
	["neon_row", "Neon Row", "minato", false, E],
	["harbour_bridge", "Harbour Bridge", "minato", false, Q],
	["alpenfeld_airfield", "Alpenfeld Airfield", "alpenfeld", true, Q],
	["pass_road", "Pass Road", "alpenfeld", false, E],
	["old_runway", "Old Runway", "alpenfeld", false, Q],
	["gallery_road", "Gallery Road", "alpenfeld", false, Q],
	["ski_village", "Ski Village", "alpenfeld", false, E],
	["finals_raceway", "Finals Raceway", "finals", true, Q],
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://data/world")
	for r in REGIONS:
		var reg := Region.new()
		reg.id = r[0]
		reg.number = r[1]
		reg.display_name = r[2]
		reg.feel = r[3]
		reg.air_min_c = r[4]
		reg.air_max_c = r[5]
		reg.humidity_min = r[6]
		reg.humidity_max = r[7]
		reg.altitude_m = r[8]
		reg.rain_chance = r[9]
		ResourceSaver.save(reg, "res://data/world/region_%s.tres" % reg.id)
	for i in VENUES.size():
		var v := Venue.new()
		v.id = VENUES[i][0]
		v.display_name = VENUES[i][1]
		v.region = VENUES[i][2]
		v.legal = VENUES[i][3]
		v.finish_m = VENUES[i][4]
		v.order = i
		ResourceSaver.save(v, "res://data/world/venue_%s.tres" % v.id)
	print("wrote %d regions, %d venues" % [REGIONS.size(), VENUES.size()])
	quit()
