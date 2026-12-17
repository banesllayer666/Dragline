extends GutTest
## What the EGM review of the world found (2026-12-16), so it stays fixed.

var g: Node
var c: Career


func before_each():
	Session.start_career("normal", 5)
	c = Session.career
	c.money = 50000
	c.conditions = Conditions.standard()


func after_each():
	Net.disconnect_from_server()
	Net.transport = Callable()
	Challenges.enabled = false
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.place = "garage"
	Session.challenge_news.clear()
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	KeyBinds.reset()
	for f in [Session.CAREER_SAVE, Session.CAREER_SAVE + ".bad"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _open() -> void:
	g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


# B1
func test_the_network_leaves_a_closed_friends_window_alone():
	_open()
	g.open_window("friends")
	g.close_window()
	await wait_process_frames(2)
	var first: Button = g.place_view.buttons[0]
	Net.last_error = "something new"
	await wait_process_frames(5)
	assert_true(is_instance_valid(first) and not first.is_queued_for_deletion(), "the place isn't rebuilt every frame")
	Net.last_error = ""


# B2, M1, M2
func test_nothing_behind_a_card_or_window_can_be_reached():
	_open()
	assert_eq(g.place_view._frame.z_index, 0, "the names stay behind windows")
	c.event = DayEvents.make("tip", c)
	g._refresh()
	await wait_process_frames(2)
	for b in g.place_view.buttons:
		assert_eq(b.get_focus_mode_with_override(), Control.FOCUS_NONE)
	var day := c.day
	g.rest()
	assert_eq(c.day, day, "the card comes first")
	g.event_card.buttons[0].pressed.emit()
	g.event_card.buttons[0].pressed.emit()
	await wait_process_frames(2)
	assert_null(g.event_card)
	assert_ne(g.place_view.buttons[0].get_focus_mode_with_override(), Control.FOCUS_NONE)
	g.open_window("shop", "storage")
	assert_eq(g.place_view.buttons[0].get_focus_mode_with_override(), Control.FOCUS_NONE)


# M3
func test_the_focus_survives_an_action():
	_open()
	for i in 4:
		c.inventory.append(Career.make_item("drag_radial", 10.0, ""))
	g.open_window("shop", "storage")
	await wait_process_frames(3)
	assert_not_null(_focus())
	assert_true(g._panels.shop.is_ancestor_of(_focus()), "the window has the keyboard: %s" % _focus())
	g.sell(1)
	await wait_process_frames(3)
	assert_not_null(_focus(), "the list was rebuilt, the keyboard still stands in it")
	assert_true(g._panels.shop.is_ancestor_of(_focus()))


# M4, M17
func test_news_is_told_once_and_never_in_the_way():
	_open()
	c.orders.append({"part": "drag_radial", "line": "standard", "day": c.day + 1})
	g.rest()
	await wait_process_frames(2)
	assert_true(g.news.any(func(n): return n.text.begins_with("Delivered")), "the delivery is told")
	assert_eq(g._notices.mouse_behavior_recursive, Control.MOUSE_BEHAVIOR_DISABLED)
	g.go_to("town")
	assert_eq(g.news.size(), 0)
	Session.challenge_news.append("x")
	Session.start_career("normal", 6)
	assert_eq(Session.challenge_news.size(), 0, "not carried into another career")


# M5, N1
func test_cards_and_bills_agree_everywhere():
	_open()
	for r in WorldData.regions():
		c.world.region = r.id
		if not c.world.unlocked.has(r.id):
			c.world.unlocked.append(r.id)
		for v in WorldData.venues_in(r.id):
			for bonus in [1.0, 1.5]:
				Session.venue_id = v.id
				c.purse_mult = bonus
				var rival: String = g.meet_ids()[0]
				var kind := RaceTerms.kind_against(c, v, rival)
				var said := RaceTerms.entry(kind, v)
				var win := RaceTerms.prize(c, kind, v, 1, rival)
				c.money = 50000
				c.night = {}
				c.pending_raid = {}
				assert_eq(g.challenge(rival), "", v.id)
				assert_eq(50000 - c.money, said, "%s: what the card said is what it costs" % v.id)
				assert_eq(roundi(Career.payout(c.night.kind, 1, 2, c.pays_well(v.id, rival, c.night.kind)) * float(c.night.mult)), win, "%s: and what it pays" % v.id)


# M6
func test_the_police_can_be_answered():
	_open()
	c.world.add_heat("mill_road", 100.0)
	g.go_to("meet")
	g.select_venue("mill_road")
	for i in 60:
		c.night = {}
		g.rival_id = "rookie"
		g.open_window("rival")
		g.challenge("rookie")
		if not c.pending_raid.is_empty():
			break
	assert_false(c.pending_raid.is_empty())
	assert_eq(g.tab, "race", "the window with Pay and Run")
	assert_true(g._raid_row.is_visible_in_tree())
	g.close_window()
	var day := c.day
	g.rest()
	assert_eq([c.day, g.tab, g.window_open], [day, "race", true], "resting leads back to it")


# M7
func test_leaving_early_is_a_loss_and_keeps_the_last_prize():
	c.records.add_race({"day": 1, "venue": "mill_road", "kind": "heads_up", "rival": "rookie", "won": true, "place": 1, "of": 2, "et": 9.0, "rt": 0.5, "mph": 80.0,
		"finish": Timeslip.EIGHTH_M, "car": "vortek_stinger_gt", "pay": 250})
	_open()
	g.select_venue("mill_road")
	g.challenge("sharp")
	Session.settle_career_night()
	assert_eq(c.records.races.size(), 2)
	assert_eq(c.records.races[0].pay, 250)
	assert_eq([c.records.races[1].won, c.records.races[1].rival, c.records.races[1].pay], [false, "sharp", 0])
	assert_eq(Session.place, "garage", "you wake up at home")


# M9
func test_an_unreadable_career_is_kept_aside():
	var f := FileAccess.open(Session.CAREER_SAVE, FileAccess.WRITE)
	f.store_string("{ broken")
	f.close()
	Session.start_career("normal", 2)
	assert_eq(FileAccess.get_file_as_string(Session.CAREER_SAVE + ".bad"), "{ broken")


# M11
func test_bets_are_not_free_money():
	var rookie := AiProfile.get_profile("rookie")
	_open()
	g.select_venue("mill_road")
	assert_string_contains(c.stake_refusal({"type": "bet", "amount": 2000, "odds": 1.0}, "mill_road", rookie, Session.build), "doesn't bet more")
	assert_eq(c.stake_refusal({"type": "bet", "amount": 250, "odds": 1.0}, "mill_road", rookie, Session.build), "")
	assert_lt(g.odds_against(rookie), 1.0, "they are slow at the lights, and everyone knows")
	c.start_night("heads_up", "mill_road", "rookie", {"type": "bet", "amount": 250, "odds": 0.8})
	c.finish_night(1, 2, 1)
	assert_string_contains(c.stake_refusal({"type": "bet", "amount": 100, "odds": 1.0}, "mill_road", rookie, Session.build), "No bets before")
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.bet_wait, c.bet_wait)


