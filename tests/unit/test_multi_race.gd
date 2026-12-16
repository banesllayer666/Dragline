extends GutTest

const DT := 1.0 / 120.0


func _spec() -> CarSpec:
	return load("res://data/cars/vortek_stinger_gt.tres")


func _specs(n: int) -> Array[CarSpec]:
	var out: Array[CarSpec] = []
	for i in n:
		out.append(_spec())
	return out


func _ais(ids: Array, seed: int) -> Array[AiDriver]:
	var out: Array[AiDriver] = []
	for i in ids.size():
		out.append(AiDriver.new(AiProfile.get_profile(ids[i]), seed * 10 + i))
	return out


## Runs a race where every lane is an AI; returns the race.
func _ai_race(ids: Array, seed: int) -> MultiRace:
	var specs: Array[CarSpec] = []
	for id in ids:
		specs.append(AiProfile.get_profile(id).build().to_spec())
	var race := MultiRace.new(specs, ChristmasTree.TreeType.PRO, seed)
	var ais := _ais(ids, seed)
	var guard := 0
	while not race.is_finished() and guard < 120 * 60:
		var inputs: Array[RunInput] = []
		for i in ais.size():
			inputs.append(ais[i].input_for(race.lanes[i]))
		race.step(inputs, DT)
		guard += 1
	return race


func test_shared_tree_for_all_lanes():
	var race := _ai_race(["regular", "sharp", "rookie"], 1)
	assert_not_null(race.tree)
	for l in race.lanes:
		assert_eq(l.tree, race.tree)
		assert_eq(l.timeslip.green_time_s, race.tree.green_time_s())


func test_tree_waits_for_all_and_times_out():
	var race := MultiRace.new(_specs(2), ChristmasTree.TreeType.PRO, 2)
	var ai := AiDriver.new(AiProfile.get_profile("regular"), 2)
	var idle := RunInput.make(0.0, false)
	var t := 0.0
	while race.tree == null and t < 20.0:
		race.step([ai.input_for(race.lanes[0]), idle] as Array[RunInput], DT)
		t += DT
		if t < 9.0:
			assert_null(race.tree, "tree waits for lane 1 at %.1f s" % t)
	assert_not_null(race.tree, "armed after the timeout")
	assert_eq(race.lanes[1].disqualified_reason, "Didn't stage")
	while not race.is_finished() and t < 60.0:
		race.step([ai.input_for(race.lanes[0]), idle] as Array[RunInput], DT)
		t += DT
	var r := race.results()
	assert_eq(r[0].lane, 0)
	assert_true(r[1].dnf)


func _e(lane: int, total: float, red := false, foul := 0.0, dnf := false) -> Dictionary:
	return {"lane": lane, "total_s": total, "red_light": red, "foul_s": foul, "dnf": dnf, "reason": ""}


func test_rank_rules():
	var r := RaceRules.rank_entries([_e(0, 13.5), _e(1, 13.2), _e(2, 12.0, true, 0.05), _e(3, INF, false, 0.0, true),
		_e(4, 11.0, true, 0.01), _e(5, 13.2)])
	var order := r.map(func(x): return x.lane)
	assert_eq(order, [1, 5, 0, 4, 2, 3], "clean by time (tie → lower lane), then red by smaller foul, then DNF")
	assert_eq(r.map(func(x): return x.place), [1, 2, 3, 4, 5, 6])


func test_two_ai_lanes_deterministic():
	var a := _ai_race(["regular", "sharp"], 7).results()
	var b := _ai_race(["regular", "sharp"], 7).results()
	assert_eq(a, b)


func test_eight_lanes_run_together():
	var race := _ai_race(["rookie", "regular", "wildcard", "sharp", "hothead", "veteran", "pro", "champ"], 3)
	var r := race.results()
	assert_eq(r.size(), 8)
	var places := {}
	for e in r:
		places[e.place] = true
	assert_eq(places.size(), 8)
	var finishers := r.filter(func(x): return not x.dnf and not x.red_light)
	assert_gte(finishers.size(), 6)
	assert_true(r[0].lane in [6, 7], "one of the two best wins: %s" % [r.map(func(x): return x.lane)])
