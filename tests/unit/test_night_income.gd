extends GutTest
## What one night at the meet brings with 1, 2 or 3 events: going back to the meet is worth a little more, never a farm.
## Money, reputation, sponsor wins and ladder places per night, every event won; and the simulated player (Campaign) who
## goes back to the meet.

const STRIP := "harlan_dragway"
const STREET := "mill_road"
const SPONSOR := "Night Owl Energy"


func before_each():
	Session.start_career("normal", 11)
	Session.career.money = 20000
	Session.career.conditions.wet = false
	Session.career.reputation = 5
	Session.career.sign_sponsor(SPONSOR)


func after_each():
	Session.career = null
	Session.reset_to_stock()


## Races `kinds` in one night, all won, going back to the meet after each. "bracket", "callout" (the next above you on the
## ladder) or "street" (somebody already beaten, on the street). What it brought, and how far it got.
func _night(kinds: Array) -> Dictionary:
	var c := Session.career
	var money := c.money
	var rep := c.reputation
	var rank := c.world.rank_of_player("harlan")
	var raced := 0
	var refused := ""
	var street_rivals: Array = AiProfile.for_region("harlan").map(func(p): return p.id)
	for kind in kinds:
		var err := ""
		match kind:
			"bracket":
				err = c.start_night("bracket", STRIP)
				if err == "":
					c.finish_night(1, 8, 3, false, "", [SPONSOR], true)
			"callout":
				var target: String = c.world.targets_at(STRIP)[0]
				err = c.start_night("heads_up", STRIP, target)
				if err == "":
					c.finish_night(1, 2, 2, false, "", [SPONSOR], true)
			"street":
				var id: String = street_rivals[raced]
				c.world.beat(id)
				c.world.heat.clear()  # no police tonight
				err = c.start_night("heads_up", STREET, id)
				if err == "":
					c.finish_night(1, 2, 1, false, "", [SPONSOR], true)
		if err != "":
			refused = err
			break
		raced += 1
	var out := {"money": c.money - money, "rep": c.reputation - rep, "climb": rank - c.world.rank_of_player("harlan"), "raced": raced, "refused": refused,
		"sponsor_wins": int(c.deal(SPONSOR).get("wins", 0))}
	gut.p("%s -> %s" % [str(kinds), str(out)])
	return out


func test_report():
	for kinds in [["bracket"], ["bracket", "bracket"], ["bracket", "callout"], ["bracket", "callout", "callout"], ["bracket", "street", "street"],
			["callout"], ["callout", "callout"], ["callout", "callout", "callout"], ["street"], ["street", "street"], ["street", "street", "street"]]:
		before_each()
		_night(kinds)
	assert_true(true)


func test_one_bracket_a_night():
	var one := _night(["bracket", "bracket"])
	assert_eq(one.raced, 1)
	assert_eq(one.refused, Career.ONE_BRACKET)
	for kind in ["wide", "dial_in"]:
		assert_eq(Session.career.start_night(kind, STRIP), Career.ONE_BRACKET, kind)
	assert_eq(Session.career.start_night("heads_up", STRIP, Session.career.world.targets_at(STRIP)[0]), "", "one against one is still on")


func test_the_night_pays_a_little_more_never_double():
	var nights := []
	for kinds in [["bracket"], ["bracket", "callout"], ["bracket", "callout", "callout"]]:
		before_each()
		nights.append(_night(kinds))
	assert_eq(nights[2].raced, 3)
	assert_lt(nights[1].money, nights[0].money * 1.4, "two events: under 1.4 x one")
	assert_lt(nights[2].money, nights[0].money * 1.6, "three events: under 1.6 x one (it was 2.1 x)")
	assert_lt(nights[2].rep, nights[0].rep * 1.4, "reputation too (it was 3 x)")
	assert_lte(nights[2].sponsor_wins, nights[0].sponsor_wins + 2, "and the sponsor's wins")
	assert_eq(nights[2].climb, nights[0].climb, "one move up the ladder a night")


func test_one_move_up_the_ladder_a_night():
	var two := _night(["callout", "callout"])
	before_each()
	var one := _night(["callout"])
	assert_gt(one.climb, 0)
	assert_eq(two.climb, one.climb, "the second call-out is paid, but doesn't climb")
	assert_true(Session.career.climbed_tonight)
	Session.career.end_day()
	assert_false(Session.career.climbed_tonight, "tomorrow you can climb again")
	assert_false(Session.career.bracket_tonight)


