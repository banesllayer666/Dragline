extends RefCounted
## The List and perfect shifts in a row on pictures (tools/preview.ps1 list <folder> [pt|long]): the board on the wall by day and by
## night, its pages, a card opened from it, the counter during a run, the slip, the notebook and the statistics. "long" makes
## every text a third longer, as other languages do.

var _long := false
var _draw


func _shot(g: Control, path: String) -> void:
	if _long:
		await g.get_tree().process_frame
		for x in g.find_children("*", "Control", true, false):
			if (x is Label or x is Button) and not x.has_meta("longer") and RegEx.create_from_string("[a-z]{3}").search(x.text) != null:
				x.set_meta("longer", true)
				x.text += x.text.left(ceili(x.text.length() * 0.3))
	await _draw._shot(g, path)


func run(draw, dir: String, how := "") -> void:
	_draw = draw
	_long = how == "long"
	var root: Window = draw.root
	var s: Node = root.get_node("Session")
	DayEvents.enabled = false
	Settings.hints = false
	if how == "pt":
		Settings.language = "pt_PT"
		Lang.apply()
	s.start_career("normal", 7)
	var c: Career = s.career
	c.money = 23456
	c.conditions = Conditions.standard()
	var g: Control = load("res://src/garage/garage.tscn").instantiate()
	root.add_child(g)
	g.scene_changer = func(_path): pass
	await _shot(g, dir + "/01_wall_new_career.png")
	g.open_window("list")
	await _shot(g, dir + "/02_list_new_career.png")
	g.the_list.turn(1)
	await _shot(g, dir + "/03_covered.png")
	g.close_window()
	for r in ["harlan", "sundown"]:
		for p in AiProfile.for_region(r).slice(0, 8 if r == "harlan" else 4):
			c.world.beat(p.id, {"day": 3 + p.rank * 4 + (30 if r == "sundown" else 0), "et": 14.6 - p.rank * 0.43, "finish": Timeslip.QUARTER_M if p.rank % 2 == 0 else Timeslip.EIGHTH_M, "how": "no_clocks" if p.rank == 3 else ""})
	c.world.region = "sundown"
	c.day = 57
	c.world.found_under = true
	c.records.cups.append({"what": "road_week", "day": 40, "region": "sundown", "class": "Open", "place": 2, "avg": 10.1, "car": "vortek_stinger_gt"})
	g.go_to("garage")
	g._refresh()
	await _shot(g, dir + "/04_wall_by_day.png")
	g.open_window("list")
	await _shot(g, dir + "/05_list_half_way.png")
	g.the_list.turn(-1)
	await _shot(g, dir + "/06_all_crossed_out.png")
	g.the_list.region = "under"
	g._refresh()
	await _shot(g, dir + "/07_under.png")
	g.the_list.region = "finals"
	g._refresh()
	await _shot(g, dir + "/08_finals_covered.png")
	g.the_list.region = "sundown"
	g._refresh()
	g.the_list.look_at(TheList.next(c, "sundown"))
	await _shot(g, dir + "/09_card_by_day.png")
	g.close_window()
	c.midnight = true
	g._refresh()
	await _shot(g, dir + "/10_wall_at_night.png")
	g.open_window("list")
	g.the_list.look_at(TheList.next(c, "sundown"))
	await _shot(g, dir + "/11_card_at_night.png")
	g.close_window()
	for p in AiProfile.for_region("sundown").slice(4, 7):
		c.world.beat(p.id, {"day": 60, "et": 11.234, "finish": Timeslip.QUARTER_M, "how": ""})
	g.open_window("list")
	await _shot(g, dir + "/12_only_the_boss.png")
	c.world.unlocked.assign(Array(WorldState.ORDER))
	c.world.region = "finals"
	g.open_window("list")
	await _shot(g, dir + "/13_finals.png")
	g.close_window()
	await _shifts(g, s, c, dir)


## A run with the counter at 1, 3 and after a miss, the slip that knows better, and where it is all kept.
func _shifts(g: Control, s: Node, c: Career, dir: String) -> void:
	s.build.tune.shift_light_rpm = 5000.0
	s.build.tune.launch_rpm = 2500.0
	s.build.apply_clamp()
	var ai := AiDriver.new(AiProfile.get_profile("champ"), 5)
	ai.profile = ai.profile.duplicate()
	ai.profile.shift_error_rpm = 0.0
	var run := DragRun.new(s.build.to_spec(), ChristmasTree.TreeType.PRO, 1)
	var seen := 0
	while run.phase != DragRun.Phase.FINISHED:
		run.step(ai.input_for(run), 1.0 / 120.0)
		var row := ShiftRow.of(run.car.shift_log)
		if int(row.now) > seen:
			seen = int(row.now)
			_hud(run, row, 0.0 if seen == 1 else 1.0, dir + "/2%d_row_%d.png" % [seen, seen])
	s.after_run(run, 1, Conditions.standard(), "sundown_speedway")
	run.data_log.events.append({"t": 0.0, "text": ShiftPoint.words(run)})
	var slip := TimeslipPanel.new()
	slip.show_slip(run)
	var cv: Object = _draw.Canvas.new()
	var paper: Object = _draw._on_canvas("res://src/race/timeslip_panel.gd", cv)
	paper._lines = slip.lines()
	paper._draw()
	cv.save(dir + "/30_slip.png")
	g.open_window("dyno", "")
	g.show_section("dyno", "notebook")
	g._refresh()
	await _shot(g, dir + "/31_notebook.png")
	g.open_window("stats", "")
	g.show_section("stats", "bests")
	g._refresh()
	await _shot(g, dir + "/32_bests.png")


func _hud(run: DragRun, row: Dictionary, age: float, path: String) -> void:
	var cv: Object = _draw.Canvas.new()
	var bd: Object = _draw._on_canvas("res://src/race/backdrop_view.gd", cv)
	bd.venue_id = "sundown_speedway"
	bd.ground_y = 174.0
	bd._draw_backdrop()
	var hud: Object = _draw._on_canvas("res://src/race/hud.gd", cv)
	hud.run = run
	hud.row = row
	hud.row_age = age
	hud.display_speed_mps = run.car.speed_mps
	hud._draw()
	cv.save(path)
