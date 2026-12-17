extends RefCounted
## Today's run on pictures (tools/preview.ps1 today <folder> [long]): the title, the page without and with the friends server, the
## computer, the race with a ghost and its card, and test drives. "long" makes every text a third longer, as translations may be.

const DAY := 20804
var p: RefCounted
var dir := ""
var long := false
var _nights: RefCounted


func run(preview: RefCounted, folder: String, p_long: bool) -> void:
	p = preview
	dir = folder
	long = p_long
	_nights = load("res://tools/preview_nights.gd").new()
	_nights.p = p
	_nights.dir = dir
	var root: Window = p.root
	var s: Node = root.get_node("Session")
	var net: Node = root.get_node("Net")
	DayEvents.enabled = false
	Settings.hints = false
	TodaysRun.clock = func(): return DAY * 86400 + 60000
	var t: Control = load("res://src/menu/title.tscn").instantiate()
	root.add_child(t)
	t.scene_changer = func(_x): pass
	await _page(t, "title")
	t.show_today()
	TodaysRun.house(DAY)
	t.today.redraw()
	await _page(t, "page_first")
	s.begin_today("res://src/menu/title.tscn")
	await _race("race", 0.0, 2)
	s.end_today()
	t.today.redraw()
	await _page(t, "page_one_try")
	s.begin_today("res://src/menu/title.tscn")
	await _race("race_red", -1.0, 2)
	s.end_today()
	var book := TodayBook.mine()
	book.trophies = 2
	book.in_a_row = 10
	net.transport = func(_m): pass
	net.receive({"t": "welcome", "id": 1.0, "server": "s"})
	net.receive({"t": "lobby", "players": [{"id": 1.0, "name": "Ana", "room": 0.0}], "rooms": []})
	var rows := []
	var best := book.best_et(DAY)
	for i in 6:
		rows.append({"name": ["Bo", "Ana", "WWWWWWWWWWWWWWWW", "Cy", "Dee", "Edu"][i], "et": best - 0.12 + i * 0.12, "mph": 110.0})
	net.receive({"t": "day_board", "day": DAY, "of": 14, "place": 2, "et": best, "rows": rows, "before": [{"day": DAY - 1, "name": "Cy", "et": 9.876}, {"day": DAY - 2, "name": "Bo", "et": 14.2}]})
	var g := TodaysRun.bare(book.best(DAY))
	g.name = "Bo"
	g.et -= 0.03
	net.receive({"t": "day_ghost", "day": DAY, "run": g})
	t.today.redraw()
	await _page(t, "page_online")
	_scroll(t, 400)
	await _page(t, "page_online_end")
	s.begin_today("res://src/menu/title.tscn")
	await _race("race_last", 0.0, 1)
	s.end_today()
	net.disconnect_from_server()
	t.today.redraw()
	await _page(t, "page_none_left")
	t.queue_free()
	s.start_career("normal", 7)
	s.place = "office"
	var c: Control = load("res://src/garage/garage.tscn").instantiate()
	root.add_child(c)
	c.scene_changer = func(_x): pass
	c.open_window("computer")
	await _page(c, "computer")
	c.open_window("today")
	await _page(c, "garage_page")
	c.close_window()
	c.go_to("garage")
	c.open_window("testdrive")
	c.choose_test_ghost(NextGhost.NEXT)
	await _page(c, "testdrive")
	c.queue_free()
	s.test_drive_m = Timeslip.QUARTER_M
	await _race("testdrive_race", 0.0, 1)


func _scroll(n: Node, to: int) -> void:
	for sc in n.find_children("*", "ScrollContainer", true, false):
		sc.scroll_vertical = to


func _page(n: Control, name: String) -> void:
	if long:
		await p.tree.process_frame
		_stretch(n)
	await p._shot(n, "%s/%s.png" % [dir, name])


func _stretch(n: Node) -> void:
	for c in n.get_children():
		if (c is Label or c is Button) and RegEx.create_from_string("[a-z]{3}").search(c.text) != null and not c.has_meta("long"):
			c.set_meta("long", true)
			c.text += " " + "lorem ipsum dolor sit amet consectetur adipiscing elit sed do eiusmod tempor incididunt ut labore et dolore magna aliqua ut enim ad minim veniam".left(ceili(c.text.length() * 0.3))
		_stretch(c)


## A try: lined up, on the way, and over. `reaction` below 0 is a red light.
func _race(name: String, reaction: float, nos: int) -> void:
	var r: Node = load("res://src/race/race.tscn").instantiate()
	r.scene_changer = func(_x): pass
	p.root.add_child(r)
	r.set_physics_process(false)
	await p.tree.process_frame
	var who := AiProfile.new()
	who.nos_from_gear = nos
	who.reaction_mean_s = reaction + 0.05
	who.reaction_spread_s = 0.0
	who.shift_error_rpm = 80.0
	var ai := AiDriver.new(who, 5)
	r.human_input_override = ai.input_for
	r._physics_process(1.0 / 120.0)
	_nights._draw_race(r, name + "_start")
	var n := 0
	while r.run.phase != DragRun.Phase.FINISHED and n < 120 * 60:
		r._physics_process(1.0 / 120.0)
		n += 1
		if r.run.front_m > 60.0 and not r.has_meta("mid"):
			r.set_meta("mid", true)
			_nights._draw_race(r, name + "_mid")
	for i in 30:
		r._physics_process(1.0 / 120.0)
	if long:
		_stretch(r._ui)
	for i in 60:
		await p.tree.process_frame
	_nights._draw_race(r, name + "_end")
	r.queue_free()
	await p.tree.process_frame
