extends GutTest

const DT := 1.0 / 120.0


func _profile(id: String) -> AiProfile:
	var p: AiProfile = load("res://data/drivers/%s.tres" % id)
	assert_not_null(p, id)
	return p


## Solo pass for an AI on a given car; returns the run.
func _ai_run(profile: AiProfile, spec: CarSpec, seed: int) -> DragRun:
	var run := DragRun.new(spec, ChristmasTree.TreeType.PRO, seed)
	var ai := AiDriver.new(profile, seed)
	var guard := 0
	while run.phase != DragRun.Phase.FINISHED and guard < 120 * 40:
		run.step(ai.input_for(run), DT)
		guard += 1
	return run


func _stock_spec() -> CarSpec:
	return load("res://data/cars/vortek_stinger_gt.tres")


func test_profiles_load():
	var ids := {}
	for p in AiProfile.all():
		assert_false(ids.has(p.id), p.id)
		ids[p.id] = true
		assert_ne(p.display_name, "")
		assert_between(p.skill, 1, 5)
		var b := p.build()
		assert_not_null(b)
		assert_gt(Dyno.run(b.to_spec()).peak_hp, 250.0, p.id)
	assert_eq(ids.size(), 8)


func test_ai_completes_a_pass_deterministically():
	var a := _ai_run(_profile("regular"), _stock_spec(), 5)
	var b := _ai_run(_profile("regular"), _stock_spec(), 5)
	var c := _ai_run(_profile("regular"), _stock_spec(), 6)
	assert_true(a.timeslip.is_complete())
	assert_eq(a.timeslip.quarter_et_s(), b.timeslip.quarter_et_s())
	assert_eq(a.timeslip.reaction_time_s(), b.timeslip.reaction_time_s())
	assert_ne(a.timeslip.reaction_time_s(), c.timeslip.reaction_time_s())


func _total(run: DragRun) -> float:
	if run.timeslip == null or not run.timeslip.is_complete() or run.timeslip.red_light():
		return INF
	return run.timeslip.reaction_time_s() + run.timeslip.quarter_et_s()


func test_better_driver_wins_more():
	var wins := 0
	for s in 20:
		if _total(_ai_run(_profile("sharp"), _stock_spec(), s)) < _total(_ai_run(_profile("rookie"), _stock_spec(), s)):
			wins += 1
	assert_gte(wins, 15)


func test_hothead_red_lights_sometimes():
	var reds := 0
	for s in 40:
		if _ai_run(_profile("hothead"), _stock_spec(), s).timeslip.red_light():
			reds += 1
	gut.p("hothead red lights: %d / 40" % reds)
	assert_between(reds, 1, 25)


func test_pro_rarely_red_lights_and_cuts_good_lights():
	var reds := 0
	var rt_sum := 0.0
	for s in 20:
		var r := _ai_run(_profile("pro"), _stock_spec(), s)
		if r.timeslip.red_light():
			reds += 1
		else:
			rt_sum += r.timeslip.reaction_time_s()
	assert_lte(reds, 1)
	# Green can't be timed any more: a .400 plus a sharp reaction plus their own (0.255 s after green in all) plus the car's rollout.
	var ai := AiDriver.new(_profile("pro"), 1)
	var best := ChristmasTree.PRO_DELAY_S + AiDriver.LIGHT_REACTION_S + ai.rollout_time(_stock_spec())
	assert_lt(rt_sum / (20 - reds), best + _profile("pro").reaction_mean_s + 0.02)
	assert_gt(rt_sum / (20 - reds), best + _profile("pro").reaction_mean_s - 0.02)


func test_ai_never_soft_locks():
	for p in AiProfile.all():
		var run := DragRun.new(p.build().to_spec(), ChristmasTree.TreeType.PRO, 3)
		var ai := AiDriver.new(p, 3)
		var t := 0.0
		while run.tree == null and t < 10.0:
			run.step(ai.input_for(run), DT)
			t += DT
		assert_not_null(run.tree, "%s armed the tree" % p.id)
		assert_eq(run.disqualified_reason, "", p.id)


func test_ai_shift_points_scatter_around_the_light():
	var run := _ai_run(_profile("rookie"), _stock_spec(), 11)
	var rpms := []
	for s in run.car.shift_log:
		rpms.append(int(s.rpm))
	assert_gte(rpms.size(), 3)
	assert_gt(rpms.max() - rpms.min(), 50, "rookie's shifts vary: %s" % [rpms])
