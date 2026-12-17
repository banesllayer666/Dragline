extends GutTest
## 0.14: first cars, trips that take time, people who talk, work with and without the tool, ways out of a race, the lesson,
## hints, glossary and Portuguese.

var g: Node


func before_each():
	Session.start_career("normal", 5)


func after_each():
	Career.free_trips = true
	Settings.hints = false
	Settings.hints_seen.clear()
	Settings.language = ""
	TranslationServer.set_locale("en")
	Session.lesson = false
	Session.career = null
	Session.event = null
	Session.reset_to_stock()
	for f in [Settings.PATH]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _open() -> Node:
	g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	return g


func test_four_first_cars_as_good_as_each_other():
	assert_eq(Starters.ALL.size(), 4)
	var ets := []
	var engines := {}
	for s in Starters.ALL:
		var b := Starters.build(s.id)
		ets.append(Tuner.pass_of(b.to_spec()).et)
		engines[EngineVoice.layout(s.id)] = true
		assert_between(b.model.price, 4500, 7500, s.id)
		gut.p("%s %.2f s, %d hp" % [s.id, ets[-1], CarBuild.peak_hp(b.to_spec())])
	assert_lt(ets.max() - ets.min(), 1.0, "none is hopeless or far ahead: %s" % [ets])
	assert_gte(engines.size(), 3, "they don't sound alike")


func test_a_career_starts_with_the_one_you_chose():
	for s in Starters.ALL:
		Session.start_career("normal", 3, s.id)
		assert_eq(Session.build.model.id, s.id)
		assert_eq(Session.career.money, Career.START_MONEY + int(s.cash))
		assert_true(Session.load_career())
		assert_eq(Session.build.model.id, s.id, "and it is kept")
		assert_eq(Session.build.km, s.km)


func test_every_trip_takes_half_an_hour_or_more():
	for a in ["garage", "diner", "speed_shop", "junkyard", "car_lot", "dealership", "meet", "under"]:
		for b in ["garage", "diner", "speed_shop", "junkyard", "car_lot", "dealership", "meet", "under"]:
			assert_true(Places.minutes(a, b) >= 30 if a != b else Places.minutes(a, b) == 0, "%s to %s" % [a, b])
	assert_eq(Places.minutes("garage", "office"), 0, "the office is upstairs")
	assert_eq(Places.minutes("garage", "town"), 0, "the map is where you choose")


func test_the_clock_moves_on_the_road():
	Career.free_trips = false
	_open()
	var c := Session.career
	assert_eq(c.clock_text(), "08:00")
	g.go_to("town")
	assert_eq(c.clock_text(), "08:00")
	g.go_to("diner")
	assert_eq(c.clock_text(), "08:30")
	g.go_to("town")
	g.go_to("junkyard")
	assert_eq(c.clock_text(), "09:15")
	g.go_to("town")
	g.go_to("garage")
	assert_eq(c.clock_text(), "10:00")
	assert_lt(c.hours_left, c.day_hours())
	c.wait_until("night")
	g.go_to("town")
	g.go_to("meet")
	assert_eq(c.clock_text(), "00:30")
	assert_true(c.can_race_now())
	var same := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(same.clock_text(), "00:30")


func test_parts_say_both_times():
	_open()
	var p := PartCatalog.get_part("short_throw_5")
	assert_ne(p.required_tool, "")
	var lines: Array = g.fit_lines(p).map(func(l): return l[0])
	assert_true(lines[0].begins_with("With "), lines[0])
	assert_true(lines[1].begins_with("By hand: ") and lines[1].ends_with("(that's you)"), lines[1])
	Session.career.tools.append(p.required_tool)
	lines = g.fit_lines(p).map(func(l): return l[0])
	assert_true(lines[0].ends_with("(you have one)"), lines[0])
	assert_true(lines[2].begins_with("Ready: "), lines[2])


func test_people_are_as_big_as_people_and_talk():
	_open()
	for id in ["garage", "diner", "speed_shop", "junkyard", "car_lot", "dealership"]:
		g.go_to(id)
		var who: Array = g.place_view.things.filter(func(t): return t.has("talk"))
		assert_gt(who.size(), 0, id + " has somebody")
		assert_gt(who.map(func(t): return t.at.size.y).max(), 88.0, id + ": a person near you is tall")
		var said := {}
		for k in 3:
			g._use_thing(who[-1])
			assert_true(g.place_view.speech.visible)
			said[g.place_view.speech.words] = true
			g.place_view.speech._t = 999.0
			g.place_view.speech._process(0.0)
			g.place_view.speech.visible = false
		assert_gt(said.size(), 1, id + ": not always the same")


