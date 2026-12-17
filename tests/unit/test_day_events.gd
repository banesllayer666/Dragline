extends GutTest
## Random mornings and race-night surprises.

var garage: Node


func before_each():
	DayEvents.enabled = true
	Session.start_career("normal", 3)
	Session.career.money = 20000


func after_each():
	DayEvents.enabled = false
	RaceSurprise.chance = 0.0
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
	garage = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	garage.scene_changer = func(_p): pass


func test_about_one_morning_in_three():
	var seen := {}
	var days := 0
	var n := 0
	for s in 12:
		var c := Career.create("normal", s + 1)
		assert_true(c.event.is_empty(), "the first morning is quiet")
		c.money = 20000
		c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new()))
		c.world.add_heat("mill_road", 100.0)
		var before := ""
		for d in 60:
			c.end_day()
			days += 1
			if not c.event.is_empty():
				n += 1
				seen[c.event.id] = true
				assert_ne(c.event.id, before, "never the same two mornings running")
			before = c.event.get("id", "")
	assert_between(float(n) / days, 0.25, 0.45)
	assert_gt(seen.size(), DayEvents.ALL.size() - DayEvents.STORY.size() - 2, "nearly every kind comes up: %s" % [seen.keys()])


func test_the_same_career_has_the_same_mornings():
	var runs := []
	for k in 2:
		var c := Career.create("normal", 42)
		var ids := []
		for d in 30:
			c.end_day()
			ids.append(c.event.get("id", ""))
		runs.append(ids)
	assert_eq(runs[0], runs[1])


func test_events_leave_the_careers_own_dice_alone():
	var with := Career.create("normal", 9)
	DayEvents.enabled = false
	var without := Career.create("normal", 9)
	for d in 20:
		DayEvents.enabled = true
		with.end_day()
		DayEvents.enabled = false
		without.end_day()
	assert_eq(with.rng.state, without.rng.state)
	assert_eq(with.used_offers, without.used_offers)


## Every answer of every event: it says something, the career stays sane and can be saved.
func test_every_answer_of_every_event():
	for id in DayEvents.ALL:
		for choice in DayEvents.ALL[id].choices.size():
			for seed in 6:
				Session.start_career("hardcore" if seed % 2 else "normal", seed + 1)
				var c := Session.career
				c.money = 20000 if seed < 4 else 60
				c.day = 5 + seed
				c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new()))
				c.event = DayEvents.make(id, c)
				var text := DayEvents.text(c.event)
				assert_false(text.contains("{"), text)
				var no := DayEvents.refusal(c, c.event, choice)
				var said := DayEvents.answer(c, choice, Session.build)
				assert_ne(said, "", id)
				if no != "":
					assert_false(c.event.is_empty(), "a refused answer leaves the question open")
					continue
				assert_true(c.event.is_empty())
				assert_gt(c.money, -1, "%s/%d" % [id, choice])
				assert_gt(c.hours_left, -0.001)
				var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
				assert_not_null(Career.from_dict(d))


func test_one_answer_is_always_possible():
	for id in DayEvents.ALL:
		var c := Session.career
		c.money = 0
		c.hours_left = 0.0
		c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new()))
		var e := DayEvents.make(id, c)
		var last: int = DayEvents.ALL[id].choices.size() - 1
		assert_true(DayEvents.refusal(c, e, last) == "" or DayEvents.refusal(c, e, 0) == "", id)


func test_saved_until_answered_and_nonsense_dropped():
	var c := Session.career
	for id in DayEvents.ALL:
		c.cars = [CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new())] as Array[Dictionary]
		c.event = DayEvents.make(id, c)
		var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
		assert_eq(back.event, c.event, id)
	for bad in [null, 5, {"id": "nope", "n": 1, "name": ""}, {"id": "crate", "n": 1, "name": "", "part": "nope"}, {"id": "collector", "n": 1, "name": ""}]:
		assert_eq(DayEvents.clean(bad), {})


func test_sale_and_purse_last_one_day():
	_open()
	var c := Session.career
	var full: int = garage._shop_price(PartCatalog.get_part("drag_radial"), "standard")
	c.event = DayEvents.make("supplier_sale", c)
	garage.answer_event(0)
	assert_eq(garage._shop_price(PartCatalog.get_part("drag_radial"), "standard"), roundi(full * 0.75))
	var money := c.money
	garage.buy_new("drag_radial")
	assert_eq(c.money, money - roundi(full * 0.75))
	c.purse_mult = 1.5
	assert_eq(c.start_night("heads_up", "harlan_dragway"), "")
	assert_almost_eq(float(c.night.mult), 1.5, 0.001)
	c.night = {}
	c.end_day()
	assert_false(c.sale)
	assert_eq(c.purse_mult, 1.0)


