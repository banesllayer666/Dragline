extends GutTest
## What the second review (EGM on logic and gameplay, ECC on the screens, 2026-12-16) found, so it stays fixed.

var g: Node
var c: Career


func before_each():
	Session.start_career("normal", 5)
	c = Session.career
	c.money = 50000
	c.conditions = Conditions.standard()


func after_each():
	Net.disconnect_from_server()
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.driver_id = ""
	Session.place = "garage"
	Session.last_night_message = ""
	Session.challenge_news.clear()
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.livery = Livery.new()
	Session.reset_to_stock()
	Settings.calm = false
	KeyBinds.on_pad = false
	for f in [Session.CAREER_SAVE, Session.DEFAULT_SAVE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _open() -> void:
	g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass


func _race() -> Node:
	var r: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	r.scene_changer = func(_p): pass
	r.set_physics_process(false)
	return r


func _buttons(box: Node) -> Array:
	return box.find_children("*", "Button", true, false).filter(func(b): return not g._going(b))


func test_the_night_is_told_after_a_race_you_finished():
	c.orders.append({"part": "drag_radial", "line": "standard", "day": c.day + 1})
	c.start_night("heads_up", "mill_road", "rookie")
	Session.settle_career_night()  # the results slip did it
	_open()
	assert_true(g.news.any(func(n): return n.text.begins_with("Delivered")), str(g.news))
	assert_string_contains(g.race_message, "Night over")


func test_a_loan_you_had_to_take_is_told():
	_open()
	c.money = 0
	c.day = 7
	g.rest()
	assert_gt(c.loan, 0)
	assert_true(g.news.any(func(n): return n.text.contains("you owe it")), str(g.news))


func test_moving_up_and_new_regions_are_told():
	var lad: Array = c.world.ladders.harlan
	lad.erase(WorldState.PLAYER)
	lad.insert(1, WorldState.PLAYER)
	var boss: String = lad[0]
	for p in AiProfile.for_region("harlan"):
		if p.id != boss:
			c.world.beat(p.id)
	Session.event = null
	c.night = {"kind": "heads_up", "venue": "harlan_dragway", "opponent": boss, "mult": 1.0}
	var ev := RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile(boss)), 1)
	Session.event = ev
	while not ev.is_done():
		ev.report([0, 1] as Array[int])
	Session.settle_career_night()
	assert_string_contains(Session.last_night_message, "number 1 of 9")
	assert_eq(c.event.get("id"), "new_region")
	assert_string_contains(DayEvents.text(c.event), "Sundown")
	assert_eq(DayEvents.clean(JSON.parse_string(JSON.stringify(c.event))).id, "new_region", "and it survives a save")
	for id in DayEvents.STORY:
		assert_false(DayEvents._fits(id, c), "never by chance")


func test_only_the_car_in_pieces_stays_home():
	c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new()))
	c.hours_left = 2.0
	Session.charge(0, 12.0, "A long job", true)
	assert_true(Session.build.apart)
	assert_string_contains(c.start_night("heads_up", "mill_road", "rookie"), "drive another car")
	assert_eq(Session.drive_car(0), "")
	assert_eq(c.start_night("heads_up", "mill_road", "rookie"), "", "the other one is fine")
	var back := CarSave.parse(JSON.parse_string(JSON.stringify(c.cars[0])))
	assert_true(back.apart)
	c.night = {}
	c.carry_hours = 1.0
	c.end_day()
	assert_false(CarSave.parse(c.cars[0]).apart, "the work is done")


func test_help_is_paid_by_the_day():
	var p: AiProfile = AiProfile.for_region("harlan").filter(func(x): return x.hireable)[0]
	c.reputation = 100
	c.day = 3
	var before := c.money
	assert_eq(c.hire(p.id), "")
	c.day = 6
	c.fire(p.id)
	assert_eq(before - c.money, roundi(p.salary * 4 / 7.0), "four days")
	before = c.money
	var kind: String = Career.STAFF.keys()[0]
	c.hire_staff(kind)
	c.fire_staff(kind)
	assert_eq(before - c.money, roundi(Career.STAFF[kind].wage / 7.0), "one day")


func test_a_fixed_car_is_paid_even_if_you_forget_it():
	var j: Dictionary = c.jobs[0]
	c.accept_job(j.id)
	j.fixed = true
	j.due_day = c.day
	var before := c.money
	c.end_day()
	assert_gte(c.money, before + int(j.pay))


func test_doubled_purses_count_in_the_finals():
	c.purse_mult = 1.5
	c.world.region = "finals"
	c.start_night("bracket", "finals_raceway")
	assert_almost_eq(float(c.night.mult), 7.5, 0.001)
	assert_almost_eq(float(Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict()))).night.mult), 7.5, 0.001)


func test_the_finals_have_opponents_on_the_board():
	c.world.region = "finals"
	_open()
	assert_gt(g._opponent_ids().size(), 0)


func test_odds_count_the_lights():
	_open()
	g.select_venue("mill_road")
	var slow: AiProfile = AiProfile.get_profile("rookie").duplicate()
	var odds: float = g.odds_against(slow)
	var quick: AiProfile = slow.duplicate()
	quick.id = "quick"
	quick.reaction_mean_s = 0.0
	g._odds_key = 0
	if odds > 0.5:
		assert_gt(odds, 0.0)
	assert_gte(g.odds_against(quick), odds, "somebody quick at the lights pays better")


func test_the_sandbox_has_its_own_paint():
	Session.livery = Livery.random_for(77)
	var mine := str(Session.livery.to_dict())
	Session.enter_sandbox()
	assert_ne(str(Session.livery.to_dict()), mine)


