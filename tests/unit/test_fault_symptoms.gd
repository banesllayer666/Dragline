extends GutTest

const DT := 1.0 / 120.0
const STOCK := "res://data/cars/vortek_stinger_gt.tres"


func _spec() -> CarSpec:
	return load(STOCK).duplicate()


func _texts(car: CarSim) -> Array:
	return car.events.map(func(e): return e.text)


func _quarter(spec: CarSpec, nos_gear := 0) -> Dictionary:
	var car := CarSim.new(spec)
	var r := BotDriver.run_quarter(car, BotDriver.new(nos_gear))
	r.car = car
	return r


func test_misfire_slows_and_logs():
	var clean := _quarter(_spec())
	var s := _spec()
	s.misfire_rpm = 4500.0
	var bad := _quarter(s)
	assert_gt(bad.et, clean.et + 0.1)
	assert_eq(_texts(bad.car), ["Misfire above 4500 rpm"])


func test_cutout_logs_and_costs_time():
	var clean := _quarter(_spec())
	var s := _spec()
	s.cutout_at_m = 100.0
	var bad := _quarter(s)
	assert_gt(bad.et, clean.et + 0.2)
	assert_eq(_texts(bad.car), ["Engine cut out at 100 m"])


func test_nos_fail_logs():
	var none := _quarter(_spec())
	var s := _spec()
	s.nos_disabled = true
	var failed := _quarter(s, 3)
	assert_almost_eq(failed.et, none.et, 0.001, "no NOS power")
	assert_eq(_texts(failed.car), ["NOS didn't fire"])


func test_break_ends_run_dnf():
	var s := _spec()
	s.break_at_m = 50.0
	s.break_reason = "driveshaft"
	var run := DragRun.new(s, ChristmasTree.TreeType.PRO, 1)
	var bot := BotDriver.new()
	var guard := 0
	while run.phase != DragRun.Phase.FINISHED and guard < 120 * 40:
		var input := RunInput.make(1.0, false)
		if run.phase == DragRun.Phase.STAGED or run.phase == DragRun.Phase.TREE:
			input = RunInput.make(1.0, run.tree == null or run.time_s < run.tree.green_time_s())
		elif run.phase == DragRun.Phase.RUNNING:
			input = bot.input_for(run.car)
		run.step(input, DT)
		guard += 1
	assert_eq(run.disqualified_reason, "Broke: driveshaft")
	assert_between(run.front_m, 50.0, 55.0)
	var e := RaceRules.entry_for(run, 0)
	assert_true(e.dnf)
	assert_eq(e.reason, "Broke: driveshaft")
	assert_eq(run.data_log.events.size(), 1, "the data log keeps the clue")


func test_events_in_log_dict_roundtrip():
	var log := DataLog.new()
	log.events.append({"t": 2.5, "text": "Misfire above 5000 rpm"})
	var back := DataLog.from_dict(JSON.parse_string(JSON.stringify(log.to_dict())))
	assert_eq(back.events.size(), 1)
	assert_eq(back.events[0].text, "Misfire above 5000 rpm")
	var old := log.to_dict()
	old.erase("events")
	assert_eq(DataLog.from_dict(old).events.size(), 0, "logs saved before events still load")


func test_notes_on_timeslip():
	var s := _spec()
	s.misfire_rpm = 4500.0
	var run := DragRun.new(s, ChristmasTree.TreeType.PRO, 1)
	run.car.events.append({"t": 1.0, "text": "Misfire above 4500 rpm"})
	var panel: TimeslipPanel = add_child_autofree(TimeslipPanel.new())
	panel.show_slip(run)
	var text := "\n".join(panel.lines())
	assert_true(text.contains("Notes:"), text)
	assert_true(text.contains("Misfire above 4500 rpm"), text)


func test_clean_car_no_events():
	assert_eq(_quarter(_spec(), 3).car.events.size(), 0)


func test_spec_fault_fields_over_wire():
	var s := _spec()
	s.misfire_rpm = 5100.0
	s.cutout_at_m = 210.0
	s.break_at_m = 300.0
	s.break_reason = "driveshaft"
	s.nos_disabled = true
	var msg := NetProtocol.decode(NetProtocol.encode({"t": "set_car", "car": NetProtocol.spec_to_dict(s)}))
	var back := NetProtocol.spec_from_dict(msg.car)
	assert_eq(back.misfire_rpm, 5100.0)
	assert_eq(back.cutout_at_m, 210.0)
	assert_eq(back.break_at_m, 300.0)
	assert_eq(back.break_reason, "driveshaft")
	assert_true(back.nos_disabled)
