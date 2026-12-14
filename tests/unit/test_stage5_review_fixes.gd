extends GutTest
## Regression tests for the stage-5 final review findings.

const GARAGE := "res://src/garage/garage.tscn"
const RACE := "res://src/race/race.tscn"
const STOCK := "res://data/cars/vortek_stinger_gt.tres"
const SAVE := "user://test_stage5_fixes.json"

var sent: Array[Dictionary] = []


func before_each():
	Session.save_path = SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.event = null
	Net.disconnect_from_server()
	sent.clear()


func after_each():
	Engine.time_scale = 1.0
	Input.action_release("restart")
	Net.disconnect_from_server()
	Net.transport = Callable()
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func _garage() -> Node:
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(_p): pass
	return g


# 1: fixes reach the server while online
func test_replace_resends_car_when_online():
	Net.transport = func(m): sent.append(m)
	Net.receive({"t": "welcome", "id": 3.0})
	sent.clear()
	Session.build.add_fault("driveshaft_crack", 100.0)
	var g := _garage()
	g.replace_part("differential")
	var cars := sent.filter(func(m): return m.t == "set_car")
	assert_eq(cars.size(), 1)
	assert_eq(NetProtocol.spec_from_dict(cars[0].car).break_at_m, -1.0, "the fixed car")


func test_solo_run_resends_car_when_online():
	Net.transport = func(m): sent.append(m)
	Net.receive({"t": "welcome", "id": 3.0})
	Net.pending_race = {}
	sent.clear()
	Engine.time_scale = 8.0
	var scene = add_child_autofree(load(RACE).instantiate())
	scene.scene_changer = func(_p): pass
	var bot := NetBot.new()
	scene.human_input_override = func(r: DragRun): return bot.input_for(r)
	var guard := 0
	while scene.run.phase != DragRun.Phase.FINISHED and guard < 8000:
		await wait_physics_frames(1)
		guard += 1
	await wait_physics_frames(2)
	assert_eq(sent.filter(func(m): return m.t == "set_car").size(), 1)


# 2: aborting a launched solo run still wears the car
func test_solo_restart_after_launch_applies_wear():
	Engine.time_scale = 8.0
	var scene = add_child_autofree(load(RACE).instantiate())
	scene.scene_changer = func(_p): pass
	var bot := NetBot.new()
	scene.human_input_override = func(r: DragRun): return bot.input_for(r)
	var guard := 0
	while scene.run.front_m < 30.0 and guard < 8000:
		await wait_physics_frames(1)
		guard += 1
	scene.restart()
	assert_gt(float(Session.build.wear.get("tyres", 0.0)), 0.0)


func test_solo_restart_before_launch_no_wear():
	var scene = add_child_autofree(load(RACE).instantiate())
	scene.scene_changer = func(_p): pass
	await wait_physics_frames(5)
	scene.restart()
	assert_true(Session.build.wear.is_empty())


# 3: notes once, slip never overflows
func test_dnf_notes_printed_once():
	var run := DragRun.new(load(STOCK), ChristmasTree.TreeType.PRO, 1)
	run.car.events.append({"t": 1.0, "text": "Broke: driveshaft"})
	run.disqualify("Broke: driveshaft")
	var panel: TimeslipPanel = autofree(TimeslipPanel.new())
	panel.show_slip(run)
	assert_eq(panel.lines().filter(func(l): return l == "Notes:").size(), 1)


func test_notes_and_shifts_fit_on_the_slip():
	var run := DragRun.new(load(STOCK), ChristmasTree.TreeType.PRO, 1)
	run.timeslip = Timeslip.new(0.0, 0.4)
	for i in 4:
		run.car.shift_log.append({"time_s": 0.0, "from_gear": i + 1, "to_gear": i + 2, "rpm": 6600.0, "quality": "perfect"})
	run.car.events.append({"t": 1.0, "text": "Misfire above 4900 rpm"})
	run.car.events.append({"t": 2.0, "text": "Engine cut out at 210 m"})
	var panel: TimeslipPanel = autofree(TimeslipPanel.new())
	panel.show_slip(run)
	assert_lte(panel.lines().size(), TimeslipPanel.max_lines())
	assert_lte(panel.text_bottom_y(), TimeslipPanel.ORIGIN.y + TimeslipPanel.SIZE.y)
	assert_true(panel.lines().has(" Engine cut out at 210 m"))
	assert_true(panel.lines().has("R - again  T - tree  G - garage"))


# 4: a known fault says which part to replace
func test_known_fault_names_its_part():
	Session.build.add_fault("driveshaft_crack", 100.0)
	Session.build.faults[0].diagnosed = true
	var g := _garage()
	var text := "\n".join(g.service_lines())
	assert_true(text.contains("Cracked driveshaft (replace differential: Stock diff)"), text)