func test_a_wrong_guess_is_said():
	_open()
	var j: Dictionary = c.jobs[0]
	g.accept_job(j.id)
	var right: String = FaultCatalog.get_fault(j.fault).slot
	var wrong: String = Session.build.model.stock_parts.keys().filter(func(s): return s != right)[0]
	g.open_window("jobs", "bay")
	g.job_replace(j.id, wrong)
	assert_string_contains(g._jobs_result, "wasn't it")
	g.job_replace(j.id, right)
	assert_string_contains(g._jobs_result, "Fixed")


func test_shops_say_what_happened():
	_open()
	g.open_window("shop", "new")
	var said := func() -> String: return "\n".join(g._pages.shop.boxes.new.find_children("*", "Label", true, false).filter(func(l): return not g._going(l)).map(func(l): return l.text))
	g.buy_new("drag_radial")
	assert_string_contains(said.call(), "Spare parts")
	c.money = 1
	g.buy_new("drag_radial")
	assert_string_contains(said.call(), "short")


func test_what_cannot_be_undone_asks_first():
	c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new()))
	_open()
	g.open_window("car", "garage")
	await wait_process_frames(3)
	var now := get_viewport().gui_get_focus_owner()
	assert_false(now.get_meta("risky", false), "the window doesn't open on Sell: %s" % now)
	var sell: Button = _buttons(g._pages.car.boxes.garage).filter(func(b): return b.text.begins_with("Sell"))[0]
	sell.pressed.emit()
	assert_eq(c.cars.size(), 1)
	assert_string_contains(sell.text, "again")
	sell.pressed.emit()
	assert_eq(c.cars.size(), 0)
	g.close_window()
	var day := c.day
	var rest: Button = g.place_view._signs.get_children().filter(func(b): return b.text == "End the day")[0]
	rest.pressed.emit()
	assert_eq(c.day, day, "ten hours left")
	rest.pressed.emit()
	assert_eq(c.day, day + 1)


func test_there_is_always_a_next_step():
	_open()
	assert_string_contains(g.next_step(), "0 of 8")
	c.world.region = "harlan"
	for p in AiProfile.for_region("harlan"):
		c.world.beat(p.id)
	assert_string_contains(g.next_step(), "highway")
	c.day = 7
	c.money = 10
	assert_string_contains(g.next_step(), "Bills")


func test_the_next_rival_is_pointed_out():
	_open()
	g.go_to("meet")
	g.select_venue("harlan_dragway")
	await wait_process_frames(3)
	var marked: Array = g.place_view.things.filter(func(t): return t.get("mark", false))
	assert_gt(marked.size(), 0)
	for t in marked:
		assert_false(c.world.has_beaten(t.rival), "only who is still to beat")


func test_next_car_keeps_the_keyboard():
	_open()
	g.go_to("dealership")
	await wait_process_frames(3)
	var next: Button = g.place_view._signs.get_children().filter(func(b): return b.text == "Next car")[0]
	next.grab_focus()
	for i in 3:
		(get_viewport().gui_get_focus_owner() as Button).pressed.emit()
		await wait_process_frames(3)
		assert_eq((get_viewport().gui_get_focus_owner() as Button).text, "Next car")


func test_the_tool_you_pointed_at_is_the_one():
	_open()
	g.go_to("speed_shop")
	g.place_view.press("welder")
	await wait_process_frames(3)
	assert_eq(get_viewport().gui_get_focus_owner().get_meta("focus_key", ""), "tool welder")


func test_rolling_up_stops_at_the_beam():
	var r := _race()
	var hold := func() -> RunInput: return r.stop_at_the_beam(RunInput.make(1.0, false))
	for i in 120 * 20:
		r.run.step(hold.call(), 1.0 / 120.0)
	assert_eq(r.run.phase, DragRun.Phase.STAGED, "holding the throttle no longer rolls through the beams")
	var at: float = r.run.front_m
	r.run.step(r.stop_at_the_beam(RunInput.make(0.0, false)), 1.0 / 120.0)
	for i in 12:
		r.run.step(hold.call(), 1.0 / 120.0)
	assert_gt(r.run.front_m, at, "who wants to can still creep in deeper")


func test_giving_up_takes_two_presses():
	c.start_night("heads_up", "mill_road", "rookie")
	Session.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 1)
	var r := _race()
	r.start_new_run(5)
	r.ask_restart()
	assert_ne(r.run.phase, DragRun.Phase.FINISHED)
	r._leaving_until = 0  # five seconds later it's a first press again
	r.ask_restart()
	assert_ne(r.run.phase, DragRun.Phase.FINISHED)
	r.ask_restart()
	assert_eq(r.run.disqualified_reason, "Forfeit")


func test_the_first_races_say_when_to_shift():
	var r := _race()
	r.hud.coach = true
	r.run.phase = DragRun.Phase.RUNNING
	assert_string_contains(r.hud._hint(), KeyBinds.hint("shift_up"))
	KeyBinds.on_pad = true
	assert_string_contains(r.hud._hint(), KeyBinds.name_of("pad", KeyBinds.code("shift_up", "pad")))
	r.hud.coach = false
	assert_eq(r.hud._hint(), "")


func test_less_flashing():
	Settings.calm = true
	var o := RaceOverlay.new()
	o.speed_mps = 90.0
	o.celebrate()
	o.advance(0.1)
	assert_eq([o._confetti.size(), o._streaks.size()], [0, 0])
	o.free()


func test_sixth_gear_can_be_set():
	_open()
	assert_true(g._spins.has("gear_6"))
	assert_eq(g._spins.nos_jet_1.max_value, 175.0)
