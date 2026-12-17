extends GutTest

const SAVE := "user://test_garage.json"
const GARAGE := "res://src/garage/garage.tscn"
const RACE := "res://src/race/race.tscn"

var garage: Node
var changed_to: Array[String] = []


func before_each():
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)
	Session.save_path = SAVE
	Session.loaded_from_disk = false
	Session.reset_to_stock()
	Session.last_log = null
	changed_to.clear()


func after_each():
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.last_log = null
	Input.action_release("garage")
	Input.action_release("throttle")


func _open_garage() -> Node:
	garage = add_child_autofree(load(GARAGE).instantiate())
	garage.scene_changer = func(path: String): changed_to.append(path)
	return garage


func test_garage_opens_on_car_tab():
	_open_garage()
	assert_eq(garage.tab, "car")
	assert_eq(garage.summary_lines()[0], "Vortek Stinger GT")


func test_garage_loads_the_saved_build_once():
	Session.build.install(PartCatalog.get_part("long_runner"))
	Session.save_build()
	Session.reset_to_stock()
	_open_garage()
	assert_eq(Session.build.parts["intake"].id, "long_runner")


func test_install_from_garage_changes_summary_and_saves():
	_open_garage()
	var before: String = garage.summary_lines()[1]
	var hp_before: float = garage.dyno_result().peak_hp
	assert_eq(garage.install_part_id("t61_turbo"), "")
	garage.set_tune("boost_psi", 10.0)
	assert_gt(garage.dyno_result().peak_hp, hp_before)
	assert_ne(garage.summary_lines()[1], before)
	Session.reset_to_stock()
	assert_true(Session.load_build())
	assert_eq(Session.build.parts["power_adder"].id, "t61_turbo")
	assert_eq(Session.build.tune.boost_psi, 10.0)


func test_refused_install_shows_reason():
	_open_garage()
	assert_eq(garage.install_part_id("kanzai_i6_manifold"), "Made for the Kanzai engine - the Vortek Stinger GT has a Vortek engine")
	assert_eq(garage.reason_text(), "Made for the Kanzai engine - the Vortek Stinger GT has a Vortek engine")
	assert_eq(garage.remove_slot("gearbox"), "gearbox can't be left empty")


func test_tune_spinbox_respects_clamp():
	_open_garage()
	garage.install_part_id("t61_turbo")
	garage.select_tab("tune")
	garage.set_tune("boost_psi", 40.0)
	assert_eq(Session.build.tune.boost_psi, 12.0)
	assert_almost_eq(garage.spin_value("boost_psi"), Units.bar(12.0), 0.03, "shown in bar")
	garage.set_tune("gear_3", 2.5)
	var r: PackedFloat32Array = Session.build.tune.gear_ratios
	assert_lt(r[2], r[1])
	assert_almost_eq(garage.spin_value("gear_3"), r[2], 1e-4)


func test_nos_jets_editable_per_stage():
	_open_garage()
	garage.install_part_id("nos_dual")
	garage.set_tune("nos_jet_2", 60.0)
	garage.set_tune("nos_from_2", 3)
	assert_eq(Session.build.tune.nos_jets_hp, PackedFloat32Array([75.0, 60.0]))
	assert_eq(Session.build.tune.nos_stage_from_gear, PackedInt32Array([1, 3]))


func test_dyno_and_log_tabs():
	_open_garage()
	garage.select_tab("dyno")
	assert_eq(garage.tab, "dyno")
	assert_eq(garage.dyno_graph().series_count(), 2)
	garage.select_tab("log")
	assert_eq(garage.log_message(), "No run yet - go race!")
	Session.last_log = _bot_log()
	garage.select_tab("log")
	assert_gte(garage.log_graph().series_count(), 2)
	assert_false(garage.log_message().begins_with("No run yet"))


func test_start_race_saves_and_switches():
	_open_garage()
	garage.install_part_id("drag_radial")
	garage.start_race()
	assert_eq(changed_to, [RACE] as Array[String])
	Session.reset_to_stock()
	Session.load_build()
	assert_eq(Session.build.parts["tyres"].id, "drag_radial")


func test_race_uses_session_build():
	Session.build.install(PartCatalog.get_part("et_slick"))
	var race = add_child_autofree(load(RACE).instantiate())
	assert_almost_eq(float(race.run.car.spec.tyre_grip), 2.02, 0.0001)


func test_garage_action_returns_from_race():
	var race = add_child_autofree(load(RACE).instantiate())
	race.scene_changer = func(path: String): changed_to.append(path)
	Input.action_press("garage")
	await wait_physics_frames(2)
	Input.action_release("garage")
	assert_eq(changed_to, [GARAGE] as Array[String])


func test_finished_race_is_stored_in_session():
	var race = add_child_autofree(load(RACE).instantiate())
	var run: DragRun = race.run
	var bot := BotDriver.new()
	var guard := 0
	while run.phase != DragRun.Phase.TREE and guard < 2000:
		run.step(RunInput.make(1.0, run.phase == DragRun.Phase.STAGED), 1.0 / 120.0)
		guard += 1
	while run.time_s < run.tree.green_time_s():
		run.step(RunInput.make(1.0, true), 1.0 / 120.0)
	while run.front_m < 398.0 and guard < 9000:
		run.step(bot.input_for(run.car), 1.0 / 120.0)
		guard += 1
	Input.action_press("throttle")
	guard = 0
	while run.phase != DragRun.Phase.FINISHED and guard < 600:
		await wait_physics_frames(1)
		guard += 1
	assert_eq(Session.last_log, run.data_log)
	assert_true(Session.last_slip_lines.size() > 5)


func _bot_log() -> DataLog:
	var run := DragRun.new(Session.build.to_spec(), ChristmasTree.TreeType.PRO, 1)
	var guard := 0
	while run.phase != DragRun.Phase.TREE and guard < 2000:
		run.step(RunInput.make(1.0, run.phase == DragRun.Phase.STAGED), 1.0 / 120.0)
		guard += 1
	while run.time_s < run.tree.green_time_s():
		run.step(RunInput.make(1.0, true), 1.0 / 120.0)
	var bot := BotDriver.new()
	while run.phase != DragRun.Phase.FINISHED and guard < 9000:
		run.step(bot.input_for(run.car), 1.0 / 120.0)
		guard += 1
	return run.data_log
