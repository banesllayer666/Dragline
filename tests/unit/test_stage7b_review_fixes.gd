extends GutTest
## Regression tests for the stage-7b final review findings.

const GARAGE := "res://src/garage/garage.tscn"
const RACE := "res://src/race/race.tscn"


func before_each():
	Session.start_career("normal", 1)
	Session.career.conditions.wet = false
	Session.career.reputation = 30


func after_each():
	Engine.time_scale = 1.0
	Session.career = null
	Session.event = null
	Session.driver_id = ""
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _garage() -> Node:
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(_p): pass
	return g


# 1: your own driver isn't an opponent
func test_contracted_driver_not_in_field_or_callouts():
	Session.career.hire("rookie")
	var g := _garage()
	g.set_driver("rookie")
	g.start_bracket()
	var names := Session.event.entrants.map(func(e): return e.name)
	assert_eq(names.count("Rusty Dekker"), 1, str(names))
	assert_eq(Session.event.entrants.size(), 8)
	Session.event = null
	Session.career.night = {}
	var targets: Array = Session.career.world.callout_targets("harlan", Session.career.team_ids())
	assert_false(targets.has("rookie"))
	assert_eq(targets.size(), 2)
	assert_eq(g.start_heads_up("rookie"), "Rusty Dekker drives for you")


# 2: dial-in results say what happened
func test_result_text():
	var race = load("res://src/race/race.gd")
	assert_eq(race.result_text({"dnf": false, "red_light": false, "total_s": 13.5}), "13.500")
	assert_eq(race.result_text({"dnf": true, "red_light": false, "reason": "Didn't stage", "total_s": INF}), "Didn't stage")
	assert_eq(race.result_text({"dnf": false, "red_light": false, "total_s": 13.9, "dial": 13.2, "breakout": 0.0, "et": 13.25}),
		"ET 13.250 on 13.20")
	assert_eq(race.result_text({"dnf": false, "red_light": false, "total_s": 13.9, "dial": 13.2, "breakout": 0.05, "et": 13.15,
		"reason": "Breakout (-0.050)"}), "Breakout (-0.050) ET 13.150 on 13.20")
	assert_true("\n".join(_garage().race_lines()).contains("Dial-in bracket entry $100 (win $1,000)"))


# 3: NOS in the pit, and a sent driver uses your nitrous
func test_pit_nos_controls_and_sent_driver_uses_nos():
	Session.career.hire("sharp")
	var g := _garage()
	g.set_driver("sharp")
	var target: String = Session.career.world.callout_targets("harlan", Session.career.team_ids())[1]
	g.start_heads_up(target)
	var scene = add_child_autofree(load(RACE).instantiate())
	scene.scene_changer = func(_p): pass
	assert_gt(scene._driver_ai.nos_from, 0, "own call falls back to the car's NOS setting")
	Session.event.report([0, 1])
	scene._results_shown = true
	assert_eq(scene.pit_set("plan_nos_from", 7), "NOS from must be -1 (own call) to 4")
	assert_eq(scene.pit_set("plan_nos_from", 2), "")
	assert_eq(scene.pit_set("nos_jet_1", 100.0), "")
	scene.pit_open()
	var kinds: Array = scene._pit_panel.find_children("*", "OptionButton", true, false)
	assert_eq(kinds.size(), 1, "a NOS-from picker")
	assert_eq(scene.pit_field_names().has("nos_jet_1"), true)


# 4: only passes that left the line count
func test_test_night_counts_real_passes():
	Engine.time_scale = 8.0
	_garage().start_race()
	var scene = add_child_autofree(load(RACE).instantiate())
	scene.scene_changer = func(_p): pass
	scene.toggle_tree()
	scene.toggle_tree()
	scene.restart()
	assert_eq(Session.test_passes, 0, "re-staging doesn't use a pass")
	var bot := NetBot.new()
	scene.human_input_override = func(r: DragRun): return bot.input_for(r)
	for i in 3:
		var guard := 0
		while not (scene.run.timeslip != null and scene.run.timeslip.has_left()) and guard < 4000:
			await wait_physics_frames(1)
			guard += 1
		scene.restart()
	assert_eq(Session.test_passes, 3)
	assert_null(scene.run, "the strip is closed")
	assert_true("\n".join(scene.timeslip_panel.lines()).contains("3 passes a night"))
