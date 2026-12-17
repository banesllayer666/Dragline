extends GutTest
## Win and you earn, lose and you pay; bets and pink slips wherever two race; and every unit on the screen is metric.

var c: Career


func before_each():
	Session.start_career("normal", 3)
	c = Session.career
	c.money = 5000
	c.conditions = Conditions.standard()


func _night(place: int, stake := {}) -> int:
	var before := c.money
	assert_eq(c.start_night("heads_up", "mill_road", "rookie", stake), "")
	var paid := before - c.money
	var pot := RaceTerms.pot(c, "heads_up", WorldData.venue("mill_road"), "rookie") if stake.is_empty() else 0
	assert_eq(int(c.night.pot), pot)
	assert_eq(paid, RaceTerms.entry("heads_up", WorldData.venue("mill_road")) + int(stake.get("amount", 0)))
	var mid := c.money
	c.finish_night(place, 2)
	return c.money - mid


func test_the_winner_takes_the_pot_and_the_loser_pays_it():
	var v := WorldData.venue("mill_road")
	var pot := RaceTerms.pot(c, "heads_up", v, "rookie")
	assert_gte(pot, RaceTerms.POT_MIN)
	var prize := RaceTerms.prize(c, "heads_up", v, 1, "rookie")
	assert_eq(_night(2), -pot)
	assert_eq(c.last_loss, pot)
	assert_eq(_night(1), prize + pot)
	assert_eq(c.last_loss, 0)


func test_a_bet_takes_the_place_of_the_pot():
	assert_lte(_night(2, {"type": "bet", "amount": 200, "odds": 1.0}), 0)
	assert_eq(c.last_loss, 0, "the bet was paid before the race")


func test_losing_never_takes_what_you_havent_got():
	c.money = 60
	_night(2)
	assert_gte(c.money, 0)


func test_bets_and_pink_slips_on_a_strip_too():
	var p := AiProfile.get_profile("rookie")
	assert_eq(c.stake_refusal({"type": "bet", "amount": 100, "odds": 1.0}, "harlan_dragway", p, Session.build), "")
	var no := c.stake_refusal({"type": "pink"}, "harlan_dragway", p, Session.build)
	assert_false("street" in no, no)
	assert_string_contains(no, "second car")


func test_the_card_says_what_you_win_and_lose():
	var g: Node = load("res://src/garage/garage.tscn").instantiate()
	add_child_autofree(g)
	await wait_process_frames(2)
	Session.venue_id = "harlan_dragway"
	g.rival_id = "rookie"
	g.open_window("rival")
	await wait_process_frames(2)
	var texts: Array = g.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
	assert_has(texts, "if you win")
	assert_has(texts, "if you lose")
	assert_true(g.find_children("*", "Button", true, false).any(func(b): return b.text == "Race for pink slips" and b.is_visible_in_tree()))


func test_metric():
	assert_almost_eq(Units.kmh(100.0), 160.93, 0.01)
	assert_almost_eq(Units.psi(Units.bar(14.5)), 14.5, 0.0001)
	assert_eq(Units.distance(Timeslip.QUARTER_M), "402 m (1/4 mile)")
	var bad := RegEx.create_from_string("\\b(mph|MPH|psi|PSI|60'|330')\\b|% ft")
	for f in ["res://src/race/hud.gd", "res://src/race/timeslip_panel.gd", "res://src/garage/part_text.gd", "res://src/menu/glossary.gd", "res://src/race/lesson.gd", "res://src/garage/hints.gd"]:
		for l in FileAccess.get_file_as_string(f).split("\n"):
			for m in RegEx.create_from_string("\"[^\"]*\"").search_all(l):
				if " " in m.get_string() or "%" in m.get_string():
					assert_null(bad.search(m.get_string()), "%s: %s" % [f.get_file(), m.get_string()])


func test_alone_in_the_drivers_seat():
	Session.test_drive_m = Timeslip.QUARTER_M
	var was := Settings.driver_view
	Settings.driver_view = true
	var r: Node = load("res://src/race/race.tscn").instantiate()
	add_child_autofree(r)
	await wait_process_frames(3)
	assert_not_null(r.cockpit.strip, "there is something to see")
	assert_not_null(r.cockpit.cabin)
	Settings.driver_view = was
	Session.test_drive_m = 0.0
