extends GutTest
## Every garage tab at 480×270 with the longest realistic content: nothing off screen, cut off at the side
## or on top of something else. Inside a scroll area only the width has to fit.

const SCREEN := Rect2(0, 0, 480, 270)

var g: Node


func after_each():
	Net.disconnect_from_server()
	Net.transport = Callable()
	Net.stake_note = ""
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _open() -> void:
	g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass


## A late career: long part names in the Kessler line, worn and faulty, full garage, team, sponsors, meet, loan.
func _rich_career() -> void:
	Session.start_career("hardcore", 7)
	var c := Session.career
	c.money = 123456
	c.loan = 3999
	c.reputation = 100
	c.tools.assign(Career.TOOLS.keys())
	for id in ["roots_blower", "race_fuel", "stroker_58", "race_heads", "long_runner", "race_cam", "nos_triple", "close_ratio_5",
			"twin_disc", "drag_struts", "ladder_bar", "wheelie_bars", "perf_ignition", "spool_diff", "drag_radial"]:
		Session.build.install(PartCatalog.get_part(id), "kessler")
		c.inventory.append(Career.make_item(id, 88.0, "", "kessler"))
	for slot in Session.build.parts:
		Session.build.wear[slot] = 100.0
		for f in FaultCatalog.for_slot(slot):
			Session.build.add_fault(f.id, 100.0)
	for f in Session.build.faults:
		f.diagnosed = true
	for i in 3:
		c.cars.append(CarSave.to_dict(Session.build, Session.livery))
	for p in AiProfile.for_region("harlan").slice(0, 2):
		c.contracts.append({"id": p.id, "loyalty": 100})
	c.staff.assign(["apprentice", "mechanic"])
	c.sign_sponsor("Brennwald Bearings")
	c.sign_sponsor("Night Owl Energy")
	c.meet = {"region": "harlan", "until": 12, "et": 12.345, "order": ["player", "rookie"]}


func _online() -> void:
	Net.transport = func(_m): pass
	Net.receive({"t": "welcome", "id": 1.0, "server": "s"})
	var long := "WWWWWWWWWWWWWWWW"
	Net.receive({"t": "lobby", "players": [{"id": 1, "name": long, "room": 1}, {"id": 2, "name": long, "room": 1}],
		"rooms": [{"id": 1, "host": 1, "format": "heads_up", "size": 2, "members": [1, 2], "started": false, "stake": {"type": "pink"},
			"offers": {"2": {"model": "Vortek Stinger GT", "value": 12345, "class": "Street"}}}]})
	var rows := []
	for i in 5:
		rows.append({"name": long, "et": 12.345, "mph": 123.4, "car": "Vortek Stinger GT"})
	Net.receive({"t": "ladder", "classes": {"Street": rows, "Sport": rows, "Open": rows}})


func _scroll_of(c: Control) -> ScrollContainer:
	var p := c.get_parent()
	while p != null and p != g:
		if p is ScrollContainer:
			return p
		p = p.get_parent()
	return null


## What is wrong on the tab now.
func _problems(tab: String) -> Array[String]:
	var out: Array[String] = []
	var placed: Array = []
	for c: Control in g.find_children("*", "Control", true, false):
		if not (c is BaseButton or c is Label or c is LineEdit or c is SpinBox or c is ItemList) or not c.is_visible_in_tree() \
				or c.is_queued_for_deletion() or c.get_parent() is SpinBox:
			continue
		if "place_view" in g and g.window_open and g.place_view.is_ancestor_of(c):
			continue  # behind the window
		if c.has_meta("thing"):
			continue  # the things of a place are parts of its picture (test_places looks at them)
		if c is Label and c.text == "":
			continue
		var r := c.get_global_rect()
		var what := "%s: %s '%s'" % [tab, c.get_class(), (c.text if "text" in c else "").replace("\n", " | ").left(50)]
		var sc := _scroll_of(c)
		var area := sc.get_global_rect() if sc != null else SCREEN
		if r.position.x < area.position.x - 1.0 or r.end.x > area.end.x + 1.0:
			out.append("%s sticks out sideways: x %d..%d of %d..%d" % [what, r.position.x, r.end.x, area.position.x, area.end.x])
		if sc == null:
			if r.end.y > SCREEN.end.y + 1.0 or r.position.y < -1.0:
				out.append("%s is off the screen: y %d..%d" % [what, r.position.y, r.end.y])
			for q in placed:
				var hit: Rect2 = r.intersection(q.r)
				if hit.size.x > 2.0 and hit.size.y > 2.0:
					out.append("%s covers %s" % [what, q.what])
			placed.append({"r": r, "what": what})
	return out


func _check_all_tabs() -> void:
	var all: Array[String] = []
	for t in g.TABS:
		if Session.career == null and g.CAREER_TABS.has(t):
			continue
		g.select_tab(t)
		for s in (g.sections(t) if not g.sections(t).is_empty() else [""]):
			if s != "":
				g.show_section(t, s)
			await wait_process_frames(3)
			all.append_array(_problems(t + " " + s))
	for p in all:
		gut.p(p)
	assert_eq(all.size(), 0, "layout problems")


func test_rich_career_tabs_fit():
	_rich_career()
	_open()
	await _check_all_tabs()


func test_street_venue_with_stakes_fits():
	_rich_career()
	_open()
	g.select_venue("truck_stop")
	g.set_stake("pink")
	Session.career.pending_raid = {"venue": "truck_stop"}
	g.race_message = "Police! The night is over before it started"
	g.select_tab("race")
	await wait_process_frames(3)
	var p := _problems("race street")
	for x in p:
		gut.p(x)
	assert_eq(p.size(), 0)


func test_friends_tab_fits_with_long_names():
	_rich_career()
	_online()
	_open()
	g.select_tab("friends")
	await wait_process_frames(3)
	var p := _problems("friends")
	for x in p:
		gut.p(x)
	assert_eq(p.size(), 0)


## Same check for another scene (`g` is what _problems looks at).
func _check_scene(scene: Node, name: String) -> void:
	g = scene
	await wait_process_frames(3)
	var p := _problems(name)
	for x in p:
		gut.p(x)
	assert_eq(p.size(), 0, name)


func test_title_fits():
	_rich_career()
	Session.save_build()
	var t: Node = add_child_autofree(load("res://src/menu/title.tscn").instantiate())
	await _check_scene(t, "title")


func test_race_screen_and_pit_panel_fit():
	_rich_career()
	Session.build.faults.clear()
	var p := AiProfile.for_region("harlan")[0]
	Session.event = RaceEvent.best_of_3(RaceEvent.human_entrant("WWWWWWWWWWWWWWWW", Session.build), RaceEvent.ai_entrant(p), 1)
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.scene_changer = func(_p): pass
	await _check_scene(scene, "race start")
	scene.set_physics_process(false)
	scene.run.disqualify("Forfeit")
	var guard := 0
	while not scene._results_shown and guard < 6000:
		scene._step_event()
		guard += 1
	scene.pit_open()
	await _check_scene(scene, "pit stop")


func test_sandbox_tabs_fit():
	_open()
	await _check_all_tabs()
