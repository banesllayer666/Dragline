extends GutTest

const IDS := ["rookie", "regular", "wildcard", "sharp", "hothead", "veteran", "pro", "champ"]


func _ai(i: int) -> Dictionary:
	return RaceEvent.ai_entrant(AiProfile.get_profile(IDS[i % IDS.size()]))


func _human() -> Dictionary:
	return RaceEvent.human_entrant("You", CarBuild.stock(load("res://data/cars/models/vortek_stinger_gt.tres")))


func _ai_field(n: int) -> Array:
	var out := []
	for i in n:
		out.append(_ai(i))
	return out


func test_bracket_sizes_2_to_8():
	for n in range(2, 9):
		var ev := RaceEvent.bracket(_ai_field(n), 4)
		var races := 0
		var guard := 0
		while not ev.is_done() and guard < 20:
			var r := ev.next_race()
			assert_eq(r.entrants.size(), 2, "n=%d: a real race has two cars" % n)
			ev.report(ev.simulate_ai_only_race(r))
			races += 1
			guard += 1
		assert_eq(races, n - 1, "n=%d races" % n)
		assert_between(ev.champion(), 0, n - 1)


func test_bracket_round_labels():
	var ev := RaceEvent.bracket(_ai_field(8), 1)
	assert_eq(ev.next_race().label, "Quarter-final")
	for i in 4:
		ev.report(ev.simulate_ai_only_race(ev.next_race()))
	assert_eq(ev.next_race().label, "Semi-final")
	for i in 2:
		ev.report(ev.simulate_ai_only_race(ev.next_race()))
	assert_eq(ev.next_race().label, "Final")


func test_bracket_ai_only_is_deterministic():
	var a := RaceEvent.bracket(_ai_field(8), 9)
	var b := RaceEvent.bracket(_ai_field(8), 9)
	assert_eq(a.pending_human_race(), {})
	assert_eq(b.pending_human_race(), {})
	assert_true(a.is_done())
	assert_eq(a.champion(), b.champion())
	assert_eq(a.standings(), b.standings())


func test_human_eliminated_event_still_finishes():
	var field := [_human()] + _ai_field(7)
	var ev := RaceEvent.bracket(field, 2)
	var r := ev.pending_human_race()
	assert_true(r.entrants.has(0))
	var other: int = r.entrants[1] if r.entrants[0] == 0 else r.entrants[0]
	ev.report([other, 0])
	assert_eq(ev.pending_human_race(), {})
	assert_true(ev.is_done())
	assert_ne(ev.champion(), 0)


func test_human_who_keeps_winning_races_every_round():
	var ev := RaceEvent.bracket([_human()] + _ai_field(7), 3)
	var human_races := 0
	var r := ev.pending_human_race()
	while not r.is_empty():
		human_races += 1
		var other: int = r.entrants[1] if r.entrants[0] == 0 else r.entrants[0]
		ev.report([0, other])
		r = ev.pending_human_race()
	assert_eq(human_races, 3)
	assert_eq(ev.champion(), 0)


func test_wide_event_single_race_of_all():
	var ev := RaceEvent.wide([_human()] + _ai_field(7), 5)
	var r := ev.pending_human_race()
	assert_eq(r.entrants.size(), 8)
	assert_eq(r.label, "Street race")
	ev.report([3, 0, 1, 2, 4, 5, 6, 7])
	assert_true(ev.is_done())
	assert_eq(ev.champion(), 3)
	assert_eq(ev.standings()[0], "1. %s" % ev.entrants[3].name)


func test_heads_up_event():
	var ev := RaceEvent.heads_up(_human(), _ai(3), 1)
	assert_eq(ev.format, "heads_up")
	var r := ev.pending_human_race()
	assert_eq(r.entrants, [0, 1])
	ev.report([1, 0])
	assert_true(ev.is_done())
	assert_eq(ev.champion(), 1)


func test_entrant_counts_enforced():
	assert_null(RaceEvent.bracket(_ai_field(1), 1))
	assert_null(RaceEvent.bracket(_ai_field(9), 1))
	assert_null(RaceEvent.wide(_ai_field(9), 1))