# M12
func test_challenges_want_real_races():
	var ace := {"won": true, "event_won": true, "finished": true, "red_light": false, "reaction": 0.41, "perfect": true, "shifts": 3, "used_nos": false}
	for id in ["clean_win", "quick_hands", "smooth", "three_nights"]:
		assert_true(Challenges._fits(id, ace.merged({"kind": "heads_up"})), id)
		for kind in ["friendly", "test"]:
			assert_false(Challenges._fits(id, ace.merged({"kind": kind})), "%s in a %s" % [id, kind])
		assert_false(Challenges._fits(id, ace.merged({"kind": "heads_up", "hired": true})), id + ": your own driving")
	assert_false(Challenges._fits("three_nights", ace.merged({"kind": "heads_up", "event_won": false}, true)), "one run of a best-of-three isn't a night")


# M13
func test_a_car_in_pieces_does_not_race():
	c.carry_hours = 5.0
	Session.build.apart = true
	assert_string_contains(c.start_night("heads_up", "mill_road", "rookie"), "in pieces")
	c.end_day()
	assert_eq(c.start_night("heads_up", "mill_road", "rookie"), "", "the next morning finished it")


# M16
func test_customers_cars_are_in_your_garage():
	_open()
	assert_false(g.place_view._signs.get_children().any(func(b): return b.text == "Customers' cars" and not b.is_queued_for_deletion()))
	g.accept_job(c.jobs[0].id)
	g.close_window()
	assert_true(g.place_view._signs.get_children().any(func(b): return b.text == "Customers' cars" and not b.is_queued_for_deletion()))
	g.open_window("jobs", "board")
	var works := func() -> bool: return g._jobs_box.find_children("*", "Button", true, false).any(func(b): return b.text.begins_with("Fit a new one") and not b.is_queued_for_deletion())
	assert_false(works.call(), "the diner has no lift")
	g.open_window("jobs", "bay")
	assert_true(works.call())


# M18
func test_refusals_are_said():
	_open()
	g.open_window("service")
	c.hours_left = 0.0
	g.run_test("inspect")
	assert_string_contains(g._service_result.text, "hours")
	g._say_service(g.replace_part("tyres"))
	assert_string_contains(g._service_result.text, "hours")


# M21
func test_a_stake_is_for_one_rival():
	_open()
	g.go_to("meet")
	g.select_venue("mill_road")
	g.place_view.press("rival_rookie")
	g.set_stake("pink")
	g.close_window()
	g.place_view.press("rival_sharp")
	assert_eq(g.stake_pick, "")


