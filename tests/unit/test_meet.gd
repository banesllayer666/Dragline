extends GutTest
## Two-night meets: qualify on Friday, race the seeded bracket on the next dry night.

var c: Career
var g: Node


func before_each():
	Session.start_career("normal", 4)
	c = Session.career
	c.money = 20000
	c.day = 5
	_dry()
	g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	g.select_venue("harlan_dragway")


func after_each():
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _dry() -> void:
	c.conditions = Conditions.standard()


func _qualify(et: float) -> void:
	assert_eq(g.start_qualifying(), "")
	c.qualify_pass(et + 0.4)
	c.qualify_pass(et)
	c.qualify_pass(et + 0.2)
	Session.settle_career_night()


func test_only_on_fridays_and_dry():
	assert_eq(c.weekday(), "Fri")
	c.day = 4
	assert_string_contains(g.start_qualifying(), "Friday")
	c.day = 5
	c.conditions.wet = true
	assert_string_contains(g.start_qualifying(), "Rained out")
	assert_eq(c.money, 20000)


func test_not_on_the_street():
	g.select_venue("mill_road")
	assert_ne(g.start_qualifying(), "")


func test_best_pass_qualifies_and_seeds():
	_qualify(9.0)
	assert_eq(c.money, 20000 - 300)
	assert_eq(c.day, 6)
	assert_eq(c.meet.order[0], "player")
	assert_eq(c.meet.order.size(), 8)
	assert_almost_eq(float(c.meet.et), 9.0, 0.001)
	assert_string_contains(Session.last_night_message, "Qualified #1")


func test_too_slow_or_no_pass_stays_out():
	_qualify(19.0)
	assert_true(c.meet.is_empty())
	assert_string_contains(Session.last_night_message, "qualify")
	assert_ne(g.start_main_event(), "")
	c.day = 12
	_dry()
	assert_eq(g.start_qualifying(), "")
	Session.settle_career_night()
	assert_true(c.meet.is_empty())


func test_main_event_is_a_seeded_bracket_without_another_fee():
	_qualify(9.0)
	_dry()
	var order: Array = c.meet.order.duplicate()
	var money := c.money
	assert_eq(g.start_main_event(), "")
	assert_eq(c.money, money)
	var ev: RaceEvent = Session.event
	assert_eq(ev.format, "bracket")
	assert_eq(ev.entrants.size(), 8)
	for i in 8:
		assert_eq(ev.entrants[i].is_human, order[i] == "player", str(i))
	assert_eq(ev.first_round_pairs()[0], [0, 7], "best meets worst")
	assert_true(c.meet.is_empty(), "one go at it")


func test_main_event_prizes_and_ladder():
	assert_eq(Career.payout("main_event", 1, 8), 3500)
	assert_eq(Career.payout("main_event", 2, 8), 1600)
	assert_eq(Career.payout("main_event", 4, 8), 700)
	assert_eq(Career.payout("main_event", 5, 8), 0)
	_qualify(9.0)
	var rank := c.world.rank_of_player("harlan")
	c.start_night("main_event", "harlan_dragway")
	var money := c.money
	c.finish_night(1, 8, 3)
	assert_eq(c.money, money + 3500)
	assert_lt(c.world.rank_of_player("harlan"), rank)


func test_rain_postpones_and_the_place_expires_after_a_week():
	_qualify(9.0)
	c.conditions.wet = true
	assert_string_contains(g.start_main_event(), "Rained out")
	assert_false(c.meet.is_empty())
	for i in 6:
		c.end_day()
	assert_false(c.meet.is_empty())
	c.end_day()
	assert_true(c.meet.is_empty())


func test_meet_survives_a_save():
	_qualify(9.0)
	var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	var back := Career.from_dict(d)
	assert_eq(back.meet.order, c.meet.order)
	d.meet.order = ["player", "nobody", 4]
	assert_true(Career.from_dict(d).meet.is_empty())


func test_closing_the_game_keeps_the_best_pass():
	assert_eq(g.start_qualifying(), "")
	c.qualify_pass(9.0)
	Session.save_build()
	Session.event = null
	assert_true(Session.load_career())
	Session.settle_career_night()
	assert_eq(Session.career.meet.order[0], "player")


func test_the_race_scene_times_three_passes():
	assert_eq(g.start_qualifying(), "")
	Session.test_passes = 0
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.set_physics_process(false)
	scene.scene_changer = func(_p): pass
	var p := AiProfile.get_profile("veteran")
	for i in 3:
		var d := AiDriver.new(p, i)
		scene.human_input_override = func(r): return d.input_for(r)
		var guard := 0
		while scene.run.phase != DragRun.Phase.FINISHED and guard < 5000:
			scene._step_solo()
			guard += 1
		assert_true(scene.run.timeslip.is_complete())
		scene.restart()
	assert_null(scene.run, "the strip closes after three")
	assert_between(float(c.night.best_et), 11.0, 15.0)
