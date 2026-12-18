extends GutTest
## The world: going from place to place, what stands there, and that everything that was a tab can be reached.

var g: Node


func before_each():
	Session.start_career("normal", 5)
	Session.career.money = 50000
	Session.career.conditions = Conditions.standard()
	Session.place = "garage"


func after_each():
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.place = "garage"
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	Challenges.enabled = false
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _open() -> void:
	g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass


func test_every_place_has_its_picture_and_a_way_out():
	for id in Places.ALL:
		if id != "meet":
			var tex := Places.art(id)
			assert_not_null(tex, id)
			assert_eq(tex.get_size(), Vector2(480, 270), id)
		var ways: Array = Places.ALL[id].things + Places.ALL[id].exits
		assert_true(ways.any(func(t): return t.has("go")), id)
		for t in ways:
			assert_true(t.has("go") or t.has("open") or t.has("do"), "%s: %s does something" % [id, t.name])
			if t.has("go"):
				assert_true(Places.ALL.has(t.go))


func test_you_can_walk_everywhere_and_reach_every_window():
	_open()
	var seen := {"garage": true}
	var windows := {}
	var todo := ["garage"]
	while not todo.is_empty():
		var at: String = todo.pop_back()
		for t in Places.ALL[at].things + Places.ALL[at].exits:
			if t.has("open"):
				windows[t.open] = true
			if t.has("go") and not seen.has(t.go):
				seen[t.go] = true
				todo.append(t.go)
	assert_eq(seen.size(), Places.ALL.size(), "every place can be walked to")
	for t in g.TABS:
		assert_true(windows.has(t) or t in ["stats", "log", "rival", "offer", "today"], "%s has a thing that opens it" % t)


func test_going_and_opening_by_click():
	_open()
	assert_eq(g.place, "garage")
	assert_false(g.window_open)
	assert_true(g.place_view.press("parts"))
	assert_true(g.window_open)
	assert_eq(g.tab, "parts")
	g.go_back()
	assert_false(g.window_open)
	g.go_to("town")
	g.place_view.press("junkyard")
	assert_eq(g.place, "junkyard")
	g.place_view.press("piles")
	assert_eq([g.tab, g._pages.shop.now, g._pages.shop.bar.visible], ["shop", "junk", false], "only the piles, not the whole shop")
	g.go_back()
	g.go_back()
	assert_eq(g.place, "town")
	g.go_back()
	assert_eq(g.place, "garage")


func test_the_computer_leads_back_to_itself():
	_open()
	g.go_to("office")
	g.place_view.press("computer")
	g.open_window("stats")
	g.go_back()
	assert_eq(g.tab, "computer")
	assert_true(g.window_open)
	g.go_back()
	assert_false(g.window_open)


func test_cars_for_sale_stand_where_they_are_sold():
	_open()
	var c := Session.career
	for p in [["junkyard", "junkyard"], ["car_lot", "classified"]]:
		g.go_to(p[0])
		var cars: Array = g.place_view.things.filter(func(t): return t.has("offer"))
		assert_eq(cars.size(), c.car_offers.filter(func(o): return o.kind == p[1]).size())
		for t in cars:
			assert_eq(c.car_offers[t.offer].kind, p[1])
	var n := c.cars.size()
	g.place_view.picked.emit(g.place_view.things.filter(func(t): return t.has("offer"))[0])
	assert_eq(g.tab, "offer")
	g._buy_offered()
	assert_eq(c.cars.size(), n + 1)
	assert_false(g.window_open)


func test_the_turntable_turns():
	_open()
	g.go_to("dealership")
	var first: String = g._dealer_model
	g._turn(1)
	assert_ne(g._dealer_model, first)
	g._turn(-1)
	assert_eq(g._dealer_model, first)
	g.place_view.press("turntable")
	assert_eq([g.tab, g._pages.car.now], ["car", "new"])


func test_everyone_stands_at_the_meet_and_can_be_challenged():
	_open()
	for venue in ["harlan_dragway", "mill_road"]:
		g.go_to("meet")
		g.select_venue(venue)
		var rivals: Array = g.place_view.things.filter(func(t): return t.has("rival"))
		assert_gte(rivals.size(), 7)
		for t in rivals:
			assert_true(t.hint.contains("hp"), "says about how strong the car is")
			Session.career.night = {}
			Session.event = null
			g._use_thing(t)
			assert_eq(g.tab, "rival")
			assert_eq(g.challenge(t.rival), "", "%s at %s" % [t.rival, venue])
			assert_not_null(Session.event)
			assert_eq(Session.event.entrants[1].profile.id, t.rival)
			g.close_window()


func test_friendly_runs_pay_the_first_win_and_move_nobody():
	_open()
	g.select_venue("harlan_dragway")
	var c := Session.career
	var far: Array = g.meet_ids().filter(func(id): return not c.world.callout_targets("harlan", []).has(id))
	var money := c.money
	var rank := c.world.rank_of_player("harlan")
	var rep := c.reputation
	assert_eq(g.challenge(far[-1]), "")
	assert_eq(c.night.kind, "friendly")
	var pot := int(c.night.pot)
	assert_eq(c.money, money, "no entry")
	c.finish_night(1, 2, 1)
	assert_eq(c.money, money + Career.CALLOUT_PRIZE + pot, "the first win over somebody pays best, even as a friendly")
	c.night = {}
	assert_eq(g.challenge(far[-1]), "")
	pot = int(c.night.pot)
	money = c.money
	c.finish_night(1, 2, 1)
	assert_eq(c.money, money + Career.FRIENDLY_PRIZE + pot, "after that it pays little")
	rep += 1
	assert_eq(c.world.rank_of_player("harlan"), rank)
	assert_eq(c.reputation, rep + 1)


func test_the_sandbox_has_its_own_smaller_world():
	Session.enter_sandbox()
	_open()
	g.go_to("town")
	var ids: Array = g.place_view.things.map(func(t): return t.id)
	assert_eq(ids, ["garage", "meet"])
	g.go_to("meet")
	assert_eq(g.challenge("rookie"), "")


func test_tags_do_not_cover_each_other():
	_open()
	for id in Places.ALL:
		g.go_to(id)
		await wait_process_frames(2)
		var tags: Array = g.place_view._frame.layout()
		for i in tags.size():
			if g.place_view.things[i].get("quiet", false):
				continue  # people say who they are when you point at them
			assert_true(Rect2(0, 20, 480, 250).encloses(tags[i]), "%s: %s" % [id, g.place_view.things[i].name])
			for k in i:
				if g.place_view.things[k].get("quiet", false):
					continue
				assert_false(tags[i].grow(-0.5).intersects(tags[k].grow(-0.5)), "%s: %s over %s" % [id, g.place_view.things[i].name, g.place_view.things[k].name])


func test_keyboard_reaches_the_things():
	_open()
	g.go_to("town")
	await wait_process_frames(3)
	assert_gte(g.place_view.chosen(), 0)
