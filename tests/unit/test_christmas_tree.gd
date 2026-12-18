extends GutTest
## Green comes 0.5 s later than a real tree, plus a random wait, so a start can't be timed.


func test_pro_tree():
	var tree := ChristmasTree.new(ChristmasTree.TreeType.PRO, 2.0)
	assert_almost_eq(tree.green_time_s(), 2.9, 1e-6, "0.4 s + 0.5 s slower")
	assert_almost_eq(tree.reference_time_s(), 2.5, 1e-6, "a perfect light still reads .400")
	assert_eq(tree.lit_lights(1.9), [])
	assert_eq(tree.lit_lights(2.1), ["amber1", "amber2", "amber3"])
	assert_eq(tree.lit_lights(2.85), ["amber1", "amber2", "amber3"])
	assert_eq(tree.lit_lights(2.95), ["green"])


func test_full_tree():
	var tree := ChristmasTree.new(ChristmasTree.TreeType.FULL, 0.0)
	assert_eq(tree.lit_lights(0.2), ["amber1"])
	assert_eq(tree.lit_lights(0.7), ["amber2"])
	assert_eq(tree.lit_lights(1.2), ["amber3"])
	assert_eq(tree.lit_lights(1.9), ["amber3"], "the last amber stays on while it waits")
	assert_eq(tree.lit_lights(2.1), ["green"])
	assert_almost_eq(tree.green_time_s(), 2.0, 1e-6)
	assert_almost_eq(tree.reference_time_s(), 1.5, 1e-6)


func test_green_exactly_at_green_time():
	var tree := ChristmasTree.new(ChristmasTree.TreeType.PRO, 1.0)
	assert_eq(tree.lit_lights(tree.green_time_s()), ["green"])


func test_the_wait_moves_only_green():
	var a := ChristmasTree.new(ChristmasTree.TreeType.FULL, 0.0, 0.0)
	var b := ChristmasTree.new(ChristmasTree.TreeType.FULL, 0.0, 0.4)
	assert_eq(a.lit_lights(1.2), b.lit_lights(1.2), "ambers come on at the same beat")
	assert_almost_eq(b.green_time_s() - a.green_time_s(), 0.4, 1e-6)
	assert_almost_eq(b.green_time_s() - b.reference_time_s(), 0.5, 1e-6)
	var flag := ChristmasTree.new(ChristmasTree.TreeType.FLAG, 0.0, 0.5)
	assert_almost_eq(flag.green_time_s(), ChristmasTree.PRO_DELAY_S, 1e-6, "the flag has its own randomness")


func test_green_never_on_the_same_beat():
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var gaps := {}
	for i in 40:
		var w := ChristmasTree.roll_wait(ChristmasTree.TreeType.PRO, rng)
		assert_between(w, 0.0, ChristmasTree.WAIT_SPREAD_S)
		var t := ChristmasTree.new(ChristmasTree.TreeType.PRO, 0.0, w)
		gaps[snappedf(t.green_time_s(), 0.05)] = true
	assert_gt(gaps.size(), 6, "the wait for green changes from start to start")


func test_runs_roll_their_own_wait():
	var seen := {}
	for seed in 12:
		var run := DragRun.new(load("res://data/cars/vortek_stinger_gt.tres"), ChristmasTree.TreeType.PRO, seed)
		var guard := 0
		while run.tree == null and guard < 2000:
			run.step(RunInput.make(1.0, run.phase != DragRun.Phase.STAGING), 1.0 / 120.0)
			guard += 1
		assert_not_null(run.tree)
		seen[snappedf(run.tree.green_time_s() - run.tree.start_time_s, 0.05)] = true
	assert_gt(seen.size(), 3)
