extends GutTest

const DT := 1.0 / 120.0


func _spec() -> CarSpec:
	return load("res://data/cars/vortek_stinger_gt.tres").duplicate()


## Stages, launches on green and drives with the bot; `each_tick` runs after every step.
func _full_run(spec: CarSpec, bot: BotDriver, each_tick := Callable()) -> DragRun:
	var run := DragRun.new(spec, ChristmasTree.TreeType.PRO, 1)
	var guard := 0
	while run.phase == DragRun.Phase.STAGING and guard < 1200:
		run.step(RunInput.make(1.0, false), DT)
		guard += 1
	run.step(RunInput.make(1.0, true), DT)
	while run.time_s < run.tree.green_time_s():
		run.step(RunInput.make(1.0, true), DT)
	while run.phase != DragRun.Phase.FINISHED and guard < 6000:
		run.step(bot.input_for(run.car), DT)
		if each_tick.is_valid():
			each_tick.call(run)
		guard += 1
	return run


func test_log_covers_the_run():
	var run := _full_run(_spec(), BotDriver.new())
	var log := run.data_log
	var et := run.timeslip.quarter_et_s()
	assert_between(log.size(), int(et * 20.0) - 3, int(et * 20.0) + 10)
	for i in range(1, log.size()):
		assert_gt(log.t_s[i], log.t_s[i - 1])
	assert_eq(log.t_s[0], 0.0)


func test_log_matches_car():
	var checked := [0]
	var mismatches := [0]
	var spy := func(run: DragRun):
		var log: DataLog = run.data_log
		if log.size() > checked[0]:
			checked[0] = log.size()
			if absf(log.rpm[log.size() - 1] - run.car.engine_rpm) > 0.5 or log.gear[log.size() - 1] != run.car.gear:
				mismatches[0] += 1
	_full_run(_spec(), BotDriver.new(), spy)
	assert_gt(checked[0], 100)
	assert_eq(mismatches[0], 0)


func test_log_flags_nos_and_boost():
	var s := _spec()
	s.boost_psi = 8.0
	s.spool_rpm = 3500.0
	var run := _full_run(s, BotDriver.new(3))
	var log := run.data_log
	var max_boost := 0.0
	var nos_seen := false
	for i in log.size():
		max_boost = maxf(max_boost, log.boost_psi[i])
		if log.nos[i]:
			nos_seen = true
			assert_gte(log.gear[i], 3, "NOS only from 3rd")
	assert_gt(max_boost, 7.0)
	assert_true(nos_seen)
	assert_almost_eq(log.afr[0], s.afr, 1e-4)


func test_log_round_trips_dict():
	var log := _full_run(_spec(), BotDriver.new(2)).data_log
	var back := DataLog.from_dict(JSON.parse_string(JSON.stringify(log.to_dict())))
	assert_eq(back.size(), log.size())
	assert_eq(back.gear, log.gear)
	assert_eq(back.nos, log.nos)
	for i in log.size():
		assert_almost_eq(back.rpm[i], log.rpm[i], 0.01)
		assert_almost_eq(back.t_s[i], log.t_s[i], 1e-4)


func test_from_dict_rejects_garbage():
	assert_eq(DataLog.from_dict({"t_s": "nope"}).size(), 0)
	assert_eq(DataLog.from_dict({}).size(), 0)
