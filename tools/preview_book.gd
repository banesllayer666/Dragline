extends RefCounted
## The pictures of the glossary that show a screen (tools/preview.ps1 book <folder> [pt]): <folder>/<page id>.png, made smaller
## and saved in art/glossary by hand.


func run(p: RefCounted, dir: String, pt := false) -> void:
	var root: Window = p.root
	var s: Node = root.get_node("Session")
	DayEvents.enabled = false
	Settings.hints = false
	RaceSurprise.chance = 0.0
	WorldState.all_open = true
	Career.any_hour = true
	if pt:
		Settings.language = "pt_PT"
		Lang.apply()
	s.start_career("normal", 7)
	var c: Career = s.career
	c.tools.assign(["lift", "dyno"])
	c.money = 23456
	c.day = 4
	var g: Control = load("res://src/garage/garage.tscn").instantiate()
	root.add_child(g)
	await _part(p, g, "gearbox", "auto_6", dir + "/automatic.png")
	await _part(p, g, "exhaust", "", dir + "/exhaust.png")
	for id in ["auto_6", "t61_turbo", "race_ecu", "wheelie_bars", "high_flow_fuel", "traction_box"]:
		s.build.install(PartCatalog.get_part(id))
	g.close_window()
	g.open_window("tune", "advanced")
	await p._shot(g, dir + "/turning.png")
	for sc in g._panels.tune.find_children("*", "ScrollContainer", true, false):
		sc.scroll_vertical = 1000
	await p._shot(g, dir + "/suspension.png")
	g.close_window()
	g.open_window("tune", "advanced")
	for sc in g._panels.tune.find_children("*", "ScrollContainer", true, false):
		sc.scroll_vertical = 148
	await p._shot(g, dir + "/fuel.png")
	for i in 9:
		c.day = 3 + i / 2
		s.build.tune.launch_rpm = 5900.0 - 250.0 * (i / 2)
		s.build.tune.front_rebound = 5 - i % 3
		var night := Conditions.standard()
		var run := DragRun.new(night.apply(s.build.to_spec()), ChristmasTree.TreeType.PRO, i)
		run.finish_m = Timeslip.QUARTER_M
		var ai := AiDriver.new(AiProfile.get_profile("rookie"), i)
		while run.phase != DragRun.Phase.FINISHED:
			run.step(ai.input_for(run), 1.0 / 120.0)
		Notebook.write(s.build, run, night, "harlan_dragway" if i % 2 else "mill_road", c.day, "Marisol" if i == 6 else "")
		s.build.plugs = Plugs.after(s.build, run.car.spec)
	g.close_window()
	g.open_window("dyno", "notebook")
	await p._shot(g, dir + "/notebook.png")
	Mishap._known(s.build, Mishap.PLUG_FAULT)
	s.build.wear.merge({"short_block": 78.0, "gearbox": 88.0, "tyres": 61.0}, true)
	g.close_window()
	g.open_window("service")
	await p._shot(g, dir + "/mishaps.png")
	s.build.faults.clear()
	g.close_window()
	g.open_window("service")
	await p._shot(g, dir + "/plugs.png")
	g.queue_free()
	# between two rounds: the engine is hot
	var night: RefCounted = load("res://tools/preview_nights.gd").new()
	night.p = p
	night.dir = dir
	var ev := RaceEvent.best_of_3(RaceEvent.human_entrant("You", s.build), RaceEvent.ai_entrant(AiProfile.get_profile("regular")), 5)
	s.venue_id = "harlan_dragway"
	s.event = ev
	var r: Node = load("res://src/race/race.tscn").instantiate()
	r.scene_changer = func(_x): pass
	root.add_child(r)
	r.set_physics_process(false)
	await p.tree.process_frame
	if r.lane_card != null:
		r.take_lane(Lanes.LEFT, 5)
	r.human_input_override = AiDriver.new(AiProfile.get_profile("regular"), 5).input_for
	var n := 0
	while not r._results_shown and n < 120 * 60:
		r._physics_process(1.0 / 120.0)
		n += 1
	ev.engine_c = 112.0
	r.pit_open()
	for i in 4:
		await p.tree.process_frame
	night._draw_race(r, "heat")
	r.queue_free()


func _part(p: RefCounted, g: Control, slot: String, id: String, path: String) -> void:
	g.close_window()
	g.open_window("parts")
	g._slot_select.select(Part.SLOTS.find(slot))
	g._refresh_parts()
	for i in g._part_list.item_count:
		if id != "" and str(g._part_list.get_item_metadata(i).id) == id:
			g._part_list.select(i)
			g._refresh_parts()
			break
	await p._shot(g, path)