# M22
func test_a_friends_room_waits_for_your_night():
	_open()
	g.select_venue("mill_road")
	g.challenge("rookie")
	var r: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	var went: Array = []
	r.scene_changer = func(p): went.append(p)
	Net.pending_race = {"t": "race", "race_id": 1}
	r._physics_process(1.0 / 120.0)
	assert_eq(went.size(), 0)
	assert_not_null(Session.event)
	Net.pending_race = {}


# M19
func test_no_message_speaks_of_tabs():
	for path in ["res://src/garage/garage.gd", "res://src/career/career.gd", "res://src/career/day_events.gd", "res://src/core/session.gd"]:
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			for word in ["the SHOP", "CAR tab", "RACE tab", "Service screen", "Team screen", "the Shop "]:
				assert_false(line.contains(word), "%s: %s" % [path.get_file(), line.strip_edges()])


# N16
func test_the_collector_takes_the_car_they_saw():
	var other := CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new())
	var worn := CarBuild.stock(CarCatalog.get_model("kanzai_shiro"))
	worn.wear["tyres"] = 80.0
	worn.km = 90000
	c.cars.append(other)
	c.cars.append(CarSave.to_dict(worn, Livery.new()))
	c.event = {"id": "collector", "name": worn.model.display_name, "n": roundi(Career.car_value(worn) * 1.1), "car": 1}
	c.cars.pop_front()  # lost on a pink slip
	c.cars.append(other)
	assert_eq(DayEvents._collector_car(c, c.event), 0)
	c.cars.pop_front()
	assert_eq(DayEvents._collector_car(c, c.event), -1, "never another one of the same model")


# N17
func test_a_part_keeps_all_its_faults_in_storage():
	_open()
	var two := []
	for f in FaultCatalog.all():
		if f.slot == "tyres":
			two.append(f.id)
	if two.size() < 2:
		two = []
		for slot in Part.SLOTS:
			var here := FaultCatalog.all().filter(func(f): return f.slot == slot)
			if here.size() >= 2 and Session.build.parts.has(slot):
				two = [here[0].id, here[1].id]
				break
	var slot: String = FaultCatalog.get_fault(two[0]).slot
	var part: Part = Session.build.parts[slot]
	for id in two.slice(0, 2):
		Session.build.add_fault(id, 100.0)
	g._take_off(slot)
	var item: Dictionary = Career.clean_item(JSON.parse_string(JSON.stringify(c.inventory[-1])))
	assert_eq([item.fault] + item.also, two.slice(0, 2), "and a save keeps them")
	c.inventory[-1] = item
	Session.build.replace_part(slot)
	for id in two.slice(0, 2):
		assert_false(Session.build.has_fault(id))
	c.hours_left = 24.0
	assert_eq(g._fit_stored(c.inventory.size() - 1), "", part.id)
	for id in two.slice(0, 2):
		assert_true(Session.build.has_fault(id), "%s came back with it" % id)


# N8
func test_giving_up_a_staked_race_takes_two_presses():
	c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new()))
	_open()
	g.select_venue("mill_road")
	g.set_stake("bet:100")
	assert_eq(g.start_heads_up("rookie"), "")
	var r: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	var went: Array = []
	r.scene_changer = func(p): went.append(p)
	r.set_physics_process(false)
	r.go_to_garage()
	assert_eq(went.size(), 0)
	assert_string_contains(r.overlay.banner(), "Press again")
	r.go_to_garage()
	assert_eq(went.size(), 1)


# N18
func test_a_new_control_gives_way_to_yours():
	var mine := KeyBinds.to_dict()
	mine.erase("view")
	mine.shift_up["key1"] = KEY_V
	KeyBinds.from_dict(JSON.parse_string(JSON.stringify(mine)))
	assert_eq(int(KeyBinds.code("shift_up", "key1")), KEY_V)
	assert_null(KeyBinds.code("view", "key1"))
	assert_not_null(KeyBinds.code("view", "pad"))


# N23
func test_bests_outlive_the_list():
	var rec := Records.new()
	for i in Records.RACES_KEEP + 50:
		rec.add_race({"day": i, "venue": "mill_road", "kind": "heads_up", "rival": "rookie", "won": i < 20, "place": 1, "of": 2, "et": 8.0 + i * 0.001, "rt": 0.5, "mph": 80.0,
			"finish": Timeslip.EIGHTH_M, "car": "kanzai_shiro", "pay": 10})
	assert_eq(rec.races.size(), Records.RACES_KEEP)
	assert_almost_eq(float(rec.best(Timeslip.EIGHTH_M).et), 8.0, 0.0001)
	assert_eq([rec.sums.races, rec.wins(), rec.streaks()[1]], [Records.RACES_KEEP + 50, 20, 20])
	var back := Records.from_dict(JSON.parse_string(JSON.stringify(rec.to_dict())))
	assert_eq([int(back.sums.races), int(back.sums.wins), back.streaks()[1]], [Records.RACES_KEEP + 50, 20, 20])
	assert_almost_eq(float(back.best(Timeslip.EIGHTH_M).et), 8.0, 0.0001)