func test_later_events_pay_less_pot_included():
	var c := Session.career
	var v := WorldData.venue(STRIP)
	var target: String = c.world.targets_at(STRIP)[0]
	var full_prize := RaceTerms.prize(c, "heads_up", v, 1, target)
	var full_pot := RaceTerms.pot(c, "heads_up", v, target)
	_night(["bracket"])
	assert_almost_eq(c.later_pay(), Career.LATER_PAY[1], 0.001)
	assert_eq(RaceTerms.prize(c, "heads_up", v, 1, target), roundi(full_prize * Career.LATER_PAY[1]), "the cards say the lower prize")
	assert_lt(RaceTerms.pot(c, "heads_up", v, target), full_pot, "and the pot is smaller")
	assert_eq(c.start_night("heads_up", STRIP, target), "")
	assert_eq(int(c.night.pot), RaceTerms.pot(c, "heads_up", v, target))
	var before := c.money
	var pay := c.finish_night(1, 2, 2, false, "", [], true)
	assert_eq(c.money - before, pay, "paid what the card said, pot included")
	assert_lt(pay, full_prize + full_pot)


func test_saved_and_cleaned():
	var c := Session.career
	c.bracket_tonight = true
	c.climbed_tonight = true
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_true(back.bracket_tonight)
	assert_true(back.climbed_tonight)
	var d := c.to_dict()
	d.erase("bracket_tonight")
	d["climbed_tonight"] = "yes"
	back = Career.from_dict(d)
	assert_false(back.bracket_tonight, "an old save had none")
	assert_false(back.climbed_tonight)


func test_the_meet_says_what_is_left():
	var c := Session.career
	assert_string_contains(c.night_note(), "Up to 3 events tonight")
	assert_string_contains(c.night_note(), "05:30")
	_night(["bracket"])
	assert_string_contains(c.night_note(), "Event 2 of 3 tonight: prizes 40 %")
	assert_string_contains(c.night_note(), "No more brackets tonight")
	assert_string_contains(c.night_note(), "You moved up the ladder tonight")
	c.races_tonight = Career.NIGHT_EVENTS
	assert_string_contains(c.night_note(), "That was 3 events")


func test_why_the_night_ends():
	var c := Session.career
	c.night = {"kind": "heads_up", "stake": {"type": "pink"}}
	assert_eq(c.night_end_why(), "A race for a stake ends the night")
	c.night = {"kind": "main_event"}
	assert_eq(c.night_end_why(), "This event ends the night")
	c.night = {"kind": "heads_up"}
	assert_eq(c.night_end_why(), "", "it can go on")
	c.races_tonight = 2
	assert_string_contains(c.night_end_why(), "That was 3 events")
	c.races_tonight = 1
	c.midnight = true
	c.night_min = Career.NIGHT_END_MIN - Career.EVENT_MIN - 10
	assert_string_contains(c.night_end_why(), "the meet breaks up at 05:30")
	c.night = {}


func test_the_result_says_the_lower_prize():
	var c := Session.career
	_night(["bracket"])
	var target: String = c.world.targets_at(STRIP)[0]
	assert_eq(c.start_night("heads_up", STRIP, target), "")
	Session.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile(target)), 1)
	Session.event.report([0, 1])
	Session.settle_career_night(true)
	Session.event = null
	assert_string_contains(Session.last_night_message, "Race over (heads-up): won ")
	assert_string_contains(Session.last_night_message, "(40 %: second race tonight)")
	assert_string_contains(Session.last_night_message, "No new place on the ladder: one a night")


func test_the_simulated_player_goes_back_to_the_meet():
	var res := {}
	for n in [1, 3]:
		var sum := {"prizes": 0, "rep": 0, "events": 0, "nights": 0, "money": 0}
		for seed in [5, 6, 7]:
			var p := Campaign.new("decent", "normal", seed)
			p.events = n
			p.run(8)
			sum.prizes += int(p.books.get("prizes on the ladder", 0)) + int(p.books.get("prizes on the street", 0)) + int(p.books.get("entries", 0))
			sum.rep += p.c.reputation
			sum.events += p.events_raced
			sum.nights += p.nights_raced
			sum.money += p.c.money
		res[n] = sum
		gut.p("%d event(s) a night, 3 careers of 8 days: %s" % [n, str(sum)])
	assert_eq(res[1].events, res[1].nights, "one a night")
	assert_gt(res[3].events, res[3].nights, "back to the meet for more")
	assert_lt(res[3].prizes, res[1].prizes * 1.6, "three events a night: prizes less entries not a farm")
	assert_lt(res[3].rep, res[1].rep * 1.5, "nor reputation")
