extends GutTest

const RACE := "res://src/race/race.tscn"
const GARAGE := "res://src/garage/garage.tscn"
const SAVE := "user://test_multicar.json"

var changed_to: Array[String] = []


func before_each():
	Session.save_path = SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.event = null
	changed_to.clear()
	Engine.time_scale = 8.0


func after_each():
	Engine.time_scale = 1.0
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)
	for a in ["throttle", "transbrake", "shift_up", "nos", "restart"]:
		Input.action_release(a)


func _you() -> Dictionary:
	return RaceEvent.human_entrant("You", Session.build)


func _field(n: int) -> Array:
	var out := [_you()]
	for p in AiProfile.all():
		if out.size() < n:
			out.append(RaceEvent.ai_entrant(p))
	return out


func _open_race() -> Node:
	var r = add_child_autofree(load(RACE).instantiate())
	r.scene_changer = func(path: String): changed_to.append(path)
	return r


## Drives the human lane with an AI driver (stands in for a player) through the test seam.
func _drive_human_with(scene: Node, profile_id: String, seed: int) -> void:
	var ai := AiDriver.new(AiProfile.get_profile(profile_id), seed)
	scene.human_input_override = func(run: DragRun): return ai.input_for(run)


func _await_results(scene: Node, max_frames := 6000) -> void:
	var guard := 0
	while not scene.timeslip_panel.visible and guard < max_frames:
		await wait_physics_frames(1)
		guard += 1


func test_solo_mode_unchanged():
	var scene := _open_race()
	assert_null(scene.race)
	assert_not_null(scene.run)
	assert_eq(scene.lane_views.size(), 1)


func test_heads_up_scene_runs_human_vs_ai():
	Session.event = RaceEvent.heads_up(_you(), RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 3)
	var scene := _open_race()
	assert_not_null(scene.race)
	assert_eq(scene.race.lanes.size(), 2)
	assert_eq(scene.lane_views.size(), 2)
	# The real input map for the human: creep, stage, hold, launch on green, shift on the light.
	Input.action_press("throttle")
	var run: DragRun = scene.run
	var guard := 0
	while run.phase == DragRun.Phase.STAGING and guard < 4000:
		await wait_physics_frames(1)
		guard += 1
	Input.action_release("throttle")
	Input.action_press("transbrake")
	Input.action_press("throttle")
	while (run.tree == null or run.time_s < run.tree.green_time_s() - 0.25) and guard < 8000:
		await wait_physics_frames(1)
		guard += 1
	Input.action_release("transbrake")
	var held := false
	while not scene.timeslip_panel.visible and guard < 16000:
		if held:
			Input.action_release("shift_up")
			held = false
		elif run.car.engine_rpm >= run.car.spec.shift_light_rpm and not run.car.is_shifting:
			Input.action_press("shift_up")
			held = true
		await wait_physics_frames(1)
		guard += 1
	assert_true(scene.timeslip_panel.visible)
	assert_true(Session.event.is_done())
	var text := "\n".join(scene.timeslip_panel.lines())
	assert_true(text.contains("Rusty Dekker"), text)
	assert_true(text.contains("Champion:"), text)


func test_wide_race_completes_all_lanes():
	Session.event = RaceEvent.wide(_field(8), 4)
	var scene := _open_race()
	assert_eq(scene.race.lanes.size(), 8)
	assert_eq(scene.lane_views.size(), 8)
	assert_almost_eq(scene.lane_views[1].scale.x, 0.5, 1e-6)
	# The human never stages: the tree arms after the timeout and the AI lanes race on.
	await _await_results(scene)
	assert_true(scene.timeslip_panel.visible)
	assert_true(Session.event.is_done())
	assert_ne(Session.event.champion(), 0)
	var results: Array = scene.race.results()
	assert_eq(results.size(), 8)
	assert_eq(results[7].reason, "Didn't stage")
	# The clock seeds the race, and the wildcard and hothead red-light now and then by design.
	assert_gte(results.filter(func(r): return not r.dnf and not r.red_light).size(), 4)


func test_bracket_flow_advances_to_champion():
	Session.event = RaceEvent.bracket(_field(8), 6)
	var scene := _open_race()
	var rounds := 0
	while not Session.event.is_done() and rounds < 5:
		_drive_human_with(scene, "champ", rounds + 1)
		await _await_results(scene)
		rounds += 1
		scene.restart()  # "R - next race" / "see the rest"
	await wait_physics_frames(2)
	assert_true(Session.event.is_done())
	assert_between(rounds, 1, 3)
	var text := "\n".join(scene.timeslip_panel.lines())
	assert_true(text.contains("Champion:"), text)


func test_position_shown_in_event_races():
	Session.event = RaceEvent.wide(_field(4), 2)
	var scene := _open_race()
	assert_between(scene.hud.current_place(), 1, 4)


func test_garage_race_tab_builds_events():
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(path: String): changed_to.append(path)
	g.select_tab("race")
	g.start_heads_up("pro")
	assert_eq(Session.event.format, "heads_up")
	assert_eq(Session.event.entrants[1].name, "Dana Voss")
	g.start_bracket()
	assert_eq(Session.event.format, "bracket")
	assert_eq(Session.event.entrants.size(), 8)
	assert_true(Session.event.entrants[0].is_human)
	g.start_wide()
	assert_eq(Session.event.format, "wide")
	g.start_race()
	assert_null(Session.event)
	assert_eq(changed_to.size(), 4)
	assert_eq(changed_to[0], RACE)
