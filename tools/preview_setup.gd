extends RefCounted
## The pages of 0.16's settings (tools/preview.ps1 setup <folder> [pt]): Tune with and without the parts that bring settings,
## and the notebook empty, filled, and after "Use this tune". With `pt`, in Portuguese as far as it is translated.


func run(p: RefCounted, dir: String, pt := false) -> void:
	var root: Window = p.root
	var s: Node = root.get_node("Session")
	DayEvents.enabled = false
	Settings.hints = false
	if pt:
		Settings.language = "pt_PT"
		Lang.apply()
	s.start_career("normal", 7)
	s.career.tools.assign(["lift", "dyno"])
	s.career.money = 23456
	var g: Control = load("res://src/garage/garage.tscn").instantiate()
	root.add_child(g)
	await _page(p, g, "tune", "main", dir + "/tune_main.png")
	await _page(p, g, "tune", "advanced", dir + "/tune_advanced_stock.png")
	await _page(p, g, "dyno", "main", dir + "/dyno_main.png")
	await _page(p, g, "dyno", "notebook", dir + "/notebook_empty.png")
	for id in ["auto_6", "t61_turbo", "race_ecu", "wheelie_bars", "high_flow_fuel", "nos_triple"]:
		s.build.install(PartCatalog.get_part(id))
	await _page(p, g, "tune", "advanced", dir + "/tune_advanced_full.png")
	for sc in g._panels.tune.find_children("*", "ScrollContainer", true, false):
		sc.scroll_vertical = 1000
	await p._shot(g, dir + "/tune_advanced_full_end.png")
	s.build.install(PartCatalog.get_part("traction_box"))
	await _page(p, g, "tune", "advanced", dir + "/tune_advanced_traction.png")
	s.build.install(PartCatalog.get_part("close_ratio_5"))
	s.build.remove("power_adder")
	for i in 9:
		s.career.day = 3 + i / 2
		s.build.tune.launch_rpm = 5900.0 - 250.0 * (i / 2)
		s.build.tune.front_rebound = 5 - i % 3
		if i == 4:
			s.build.install(PartCatalog.get_part("et_slick"))
			s.build.tune.final_drive = 3.9
			s.build.tune.gear_ratios[1] = 1.8
			s.build.tune.ballast_kg = 40.0
			s.build.tune.wheelie_bar = 8
			s.build.tune.timing_by_gear[0] = 6.0
			s.build.apply_clamp()
		var night := Conditions.standard() if i % 2 else Conditions.standard().street()
		var run := DragRun.new(night.apply(s.build.to_spec()), ChristmasTree.TreeType.PRO, i)
		run.finish_m = Timeslip.EIGHTH_M if i in [2, 3] else Timeslip.QUARTER_M
		var ai := AiDriver.new(AiProfile.get_profile("rookie"), i)
		while run.phase != DragRun.Phase.FINISHED:
			run.step(ai.input_for(run), 1.0 / 120.0)
		Notebook.write(s.build, run, night, "harlan_dragway" if i % 2 else "mill_road", s.career.day, "Marisol" if i == 6 else "")
	await _page(p, g, "dyno", "notebook", dir + "/notebook.png")
	g._notebook.sort_by(true)
	await p._shot(g, dir + "/notebook_best.png")
	g._notebook.pick(g._notebook._order.find(4))
	await p._shot(g, dir + "/notebook_many_changes.png")
	s.build.install(PartCatalog.get_part("drag_4spd"))
	g._notebook.use_tune()
	await p._shot(g, dir + "/notebook_used.png")
	g.queue_free()
	var words := Glossary.new()
	root.add_child(words)
	for id in ["suspension", "notebook"]:
		words.show_page(Glossary.PAGES.map(func(x): return x[0]).find(id))
		await p._shot(words, "%s/glossary_%s.png" % [dir, id])


func _page(p: RefCounted, g: Control, tab: String, page: String, path: String) -> void:
	g.close_window()
	g.select_tab(tab)
	g.show_section(tab, page)
	g._refresh()
	await p._shot(g, path)