func test_something_moves_everywhere():
	for id in PlaceLife.ALL:
		var l := PlaceLife.new()
		add_child_autofree(l)
		l.show_place(id, "day")
		var most := 0
		for i in 900:
			l._process(0.05)
			most = maxi(most, l.bit_count())
		assert_gt(most, 0, id)


func test_the_way_out_of_a_race():
	Session.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 1)
	var r: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	var went := []
	r.scene_changer = func(p): went.append(p)
	r.start_new_run(5)
	assert_true(r.is_racing())
	assert_true(r.buttons.has("menu") and r.buttons.has("garage"))
	r.open_menu()
	assert_false(r.is_physics_processing(), "it waits")
	assert_true(r.menu.buttons.has("settings") and r.menu.buttons.has("leave") and r.menu.buttons.has("forfeit"))
	r.menu.close()
	await wait_process_frames(2)
	assert_true(r.is_physics_processing())
	r.open_menu()
	r.menu.buttons.leave.pressed.emit()
	assert_eq(went.size(), 1)


func test_the_lesson_can_be_driven():
	Session.begin_lesson(true)
	var r: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	var went := []
	r.scene_changer = func(p): went.append(p)
	r.set_physics_process(false)
	r.start_new_run(5)
	var l: Lesson = r.lesson
	assert_true(l.is_reading())
	l.next()
	var burnt := false
	for i in 120 * 60:
		var run: DragRun = r.run
		var gas := 1.0
		var brake := false
		match l.waits_for():
			"warm":
				brake = true
			"tree":
				gas = 0.0
				brake = true
			"running":
				brake = not (run.tree != null and run.time_s >= run.tree.green_time_s())
		var shift: bool = run.phase == DragRun.Phase.RUNNING and run.car.engine_rpm >= run.car.spec.shift_light_rpm and not run.car.is_shifting
		r.human_input_override = func(_x): return RunInput.make(gas, brake, shift)
		l.advance(run)
		r._step_solo()
		burnt = burnt or run.car.tyre_state() >= 0
		if l.step >= 7:
			break
	assert_true(burnt)
	assert_eq(l.step, 7, "to the timeslip")
	l.next()
	l.next()
	assert_eq(went, ["res://src/garage/garage.tscn"], "and on with the career")
	assert_not_null(Session.career)


func test_hints_come_once():
	Settings.hints = true
	Settings.hints_seen.clear()
	_open()
	await wait_process_frames(2)
	var h: Node = g.get_node_or_null("Hint")
	assert_not_null(h)
	assert_eq(h.get_meta("id"), "garage")
	h.got_it()
	await wait_process_frames(2)
	g.go_to("office")
	g.go_to("garage")
	await wait_process_frames(2)
	assert_true(g.get_node_or_null("Hint") == null or g.get_node("Hint").get_meta("id") != "garage")
	for id in Hints.ALL:
		assert_true(Places.ALL.has(id) or g.TABS.has(id) or id == "twist", id)


func test_the_glossary_has_a_page_for_everything():
	var s := Glossary.new()
	add_child_autofree(s)
	for i in Glossary.PAGES.size():
		s.show_page(i)
		assert_gt(s._page.get_child_count(), 2, Glossary.PAGES[i][0])


func test_portuguese_fills_the_gaps():
	var l := Lang.Lines.new()
	l.take({"Day %d": "Dia %d", "%s wants the car back today.": "%s quer o carro hoje.", "red": "vermelho", "The %s is %s": "%2 é o %1", "car": "carro", "Back": "Voltar", "100%% grip, %d kg": "100%% de aderência, %d kg", "Bought ": "Compraste ", " restart": " recomeçar", " and ": " e "})
	assert_eq(l.line("Bought car"), "Compraste carro")
	assert_eq(l.line("R restart"), "R recomeçar")
	assert_eq(l.line("red and car"), "vermelho e carro")
	assert_eq(l.line("Day 12"), "Dia 12")
	assert_eq(l.line("Coach Briggs wants the car back today."), "Coach Briggs quer o carro hoje.")
	assert_eq(l.line("The car is red"), "vermelho é o carro")
	assert_eq(l.line("100% grip, 12 kg"), "100% de aderência, 12 kg")
	assert_eq(l.line("Back\nDay 3"), "Voltar\nDia 3")
	assert_eq(l.line("Nothing known"), "Nothing known")
