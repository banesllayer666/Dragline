extends GutTest

const GARAGE := "res://src/garage/garage.tscn"
const RACE := "res://src/race/race.tscn"


func _a() -> Dictionary:
	return RaceEvent.human_entrant("You", CarBuild.stock(load(Session.MODEL_PATH)))


func _b() -> Dictionary:
	return RaceEvent.ai_entrant(AiProfile.get_profile("regular"))


func test_series_ends_at_two_wins():
	var ev := RaceEvent.best_of_3(_a(), _b(), 1)
	assert_eq(ev.format, "best_of_3")
	assert_eq(ev.next_race().label, "Run 1 of 3 (0-0)")
	ev.report([0, 1])
	assert_false(ev.is_done())
	assert_eq(ev.next_race().label, "Run 2 of 3 (1-0)")
	ev.report([1, 0])
	assert_eq(ev.next_race().label, "Run 3 of 3 (1-1)")
	ev.report([0, 1])
	assert_true(ev.is_done())
	assert_eq(ev.champion(), 0)
	assert_eq(ev.final_order(), [0, 1] as Array[int])
	assert_eq(ev.human_place(), 1)
	assert_eq(ev.races_run(), 3)
	assert_true(ev.next_race().is_empty())


func test_two_straight():
	var ev := RaceEvent.best_of_3(_a(), _b(), 1)
	ev.report([1, 0])
	ev.report([1, 0])
	assert_true(ev.is_done())
	assert_eq(ev.races_run(), 2)
	assert_eq(ev.human_place(), 2)


func _career_garage() -> Node:
	Session.start_career("normal", 1)
	Session.career.conditions.wet = false
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(_p): pass
	return g


func _end_career() -> void:
	Session.career = null
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func test_callout_is_a_series_and_ladder_moves_on_series_win_only():
	var g := _career_garage()
	var target: String = Session.career.world.callout_targets("harlan")[1]
	g.start_heads_up(target)
	assert_eq(Session.event.format, "best_of_3")
	Session.event.report([0, 1])
	Session.event.report([1, 0])
	Session.event.report([1, 0])
	var g2 = add_child_autofree(load(GARAGE).instantiate())
	g2.scene_changer = func(_p): pass
	assert_eq(Session.career.world.rank_of_player("harlan"), 9, "lost the series: no move")
	_end_career()


func test_street_heads_up_stays_one_run():
	var g := _career_garage()
	g.select_venue("mill_road")
	g.start_heads_up("rookie")
	assert_eq(Session.event.format, "heads_up")
	_end_career()


func test_test_night_three_passes():
	var g := _career_garage()
	g.start_race()
	var scene = add_child_autofree(load(RACE).instantiate())
	scene.scene_changer = func(_p): pass
	assert_eq(Session.test_passes, 1)
	scene.restart()
	scene.restart()
	assert_eq(Session.test_passes, 3)
	var run_before = scene.run
	scene.restart()
	assert_eq(scene.run, run_before, "no 4th pass")
	assert_true("\n".join(scene.timeslip_panel.lines()).contains("3 passes a night"))
	_end_career()


func test_sandbox_unlimited_passes():
	var scene = add_child_autofree(load(RACE).instantiate())
	for i in 5:
		var before = scene.run
		scene.restart()
		assert_ne(scene.run, before)
