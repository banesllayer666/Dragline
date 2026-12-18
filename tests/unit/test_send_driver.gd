extends GutTest

const GARAGE := "res://src/garage/garage.tscn"
const RACE := "res://src/race/race.tscn"


func before_each():
	Session.start_career("normal", 1)
	Session.career.conditions.wet = false
	Session.career.reputation = 30
	Session.career.hire("sharp")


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


func _human_wins(ev: RaceEvent) -> void:
	var guard := 0
	while not ev.is_done() and guard < 16:
		guard += 1
		var r := ev.pending_human_race()
		if r.is_empty():
			break
		var order: Array = r.entrants.duplicate()
		order.sort_custom(func(a, b): return ev.entrants[a].is_human and not ev.entrants[b].is_human)
		ev.report(order)


func test_only_contracted_drivers():
	var g := _garage()
	assert_eq(g.set_driver("champ"), "Ren Takeda isn't on your team")
	assert_eq(g.set_driver("sharp"), "")
	g.start_bracket()
	assert_eq(Session.event.driver_id, "sharp")
	assert_eq(Session.event.entrants[0].name, "Kit Navarro")


func test_fired_driver_not_sent():
	var g := _garage()
	g.set_driver("sharp")
	Session.career.fire("sharp")
	g.start_bracket()
	assert_eq(Session.event.driver_id, "")
	assert_eq(Session.event.entrants[0].name, "You")


func test_watch_mode_finishes_without_input():
	Engine.time_scale = 8.0
	_garage().set_driver("sharp")
	_garage().start_bracket()
	Session.event.plan.soft_launch = true
	var scene = add_child_autofree(load(RACE).instantiate())
	scene.scene_changer = func(_p): pass
	assert_eq(scene.run.car.spec.launch_rpm, Session.build.to_spec().launch_rpm - 800.0, "soft launch")
	var guard := 0
	while scene.run.phase != DragRun.Phase.FINISHED and guard < 8000:
		await wait_physics_frames(1)
		guard += 1
	assert_eq(scene.run.phase, DragRun.Phase.FINISHED)
	assert_true(scene.run.timeslip != null and scene.run.timeslip.has_left(), "the driver launched")
	scene.restart()
	assert_ne(scene.run.disqualified_reason, "Forfeit", "R doesn't forfeit a driver you sent")


func test_plan_short_shift_and_nos():
	var p := AiProfile.get_profile("veteran")
	var spec := p.build().to_spec()
	var base := AiDriver.simulate([spec] as Array[CarSpec], [p] as Array[AiProfile], 5, ChristmasTree.TreeType.PRO)
	var planned := AiDriver.simulate([spec] as Array[CarSpec], [p] as Array[AiProfile], 5, ChristmasTree.TreeType.PRO,
		[], Timeslip.QUARTER_M, [], [], {"short_shift": true, "nos_from": 0, "soft_launch": false})
	var b: Array = base.lanes[0].car.shift_log
	var s: Array = planned.lanes[0].car.shift_log
	assert_lt(s[0].rpm, b[0].rpm - 200.0, "short-shifted")
	assert_false(planned.lanes[0].data_log.nos.has(true), "plan: no NOS")


func test_settlement_share_loyalty_reputation():
	var g := _garage()
	g.set_driver("sharp")
	g.start_bracket()
	_human_wins(Session.event)
	_garage()
	assert_eq(Session.career.money, 4000 - Career.ENTRY.bracket + 1500 - 450, "30 % to the driver")
	assert_eq(Session.career.contract("sharp").loyalty, 68)
	assert_eq(Session.career.reputation, 30 + 3 + 4)
	assert_eq(Session.career.world.rank_of_player("harlan"), 7, "team ladder")
	assert_true(Session.career.ledger.any(func(e): return e.text.contains("Kit Navarro") and e.amount == -450))


func test_own_driving_builds_reputation_too():
	var g := _garage()
	g.start_bracket()
	_human_wins(Session.event)
	_garage()
	assert_eq(Session.career.reputation, 30 + 3 + 4)
	assert_eq(Session.career.money, 4000 - Career.ENTRY.bracket + 1500)