func test_the_friend_pays_back():
	DayEvents.enabled = false
	var paid := 0
	for s in 30:
		var c := Career.create("normal", s + 1)
		c.money = 3000
		c.event = DayEvents.make("friend_loan", c)
		DayEvents.answer(c, 0, Session.build)
		assert_eq(c.money, 2700)
		assert_eq(c.owed.day, 6)
		for d in 5:
			c.end_day()
		assert_true(c.owed.is_empty())
		paid += int(c.ledger.any(func(e): return e.text == "Your friend paid you back" and e.amount == 450))
	assert_between(paid, 17, 29, "most friends do")


func test_the_card():
	_open()
	var c := Session.career
	c.money = 50
	c.event = DayEvents.make("bad_fuel", c)
	garage._refresh()
	var card: EventCard = garage.event_card
	assert_not_null(card)
	assert_true(card.buttons[0].disabled, "can't pay $120")
	assert_false(card.buttons[1].disabled)
	card.buttons[1].pressed.emit()
	assert_true(c.event.is_empty())
	assert_eq(card.buttons.size(), 1)
	card.buttons[0].pressed.emit()
	assert_null(garage.event_card)
	garage._refresh()
	assert_null(garage.event_card)


func test_every_card_fits_the_screen():
	_open()
	var c := Session.career
	c.money = 999999
	c.cars = [CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt")), Livery.new())] as Array[Dictionary]
	for id in DayEvents.ALL:
		c.event = DayEvents.make(id, c)
		c.hours_left = 10.0
		garage._refresh()
		await wait_process_frames(2)
		var card: EventCard = garage.event_card
		for b in card.buttons + [card._text]:
			var r: Rect2 = b.get_global_rect()
			assert_true(Rect2(80, 20, 320, 240).encloses(r), "%s: %s" % [id, r])
		garage.answer_event(DayEvents.ALL[id].choices.size() - 1)
		await wait_process_frames(2)
		assert_true(Rect2(80, 20, 320, 240).encloses(card._text.get_global_rect()), id + " result")
		card.buttons[0].pressed.emit()


# --- race nights ------------------------------------------------------------------

func _event() -> RaceEvent:
	var ev := RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 1)
	ev.conditions = Conditions.standard()
	return ev


func test_surprises_change_the_night_for_everyone():
	var grip := Conditions.standard().grip_factor()
	var ev := _event()
	RaceSurprise.apply("oil", ev, null)
	assert_lt(ev.conditions.grip_factor(), grip)
	assert_ne(ev.surprise, "")
	assert_lt(ev.race_spec(1).tyre_grip, ev.entrants[1].build.to_spec().tyre_grip, "the rival too")
	RaceSurprise.apply("prep", ev, null)
	assert_gt(ev.conditions.grip_factor(), grip)
	RaceSurprise.apply("cold_air", ev, null)
	assert_gt(ev.conditions.power_factor(0.0), 1.0)
	RaceSurprise.apply("heat", ev, null)
	assert_gt(ev.conditions.grip_factor(), 0.9)
	assert_eq(Session.career.conditions.grip_mult, 1.0, "the forecast itself isn't touched")


func test_how_often_and_never_in_the_suite():
	RaceSurprise.chance = 0.2
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var n := 0
	for i in 500:
		var ev := _event()
		RaceSurprise.roll(ev, null, dice)
		n += int(ev.surprise != "")
		assert_false(ev.surprise.contains("purse"), "no purse in the sandbox")
	assert_between(n, 70, 130)


func test_the_race_screen_tells():
	RaceSurprise.chance = 1.0
	_open()
	Session.career.conditions = Conditions.standard()
	garage.select_venue("mill_road")
	garage.start_wide()
	assert_ne(Session.event.surprise, "")
	assert_false(Session.event.conditions.prepped)
	var race: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	race.scene_changer = func(_p): pass
	assert_eq(race.overlay.banner(), Session.event.surprise)


func test_a_dial_in_night_keeps_its_air():
	RaceSurprise.chance = 1.0
	_open()
	Session.career.conditions = Conditions.standard()
	garage.select_venue("harlan_dragway")
	garage.start_dial_in(13.0)
	assert_eq(Session.event.conditions.to_dict(), Conditions.standard().to_dict())
