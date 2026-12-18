extends RefCounted
## Pictures of the lanes and of grudge night: the card before a race, both kinds of track, the meet on a Thursday, the talk and
## the slip without times (tools/preview.ps1 nights <folder> [long]). "long": every text a quarter longer, as in Portuguese.

var p: RefCounted
var dir := ""
var long := false


func run(preview: RefCounted, folder: String, how := "") -> void:
	p = preview
	dir = folder
	long = how == "long"
	if how == "pt":
		Settings.language = "pt_PT"
		Lang.apply()
	var root: Window = p.root
	var s: Node = root.get_node("Session")
	DayEvents.enabled = false
	Settings.hints = false
	RaceSurprise.chance = 0.0
	WorldState.all_open = true
	Career.any_hour = true
	s.start_career("normal", 7)
	var c: Career = s.career
	c.day = 4
	c.money = 8000
	c.conditions = Conditions.standard()
	c.conditions.lane_grip = [1.018, 0.974] as Array[float]
	c.conditions.lane_bump = [22.0, 0.0] as Array[float]
	s.place = "meet"
	s.venue_id = "mill_road"
	var g: Control = load("res://src/garage/garage.tscn").instantiate()
	root.add_child(g)
	await _page(g, "meet_thursday")
	g.open_window("grudge")
	await _page(g, "grudge_open")
	g.grudge_page._go_to("hothead")
	g.grudge_page.sum = 250
	g.grudge_page.start = 4
	g.grudge_page.make_offer()
	await _page(g, "grudge_more")
	g.grudge_page.say_yes()
	await _page(g, "grudge_deal")
	g.grudge_page._go_to("sharp")
	for i in 3:
		g.grudge_page.start = 4
		g.grudge_page.sum = 250
		g.grudge_page.make_offer()
	await _page(g, "grudge_no")
	c.day = 2
	g._refresh()
	await _page(g, "grudge_other_day")
	c.day = 4
	var them := AiProfile.get_profile("hothead")
	var ev := GrudgeNight.event(c, RaceEvent.human_entrant("You", s.build), GrudgeNight.entrant(c, them, RaceEvent.ai_entrant(them)), 5)
	g.queue_free()
	await _race(ev, "grudge_race", true)
	ev = RaceEvent.best_of_3(RaceEvent.human_entrant("You", s.build), RaceEvent.ai_entrant(AiProfile.get_profile("regular")), 5)
	ev.conditions = c.conditions
	ev.lanes.called = 0
	s.venue_id = "harlan_dragway"
	await _race(ev, "lanes", false)


func _page(g: Node, name: String) -> void:
	if long:
		await p.tree.process_frame
		_stretch(g)
	await p._shot(g, "%s/%s.png" % [dir, name])


## A quarter more of every text that isn't a number.
func _stretch(n: Node) -> void:
	for c in n.get_children():
		if (c is Label or c is Button) and c.text.length() > 4 and not c.has_meta("long"):
			c.set_meta("long", true)
			c.text += " " + "lorem ipsum dolor sit amet consectetur adipiscing elit sed do eiusmod tempor".left(roundi(c.text.length() * 0.22))
		_stretch(c)


## The race as it stands: with the card (if it asks), lined up, and after it.
func _race(ev: RaceEvent, name: String, grudge: bool) -> void:
	var s: Node = p.root.get_node("Session")
	s.event = ev
	var r: Node = load("res://src/race/race.tscn").instantiate()
	r.scene_changer = func(_x): pass
	p.root.add_child(r)
	r.set_physics_process(false)
	await p.tree.process_frame
	if r.lane_card != null:
		if long:
			_stretch(r.lane_card)
			r.lane_card.reset_size()
		for i in 4:
			await p.tree.process_frame
		_draw_race(r, name + "_card")
		r.take_lane(Lanes.LEFT, 5)
	_draw_race(r, name + "_start")
	var ai := AiDriver.new(AiProfile.get_profile("champ"), 5)
	r.human_input_override = ai.input_for
	var n := 0
	while not r._results_shown and n < 120 * 60:
		r._physics_process(1.0 / 120.0)
		n += 1
		if r.run.front_m > 21.0 and not r.has_meta("mid"):
			r.set_meta("mid", true)
			_draw_race(r, name + "_bump")
	_draw_race(r, name + "_slip")
	if not grudge and not ev.is_done():  # the second round: what the first one taught
		ev.lanes.last[0].et = 1.0
		r.continue_event()
		for i in 4:
			await p.tree.process_frame
		_draw_race(r, name + "_card_2")
	r.queue_free()
	await p.tree.process_frame


func _draw_race(r: Node, name: String) -> void:
	var cv = p.Canvas.new()
	var cam: Vector2 = r.camera.position
	var bd: Object = p._on_canvas("res://src/race/backdrop_view.gd", cv)
	bd.venue_id = r.backdrop.venue_id
	bd.scroll_x = r.backdrop.scroll_x
	bd.ground_y = r.backdrop.ground_y
	bd._draw_backdrop()
	var tv: Object = p._on_canvas("res://src/race/track_view.gd", cv)
	tv.venue_id = r.track_view.venue_id
	for k in ["finish_m", "flag_start", "lane_count", "lane_spacing", "inks", "bumps", "stands"]:
		tv.set(k, r.track_view.get(k))
	cv.at = Vector2(240, 135) - cam
	tv._draw()
	var order := range(r.lane_views.size())
	order.sort_custom(func(a, b): return r.lane_views[a].z_index < r.lane_views[b].z_index)
	for i in order:
		var from: CarView = r.lane_views[i]
		var v: Object = p._on_canvas("res://src/race/car_view.gd", cv)
		for k in ["model_id", "livery", "label", "tyre_part"]:
			v.set(k, from.get(k))
		cv.at = Vector2(240, 135) - cam + from.position
		v._draw()
	cv.at = Vector2.ZERO
	var hud: Object = p._on_canvas("res://src/race/hud.gd", cv)
	for k in ["run", "lanes", "human_lane", "watch_text", "lane_text", "start_hint", "ahead", "slip_out", "revs", "display_speed_mps"]:
		hud.set(k, r.hud.get(k))
	hud._draw()
	if r.timeslip_panel.visible:
		var slip: Object = p._on_canvas("res://src/race/timeslip_panel.gd", cv)
		slip._lines = r.timeslip_panel.lines()
		slip._draw()
	p._controls(cv, r._ui)
	cv.save("%s/%s.png" % [dir, name])
