extends GutTest
## Regression tests for the stage-3 final review.

const RACE := "res://src/race/race.tscn"
const GARAGE := "res://src/garage/garage.tscn"

var changed_to: Array[String] = []


func before_each():
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.event = null
	changed_to.clear()
	Engine.time_scale = 8.0


func after_each():
	Engine.time_scale = 1.0
	Session.event = null
	Session.reset_to_stock()


func _ai(id: String) -> Dictionary:
	return RaceEvent.ai_entrant(AiProfile.get_profile(id))


func _you() -> Dictionary:
	return RaceEvent.human_entrant("You", Session.build)


func _open_race() -> Node:
	var r = add_child_autofree(load(RACE).instantiate())
	r.scene_changer = func(path: String): changed_to.append(path)
	return r


func _champ_driver(scene: Node, seed: int) -> void:
	var ai := AiDriver.new(AiProfile.get_profile("champ"), seed)
	scene.human_input_override = func(run: DragRun): return ai.input_for(run)


func _await_results(scene: Node) -> void:
	var guard := 0
	while not scene.timeslip_panel.visible and guard < 6000:
		await wait_physics_frames(1)
		guard += 1


func test_bracket_standard_seeding():
	var field := [_you()]
	for id in ["champ", "pro", "veteran", "hothead", "sharp", "wildcard", "regular"]:
		field.append(_ai(id))
	var ev := RaceEvent.bracket(field, 1)
	assert_eq(ev.first_round_pairs(), [[0, 7], [3, 4], [1, 6], [2, 5]])


func test_bracket_matches_are_real_pairs():
	for n in range(2, 9):
		var field := []
		for i in n:
			field.append(_ai(["rookie", "regular", "wildcard", "sharp", "hothead", "veteran", "pro", "champ"][i]))
		var ev := RaceEvent.bracket(field, 2)
		while not ev.is_done():
			var r := ev.next_race()
			assert_gte(r.entrants[0], 0)
			assert_gte(r.entrants[1], 0)
			assert_ne(r.entrants[0], r.entrants[1])
			ev.report(ev.simulate_ai_only_race(r))


func test_heads_up_is_labelled_heads_up():
	var ev := RaceEvent.heads_up(_you(), _ai("rookie"), 1)
	assert_eq(ev.next_race().label, "Heads-up")


func test_garage_field_has_strongest_drivers_and_you_meet_the_weakest_first():
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(path: String): changed_to.append(path)
	g.start_bracket()
	var ev: RaceEvent = Session.event
	assert_eq(ev.entrants.size(), 8)
	assert_eq(ev.entrants[1].profile.id, "champ")
	var first := ev.next_race()
	assert_eq(first.entrants, [0, 7])
	var skills := []
	for i in range(1, 8):
		skills.append(ev.entrants[i].profile.skill)
	assert_eq(ev.entrants[7].profile.skill, skills.min())


func test_bracket_winner_is_told_next_race_and_wins_three_rounds():
	Session.build = AiProfile.get_profile("elise_moreau").build()  # far quicker than this field, also without nitrous (the champ never uses it)
	var field := [_you()]
	for id in ["pro", "veteran", "hothead", "sharp", "wildcard", "regular", "rookie"]:
		field.append(_ai(id))
	Session.event = RaceEvent.bracket(field, 6)
	var scene := _open_race()
	var rounds := 0
	while not Session.event.is_done() and rounds < 5:
		_champ_driver(scene, rounds + 1)
		await _await_results(scene)
		rounds += 1
		var footer: String = scene.timeslip_panel.lines()[-1]
		if not Session.event.is_done():
			assert_true(footer.contains("next race"), "round %d footer: %s" % [rounds, footer])
		scene.restart()
	assert_eq(rounds, 3)
	assert_eq(Session.event.champion(), 0)


func test_tree_key_after_results_does_not_replay():
	Session.event = RaceEvent.heads_up(_you(), _ai("rookie"), 2)
	var scene := _open_race()
	_champ_driver(scene, 1)
	await _await_results(scene)
	var decided_race = scene.race
	var races := Session.event.races_run()
	scene.toggle_tree()
	await wait_physics_frames(3)
	assert_eq(scene.race, decided_race, "no rebuilt race")
	assert_eq(Session.event.races_run(), races)
	assert_true(scene.timeslip_panel.visible)


func test_restart_mid_event_race_forfeits():
	Session.event = RaceEvent.heads_up(_you(), _ai("rookie"), 3)
	var scene := _open_race()
	await wait_physics_frames(5)
	assert_eq(scene.buttons["restart"].text, "R forfeit")
	scene.restart()
	assert_eq(scene.run.disqualified_reason, "Forfeit")
	await _await_results(scene)
	assert_true(Session.event.is_done())
	assert_eq(Session.event.champion(), 1)
	assert_eq(scene.buttons["restart"].text, "R next")


func test_two_wheel_notches_give_two_shifts():
	var scene := _open_race()
	for n in 2:
		for pressed in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_WHEEL_UP
			e.pressed = pressed
			e.factor = 1.0
			Input.parse_input_event(e)
	Input.flush_buffered_events()
	assert_true(scene.read_input().shift_up)
	assert_true(scene.read_input().shift_up)
	assert_false(scene.read_input().shift_up)


func test_human_lane_drawn_in_front():
	Session.event = RaceEvent.wide([_you(), _ai("rookie"), _ai("pro"), _ai("sharp")], 4)
	var scene := _open_race()
	var front: int = scene.lane_views[scene.human_lane].z_index
	for i in scene.lane_views.size():
		if i != scene.human_lane:
			assert_lt(scene.lane_views[i].z_index, front)
