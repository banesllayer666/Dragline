extends GutTest

const RACE := "res://src/race/race.tscn"
const SAVE := "user://test_pit.json"

var scene: Node


func before_each():
	Session.save_path = SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.event = RaceEvent.best_of_3(RaceEvent.human_entrant("You", Session.build),
		RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 4)
	scene = add_child_autofree(load(RACE).instantiate())
	scene.scene_changer = func(_p): pass


func after_each():
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func _between_runs() -> void:
	Session.event.report([0, 1])
	scene._results_shown = true


func test_only_between_runs():
	assert_eq(scene.pit_set("launch_rpm", 4000.0), "Pit stops are between runs")
	_between_runs()
	assert_eq(scene.pit_set("launch_rpm", 4000.0), "")
	assert_eq(Session.build.tune.launch_rpm, 4000.0)


func test_values_clamped_like_the_garage():
	_between_runs()
	scene.pit_set("boost_psi", 50.0)
	assert_eq(Session.build.clamped_tune().boost_psi, 0.0, "no turbo, no boost")
	scene.pit_set("launch_rpm", 99999.0)
	assert_lte(Session.build.tune.launch_rpm, Session.build.tune.rev_limiter_rpm)


func test_only_pit_fields():
	_between_runs()
	assert_eq(scene.pit_set("final_drive", 3.9), "Not a pit adjustment")
	assert_eq(scene.pit_set("gear_2", 2.0), "Not a pit adjustment")


func test_next_run_uses_it():
	_between_runs()
	scene.pit_set("launch_rpm", 4200.0)
	scene.continue_event()
	assert_eq(scene.run.car.spec.launch_rpm, 4200.0)


func test_plan_fields_go_to_the_event():
	_between_runs()
	scene.pit_set("plan_short_shift", true)
	scene.pit_set("plan_nos_from", 2)
	scene.pit_set("plan_soft_launch", true)
	assert_eq(Session.event.plan, {"short_shift": true, "nos_from": 2, "soft_launch": true})
	assert_true("\n".join(scene.pit_lines()).contains("Short-shift"))


func test_no_pit_after_the_event():
	Session.event.report([0, 1])
	Session.event.report([0, 1])
	scene._results_shown = true
	assert_eq(scene.pit_set("launch_rpm", 4000.0), "Pit stops are between runs")
