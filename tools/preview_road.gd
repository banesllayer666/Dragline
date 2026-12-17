extends RefCounted
## Road Week on pictures (tools/preview.ps1 road <folder> [pt|long]): the sheet, the boot, every stage of a day, trouble, and home.
## "long" makes every text a quarter longer, as other languages do, to see what gets cut off before there is a translation.

var _long := false
var _draw


## (Called like the tool's own, so that a page can be stretched first.)
func _shot(g: Control, path: String) -> void:
	if _long:
		await g.get_tree().process_frame
		for x in g.find_children("*", "Control", true, false):
			if (x is Label or x is Button) and not x.has_meta("longer") and RegEx.create_from_string("[a-z]{3}").search(x.text) != null:
				x.set_meta("longer", true)
				x.text += " " + x.text.left(x.text.length() / 4)
	await _draw._shot(g, path)


func run(draw, dir: String, how := "") -> void:
	var p = self
	_draw = draw
	_long = how == "long"
	var pt := how == "pt"
	var root: Window = draw.root
	var s: Node = root.get_node("Session")
	DayEvents.enabled = false
	Settings.hints = false
	if pt:
		Settings.language = "pt_PT"
		Lang.apply()
	s.start_career("normal", 7)
	var c: Career = s.career
	c.money = 23456
	c.loan = 1500
	c.day = 12
	c.tools.assign(["lift", "dyno"])
	c.world.unlocked.assign(["harlan", "sundown", "minato"])
	c.world.region = "minato"
	for id in ["t61_turbo", "high_flow_fuel", "race_heads", "drag_radial", "drag_shocks", "ceramic_clutch", "roll_bar"]:
		s.build.install(PartCatalog.get_part(id))
	for slot in s.build.parts:
		s.build.wear[slot] = float(absi(hash(slot)) % 45)
	for x in [["street_radial", 30.0], ["ceramic_clutch", 0.0], ["stock_diff", 12.0], ["perf_ignition", 22.0], ["stock_5spd", 35.0], ["roll_bar", 0.0]]:
		c.inventory.append(Career.make_item(x[0], x[1], ""))
	c.staff.assign(["apprentice"])
	var g: Control = load("res://src/garage/garage.tscn").instantiate()
	root.add_child(g)
	g.scene_changer = func(_path): pass
	g.go_to("diner")
	await p._shot(g, dir + "/01_diner.png")
	g.open_window("roadweek", "")
	await p._shot(g, dir + "/02_sheet.png")
	g.show_section("roadweek", "boot")
	g._road.toggle_kit("meter")
	await p._shot(g, dir + "/03_boot.png")
	for sc in g._panels.roadweek.find_children("*", "ScrollContainer", true, false):
		sc.scroll_vertical = 1000
	await p._shot(g, dir + "/03_boot_end.png")
	g._road.toggle_part(0)
	g._road.toggle_part(1)
	g._road.toggle_part(3)
	await p._shot(g, dir + "/04_boot_heavy.png")
	g.show_section("roadweek", "rules")
	await p._shot(g, dir + "/05_rules.png")
	g._road.toggle_part(0)
	g._road.sign_up()
	await p._shot(g, dir + "/06_morning.png")
	g.close_window()
	await p._shot(g, dir + "/07_morning_place.png")
	g.open_window("roadweek", "boot")
	await p._shot(g, dir + "/08_boot_on_the_road.png")
	var r := c.road
	r.stage = "track"
	c.hours_left = 12.4
	r.event = {"kind": "breakdown", "slot": "clutch", "grave": false, "kindness": true}
	g.open_window("roadweek", "today")
	await p._shot(g, dir + "/09_trouble.png")
	r.favour = r.field[2].id
	r.event.grave = true
	g._refresh()
	await p._shot(g, dir + "/10_trouble_grave.png")
	r.event = {"kind": "breakdown", "slot": "heads", "grave": false, "kindness": false}
	g._refresh()
	await p._shot(g, dir + "/11_trouble_heat.png")
	r.event = {"kind": "stranded", "id": r.field[2].id}
	g._refresh()
	await p._shot(g, dir + "/12_stranded.png")
	g.close_window()
	await p._shot(g, dir + "/13_stranded_place.png")
	g.open_window("roadweek", "today")
	g._road.answer("pull")
	await p._shot(g, dir + "/14_track.png")
	RoadWeek.note_pass(c, 11.234)
	s.build.tune.boost_psi -= 3.0
	r.laid = "gearbox"
	s.build.wear["gearbox"] = 100.0
	g._refresh()
	await p._shot(g, dir + "/15_track_laid_up.png")
	r.laid = ""
	g.close_window()
	await p._shot(g, dir + "/16_track_place.png")
	var strip = draw.Canvas.new()
	draw._race(strip, RoadWeek.venue(c).id, s.build.model.id, s.build.model.id, 1)
	strip.save(dir + "/16_track_race.png")
	s.build.add_fault("ignition_coil", 100.0)
	s.build.add_fault("clutch_slip", 100.0)
	for f in s.build.faults:
		f.diagnosed = true
	g.open_window("service")
	await p._shot(g, dir + "/17_service.png")
	g.open_window("parts")
	await p._shot(g, dir + "/18_parts.png")
	g.open_window("roadweek", "today")
	g._road.close_day()
	await p._shot(g, dir + "/19_evening.png")
	g.close_window()
	await p._shot(g, dir + "/20_evening_place.png")
	g.open_window("roadweek", "table")
	await p._shot(g, dir + "/21_table.png")
	s.build.faults.clear()
	for d in 4:
		g._road.sleep()
		if d == 1:
			await p._shot(g, dir + "/22_morning_later.png")
		c.road.event = {}
		c.road.stage = "track"
		RoadWeek.note_pass(c, 11.1 + d * 0.07)
		g._road.close_day()
	g._refresh()
	await p._shot(g, dir + "/23_last_evening.png")
	g._road.sleep()
	await p._shot(g, dir + "/24_home.png")
	g.close_window()
	await p._shot(g, dir + "/25_garage.png")
	for i in 4:
		var cup: Dictionary = c.records.cups[0].duplicate()
		cup.place = i + 1
		c.records.cups.append(cup)
	g._clear_news()
	g.race_message = ""
	g._refresh()
	await p._shot(g, dir + "/26_shelf.png")
	g.open_window("car", "mine")
	await p._shot(g, dir + "/27_sheet_of_the_car.png")
	g.open_window("roadweek", "")
	await p._shot(g, dir + "/28_next_one.png")
	g.queue_free()
