extends GutTest

const DT := 1.0 / 120.0
const STOCK := "res://data/cars/vortek_stinger_gt.tres"


func _drive(run: DragRun) -> void:
	var bot := NetBot.new()
	var guard := 0
	while run.phase != DragRun.Phase.FINISHED and guard < 120 * 40:
		run.step(bot.input_for(run), DT)
		guard += 1


func test_quarter_is_default():
	var run := DragRun.new(load(STOCK), ChristmasTree.TreeType.PRO, 1)
	assert_eq(run.finish_m, Timeslip.QUARTER_M)
	_drive(run)
	assert_eq(run.timeslip.finish_m, Timeslip.QUARTER_M)
	assert_eq(run.timeslip.et_s(), run.timeslip.quarter_et_s())
	assert_eq(run.timeslip.mph(), run.timeslip.quarter_mph())


func test_eighth_run_finishes_at_201m():
	var q := DragRun.new(load(STOCK), ChristmasTree.TreeType.PRO, 1)
	_drive(q)
	var e := DragRun.new(load(STOCK), ChristmasTree.TreeType.PRO, 1)
	e.finish_m = Timeslip.EIGHTH_M
	_drive(e)
	assert_true(e.timeslip.is_complete())
	assert_between(e.front_m, Timeslip.EIGHTH_M, Timeslip.EIGHTH_M + 1.0)
	assert_almost_eq(e.timeslip.et_s(), q.timeslip.eighth_et_s(), 0.001)
	assert_almost_eq(e.timeslip.mph(), q.timeslip.eighth_mph(), 0.01)
	assert_eq(e.timeslip.quarter_et_s(), -1.0)


func test_rules_use_the_finish():
	var e := DragRun.new(load(STOCK), ChristmasTree.TreeType.PRO, 1)
	e.finish_m = Timeslip.EIGHTH_M
	_drive(e)
	var entry := RaceRules.entry_for(e, 0)
	assert_false(entry.dnf)
	assert_almost_eq(entry.total_s, e.timeslip.reaction_time_s() + e.timeslip.et_s(), 1e-9)


func test_multirace_and_ai_sim_on_eighth():
	var specs: Array[CarSpec] = [load(STOCK), load(STOCK)]
	var profiles: Array[AiProfile] = [AiProfile.get_profile("regular"), AiProfile.get_profile("sharp")]
	var race := AiDriver.simulate(specs, profiles, 3, ChristmasTree.TreeType.PRO, [], Timeslip.EIGHTH_M)
	assert_true(race.is_finished())
	for lane in race.lanes:
		assert_eq(lane.finish_m, Timeslip.EIGHTH_M)
		assert_true(lane.timeslip.is_complete())
		assert_lt(lane.timeslip.et_s(), 9.5)


func test_panel_eighth_lines():
	var e := DragRun.new(load(STOCK), ChristmasTree.TreeType.PRO, 1)
	e.finish_m = Timeslip.EIGHTH_M
	_drive(e)
	var panel: TimeslipPanel = autofree(TimeslipPanel.new())
	panel.show_slip(e)
	var text := "\n".join(panel.lines())
	assert_true(text.contains("1/8 ET"), text)
	assert_false(text.contains("1/4"), text)
	assert_false(text.contains("1000'"), text)


func test_event_distance_in_race_scene():
	Session.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build),
		RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 2)
	Session.event.finish_m = Timeslip.EIGHTH_M
	var scene = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.scene_changer = func(_p): pass
	for lane in scene.race.lanes:
		assert_eq(lane.finish_m, Timeslip.EIGHTH_M)
	assert_eq(scene.track_view.finish_m, Timeslip.EIGHTH_M)
	var order := Session.event.simulate_ai_only_race({"entrants": [1, 1]})
	assert_eq(order.size(), 2)
	Session.event = null
