extends GutTest

const STOCK := "res://data/cars/vortek_stinger_gt.tres"
const GARAGE := "res://src/garage/garage.tscn"


func _e(lane: int, at_line: float, breakout := 0.0, red := false, dnf := false, foul := 0.0) -> Dictionary:
	return {"lane": lane, "at_line": at_line, "breakout": breakout, "red_light": red, "dnf": dnf, "foul_s": foul,
		"total_s": at_line, "reason": "Red light" if red else ("Didn't finish" if dnf else "")}


func _lanes(r: Array) -> Array:
	return r.map(func(x): return x.lane)


func test_first_to_the_line_wins():
	assert_eq(_lanes(RaceRules.rank_dial_in_entries([_e(0, 13.5), _e(1, 13.4)])), [1, 0])


func test_breakout_loses_to_clean():
	assert_eq(_lanes(RaceRules.rank_dial_in_entries([_e(0, 13.0, 0.02), _e(1, 13.6)])), [1, 0])


func test_both_break_out_smaller_wins():
	assert_eq(_lanes(RaceRules.rank_dial_in_entries([_e(0, 13.0, 0.10), _e(1, 13.5, 0.03)])), [1, 0])


func test_red_light_below_breakout_and_dnf_last():
	var r := RaceRules.rank_dial_in_entries([_e(0, 0.0, 0.0, false, true), _e(1, 13.0, 0.0, true, false, 0.02), _e(2, 13.0, 0.5)])
	assert_eq(_lanes(r), [2, 1, 0])
	assert_eq(r[0].place, 1)


func test_bigger_dial_leaves_first():
	var specs: Array[CarSpec] = [load(STOCK), load(STOCK)]
	var dials: Array[float] = [13.0, 12.0]
	var race := MultiRace.new(specs, ChristmasTree.TreeType.PRO, 1, Timeslip.QUARTER_M, RaceRules.dial_delays(dials), dials)
	var drivers := [AiDriver.new(AiProfile.get_profile("veteran"), 1), AiDriver.new(AiProfile.get_profile("veteran"), 2)]
	var guard := 0
	while race.lanes[1].tree == null and guard < 2000:
		var inputs: Array[RunInput] = [drivers[0].input_for(race.lanes[0]), drivers[1].input_for(race.lanes[1])]
		race.step(inputs, 1.0 / 120.0)
		guard += 1
	assert_almost_eq(race.lanes[1].tree.green_time_s() - race.lanes[0].tree.green_time_s(), 1.0, 1e-6)


func test_ai_dial_close_to_its_et():
	var p := AiProfile.get_profile("veteran")
	var spec := p.build().to_spec()
	var dial := AiDriver.typical_et(p, spec, Timeslip.QUARTER_M)
	var real := AiDriver.simulate([spec] as Array[CarSpec], [p] as Array[AiProfile], 99, ChristmasTree.TreeType.PRO)
	assert_almost_eq(real.lanes[0].timeslip.et_s(), dial, 0.15)


func test_ai_only_dial_in_bracket_runs():
	var list := []
	for p in AiProfile.all().slice(0, 4):
		list.append(RaceEvent.ai_entrant(p))
	var ev := RaceEvent.bracket(list, 3)
	ev.dial_in = true
	for i in 4:
		ev.dials[i] = AiDriver.typical_et(ev.entrants[i].profile, ev.race_spec(i), ev.finish_m) + RaceRules.DIAL_MARGIN
	var guard := 0
	while not ev.is_done() and guard < 10:
		ev.report(ev.simulate_ai_only_race(ev.next_race()))
		guard += 1
	assert_true(ev.is_done())


func test_career_dial_in_event():
	Session.start_career("normal", 1)
	Session.career.conditions.wet = false
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(_p): pass
	var pred: float = g.predicted_et()
	assert_between(pred, 12.0, 14.5)
	assert_eq(g.start_dial_in(13.2), "")
	assert_eq(Session.career.money, 3900)
	assert_true(Session.event.dial_in)
	assert_eq(Session.event.dials[0], 13.2)
	assert_eq(Session.event.dials.size(), 8)
	assert_eq(Career.payout("dial_in", 1, 8), 1000)
	assert_eq(Career.payout("dial_in", 3, 8), 200)
	Session.career = null
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)
