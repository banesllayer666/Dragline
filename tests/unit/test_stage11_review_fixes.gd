extends GutTest
## Regressions found by the sponsors, staff and meets review.

var c: Career
var g: Node


func before_each():
	Session.start_career("normal", 4)
	c = Session.career
	c.money = 20000
	c.reputation = 80
	c.day = 5
	c.conditions = Conditions.standard()
	g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	g.select_venue("harlan_dragway")


func after_each():
	Net.disconnect_from_server()
	Net.transport = Callable()
	Session.career = null
	Session.event = null
	Session.driver_id = ""
	Session.venue_id = ""
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _scene() -> Node:
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.set_physics_process(false)
	scene.scene_changer = func(_p): pass
	return scene


func test_letting_staff_go_pays_the_days_worked():
	c.day = 1
	c.hire_staff("mechanic")
	c.day = 7
	c.fire_staff("mechanic")
	assert_eq(c.money, 20000 - 650, "Sunday: the whole week")
	c.hire_staff("mechanic")
	c.day = 8
	c.fire_staff("mechanic")
	assert_eq(c.money, 20000 - 650 - roundi(650 / 7.0), "Monday: one day")


func test_reloading_after_letting_staff_go_keeps_todays_hours():
	c.hire_staff("mechanic")
	c.end_day()
	assert_eq(c.hours_left, 15.0)
	c.fire_staff("mechanic")
	assert_eq(Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict()))).hours_left, 15.0)


func test_a_dropped_sponsor_does_not_sign_again_at_once():
	c.sign_sponsor("Redline Garage")
	c.drop_sponsor("Redline Garage")
	assert_string_contains(c.sign_sponsor("Redline Garage"), "day")


func test_a_driver_signed_after_qualifying_is_not_also_a_rival():
	g.start_qualifying()
	c.qualify_pass(13.0)
	Session.settle_career_night()
	c.conditions = Conditions.standard()
	var signed: String = c.meet.order.filter(func(id): return id != "player")[0]
	c.contracts.append({"id": signed, "loyalty": 60})
	Session.driver_id = signed
	assert_eq(g.start_main_event(), "")
	var names: Array = Session.event.entrants.map(func(e): return e.name)
	assert_eq(names.count(AiProfile.get_profile(signed).display_name), 1, str(names))


func test_with_drivers_under_contract_there_is_still_a_cut():
	for p in AiProfile.for_region("harlan").slice(0, 2):
		c.contracts.append({"id": p.id, "loyalty": 60})
	g.start_qualifying()
	c.qualify_pass(25.0)
	Session.settle_career_night()
	assert_true(c.meet.is_empty(), "eight quicker cars turned up")


func test_friends_races_set_no_qualifying_time():
	g.start_qualifying()
	var car := NetProtocol.spec_to_dict(Session.build.to_spec())
	Net.transport = func(_m): pass
	Net.receive({"t": "welcome", "id": 5.0})
	Net.receive({"t": "race", "race_id": 1.0, "label": "x", "seed": 1.0, "lanes": [{"name": "Me", "peer": 5.0, "profile": "", "car": car}]})
	var scene := _scene()
	assert_not_null(scene.net_race)
	var run: DragRun = scene.run
	run.arm(ChristmasTree.new(ChristmasTree.TreeType.PRO, 1.0))
	var d := AiDriver.new(AiProfile.get_profile("veteran"), 1)
	var guard := 0
	while run.phase != DragRun.Phase.FINISHED and guard < 5000:
		run.step(d.input_for(run), 1.0 / 120.0)
		guard += 1
	scene._count_test_pass()
	assert_false(c.night.has("best_et"))
	assert_eq(Session.test_passes, 0)


func test_the_driver_you_send_qualifies():
	var p: AiProfile = AiProfile.for_region("harlan").filter(func(x): return x.hireable)[0]
	c.contracts.append({"id": p.id, "loyalty": 60})
	Session.driver_id = p.id
	g.start_qualifying()
	var scene := _scene()
	scene.human_input_override = func(_r): return RunInput.make(0.0, false)
	var guard := 0
	while scene.run.phase != DragRun.Phase.FINISHED and guard < 6000:
		scene._step_solo()
		guard += 1
	assert_true(scene.run.timeslip.is_complete(), "nobody else touched the pedals")
	assert_true(c.night.has("best_et"))
	assert_string_contains(scene.hud.watch_text, p.display_name)


func _visible(label_text: String, root: Node) -> bool:
	for l in root.find_children("*", "Label", true, false):
		if not l.is_queued_for_deletion() and l.is_visible_in_tree() and l.text.contains(label_text):
			var line: int = l.text.substr(0, l.text.find(label_text)).count("\n")
			var y: float = l.get_global_rect().position.y + line * l.get_line_height()
			return y + l.get_line_height() <= 270.0
	return false


func test_why_the_meet_is_closed_is_on_screen():
	g.select_tab("race")
	c.day = 4
	g.start_qualifying()
	await wait_process_frames(2)
	assert_true(_visible("Friday nights", g))
	g.start_main_event()
	await wait_process_frames(2)
	assert_true(_visible("Qualify first", g))


func test_team_answers_are_on_screen():
	c.reputation = 0
	g.select_tab("drivers")
	g.sign_sponsor("Kanzai Tyres")
	await wait_process_frames(2)
	assert_true(_visible("want reputation", g))


func test_race_tab_tells_the_meet_fee_and_prizes():
	var text := "\n".join(g.race_lines())
	assert_string_contains(text, "$300")
	assert_string_contains(text, "$3,500")


func test_hardcore_sponsor_money_counts_before_bankruptcy():
	Session.start_career("hardcore", 4)
	c = Session.career
	c.reputation = 80
	c.day = 7
	c.money = 0
	c.loan = c.loan_limit() - 100
	c.sign_sponsor("Kanzai Tyres")
	c.sign_sponsor("Brennwald Bearings")
	for dl in c.deals:
		dl.wins = 9
	c.end_day()
	assert_false(c.over)
