extends GutTest
## The money of 0.19: a bracket that pays less to who wins it every night, bets priced by tenths, losing that is felt, a bank
## that lends by reputation, first wins that pay best, and rewards that grow with the region. Careers from before keep their terms.

var c: Career


func before_each():
	Session.start_career("normal", 7)
	c = Session.career
	c.money = 5000
	c.conditions = Conditions.standard()


func after_each():
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _bracket_won() -> int:
	assert_eq(c.start_night("bracket", "harlan_dragway"), "")
	var mid := c.money
	c.finish_night(1, 8, 3)
	return c.money - mid


func test_the_nightly_bracket_pays_less_to_who_wins_it_every_night():
	var v := WorldData.venue("harlan_dragway")
	var full := RaceTerms.prize(c, "bracket", v)
	assert_eq(_bracket_won(), full)
	assert_eq(RaceTerms.prize(c, "bracket", v), roundi(full * 0.8), "the card says it")
	assert_eq(_bracket_won(), roundi(full * 0.8), "and it pays what the card said")
	for i in 3:
		_bracket_won()
	assert_eq(RaceTerms.prize(c, "bracket", v), roundi(full * Career.BRACKET_FLOOR), "never under the floor")
	for i in Career.BRACKET_DAYS:
		c.end_day()
	assert_eq(RaceTerms.prize(c, "bracket", v), full, "a week later it is forgotten")
	assert_eq(RaceTerms.prize(c, "main_event", v), Career.payout("main_event", 1, 8), "the main event is another thing")
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.bracket_wins, c.bracket_wins)


func test_bets_are_priced_by_tenths():
	assert_lt(Career.bet_odds(11.9, 12.0), 0.3, "a tenth quicker pays little")
	assert_gt(Career.bet_odds(12.1, 12.0), 2.5, "a tenth slower pays a lot")
	var rookie := AiProfile.get_profile("rookie")
	c.tools.append("bay_3")
	c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_kite")), Livery.new()))
	var quicker := Career.bet_odds(11.9, 12.0)
	assert_string_contains(c.stake_refusal({"type": "pink"}, "mill_road", rookie, Session.build, quicker), "quicker", "nobody risks a car a tenth down")
	assert_eq(c.stake_refusal({"type": "pink"}, "mill_road", rookie, Session.build, Career.bet_odds(12.0, 12.0)), "")


func test_losing_is_felt_but_never_takes_more_than_half():
	var v := WorldData.venue("harlan_dragway")
	assert_almost_eq(float(RaceTerms.pot(c, "heads_up", v)), RaceTerms.prize(c, "heads_up", v) * 0.3, 10.0)
	assert_eq(RaceTerms.entry("bracket", v), 300)
	var hard := Career.create("hardcore", 1)
	assert_almost_eq(float(RaceTerms.pot(hard, "heads_up", v)), RaceTerms.prize(hard, "heads_up", v) * 0.45, 10.0)
	var p := AiProfile.get_profile("champ")
	c.money = 1500
	assert_string_contains(c.stake_refusal({"type": "bet", "amount": 1000, "odds": 1.0}, "harlan_dragway", p, Session.build), "Keep half")
	assert_eq(c.stake_refusal({"type": "bet", "amount": 500, "odds": 1.0}, "harlan_dragway", p, Session.build), "")


func test_the_bank_lends_by_reputation():
	assert_eq(c.loan_limit(), Career.CREDIT_BASE)
	assert_eq(c.borrow(1500), "")
	assert_string_contains(c.borrow(500), "lends you")
	c.reputation = 20
	assert_eq(c.loan_limit(), 3500)
	assert_eq(c.borrow(2000), "")
	c.reputation = 100
	assert_eq(c.loan_limit(), 8000, "never more than the most it lends")
	assert_eq(c.loan_interest(10000), 500, "5 % a week")


func test_above_the_limit_the_bank_takes_a_share_of_prizes():
	c.loan = 3000
	c.reputation = 0
	assert_eq(c.start_night("heads_up", "harlan_dragway", "rookie"), "")
	var prize := RaceTerms.prize(c, "heads_up", WorldData.venue("harlan_dragway"), 1, "rookie") + int(c.night.pot)
	c.finish_night(1, 2, 2)
	assert_eq(c.last_bank, roundi(prize * Career.BANK_SHARE))
	assert_eq(c.loan, 3000 - c.last_bank)


func test_an_old_career_keeps_its_loan_on_the_old_terms():
	var d := c.to_dict()
	d.erase("old_loan")
	d.loan = 7500
	var old := Career.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_eq(old.old_loan, 7500)
	assert_eq(old.loan_interest(), 150, "2 % a week as agreed")
	assert_string_contains(old.borrow(500), "lends you", "only not extended")
	assert_eq(old.bank_share(1000), 0, "nothing is taken from its prizes")
	old.money = 10000
	assert_eq(old.repay(2500), "")
	assert_eq(old.old_loan, 5000)
	assert_eq(old.loan_interest(), 100)


func test_a_friendly_run_pays_the_first_win_only_once():
	var v := WorldData.venue("harlan_dragway")
	assert_eq(RaceTerms.prize(c, "friendly", v, 1, "champ"), Career.CALLOUT_PRIZE)
	c.world.beat("champ")
	assert_eq(RaceTerms.prize(c, "friendly", v, 1, "champ"), Career.FRIENDLY_PRIZE)


func test_rewards_grow_with_the_region():
	var p := AiProfile.get_profile("champ")
	assert_eq(RaceTerms.bet_limit(p), 2000)
	assert_eq(RaceTerms.bet_limit(p, 3.5), 7000)
	c.world.unlocked.append("minato")
	c.world.region = "minato"
	assert_eq(GrudgeNight.sums(c), [200, 500, 1000, 2000, 4000])
	Challenges.enabled = true
	c.challenges.clear()
	Challenges.morning(c)
	Challenges.enabled = false
	var ch: Dictionary = c.challenges[0]
	assert_eq(float(ch.x), 2.0)
	assert_eq(Challenges.money_of(ch), roundi(int(Challenges.ALL[ch.id].money) * 2.0 / 50.0) * 50)
	var old := Challenges.clean([{"id": "busy_hands", "n": 0, "due": 9}])
	assert_eq(Challenges.goal(old[0]), 600, "a dare from before stays as it was")
	assert_eq(Challenges.text_of(old[0]), "Earn $600 from customers")


func test_reputation_comes_slower():
	c.team_result(2, true, false)
	assert_eq(c.reputation, 4, "a call-out won")
	c.team_result(3, true, false, true)
	assert_eq(c.reputation, 11, "a bracket won")
