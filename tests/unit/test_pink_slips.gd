extends GutTest
## Street races for a side bet or for the cars themselves.

var rival: AiProfile


func before_each():
	_career("normal")


func _career(difficulty: String) -> void:
	Session.start_career(difficulty, 3)
	Session.career.money = 10000
	rival = AiProfile.for_region("harlan")[0]


func after_each():
	Session.career = null
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _second_car() -> void:
	Session.career.tools.append("bay_3")
	Session.career.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new()))


## Enters tonight's street race with `stake` and ends it with you first or not (0 = left early).
func _race(stake: Dictionary, won: bool, finished := true) -> void:
	Session.career.world.heat.clear()
	assert_eq(Session.career.start_night("heads_up", "mill_road", rival.id, stake), "")
	var ev := RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(rival), 1)
	if finished:
		ev.report([0, 1] if won else [1, 0])
	Session.event = ev if finished else null
	Session.settle_career_night()


func test_odds_follow_the_cars():
	assert_eq(Career.bet_odds(12.0, 12.0), 0.9, "between equal cars a little under even money")
	assert_eq(Career.bet_odds(12.1, 12.0), 3.0, "a tenth slower: three times the money")
	assert_eq(Career.bet_odds(12.05, 12.0), 1.75)
	assert_eq(Career.bet_odds(11.95, 12.0), 0.45)
	assert_eq(Career.bet_odds(11.9, 12.0), 0.25, "a tenth quicker: a quarter")
	assert_eq(Career.bet_odds(11.8, 12.0), 0.1, "two tenths: hardly worth it")
	assert_eq(Career.bet_odds(15.0, 12.0), 3.0)


func test_won_bet_pays_stake_and_odds():
	var m := Session.career.money
	_race({"type": "bet", "amount": 1000, "odds": 1.5}, true)
	assert_eq(Session.career.money, m - 50 - 1000 + Career.CALLOUT_PRIZE + 2500)


func test_lost_or_abandoned_bet_is_gone():
	var m := Session.career.money
	_race({"type": "bet", "amount": 1000, "odds": 1.5}, false)
	assert_eq(Session.career.money, m - 1050)
	_race({"type": "bet", "amount": 1000, "odds": 1.5}, true, false)
	assert_eq(Session.career.money, m - 2100)


func test_bet_needs_the_money():
	Session.career.money = 1000
	assert_ne(Session.career.start_night("heads_up", "mill_road", rival.id, {"type": "bet", "amount": 1000, "odds": 1.0}), "")
	assert_eq(Session.career.money, 1000)
	assert_true(Session.career.night.is_empty())


func test_police_raid_takes_no_stake():
	_second_car()
	for i in 200:
		Session.career.world.heat["mill_road"] = 100.0
		var m := Session.career.money
		var r := Session.career.start_night("heads_up", "mill_road", rival.id, {"type": "bet", "amount": 500, "odds": 1.0})
		if r == Career.RAIDED:
			assert_eq(Session.career.money, m - 50)
			assert_false(Session.career.night.has("stake"))
			return
		Session.career.night = {}
		Session.career.money = 10000
	fail_test("no raid in 200 nights")


func test_winning_pinks_brings_their_car_home():
	_second_car()
	_race({"type": "pink"}, true)
	var c := Session.career
	assert_eq(c.cars.size(), 2)
	var b := CarSave.parse(c.cars[1])
	for pid in rival.parts:
		assert_eq(b.parts[PartCatalog.get_part(pid).slot].id, pid)
	assert_eq(c.cars[1].livery, rival.look().to_dict())
	assert_string_contains(Session.last_night_message, "is yours")
	assert_eq(Session.build.model.id, "vortek_stinger_gt")
	assert_string_contains(c.stake_refusal({"type": "pink"}, "mill_road", rival, Session.build), "free garage place")
	c.tools.append("bay_4")
	assert_string_contains(c.stake_refusal({"type": "pink"}, "mill_road", rival, Session.build), "before day")
	c.day += Career.PINK_WAIT_DAYS
	assert_eq(c.stake_refusal({"type": "pink"}, "mill_road", rival, Session.build), "")


func test_losing_pinks_hands_over_the_car_you_drove():
	_second_car()
	_race({"type": "pink"}, false)
	assert_eq(Session.build.model.id, "kanzai_shiro")
	assert_eq(Session.career.cars.size(), 0)
	assert_false(Session.career.over)
	Session.settle_career_night()
	assert_eq(Session.build.model.id, "kanzai_shiro", "settled only once")


func test_closing_the_game_mid_race_loses_the_car():
	_second_car()
	assert_eq(Session.career.start_night("heads_up", "mill_road", rival.id, {"type": "pink"}), "")
	Session.save_build()
	Session.event = null
	assert_true(Session.load_career())
	Session.settle_career_night()
	assert_eq(Session.build.model.id, "kanzai_shiro")
	assert_eq(Session.career.cars.size(), 0)


func test_normal_needs_a_second_car_hardcore_can_lose_everything():
	assert_string_contains(Session.career.stake_refusal({"type": "pink"}, "mill_road", rival, Session.build), "second car")
	_career("hardcore")
	assert_eq(Session.career.stake_refusal({"type": "pink"}, "mill_road", rival, Session.build), "")
	_race({"type": "pink"}, false)
	assert_true(Session.career.over)


func test_refusals():
	_second_car()
	var c := Session.career
	assert_ne(c.stake_refusal({"type": "bet", "amount": 500}, "harlan_dragway", rival, Session.build), "", "not at the strip")
	assert_ne(c.stake_refusal({"type": "bet", "amount": 5}, "mill_road", rival, Session.build), "")
	assert_ne(c.stake_refusal({"type": "bet", "amount": 5000}, "mill_road", rival, Session.build), "")
	for slot in Session.build.parts:
		Session.build.wear[slot] = 100.0
	var rich := AiProfile.for_region("alpenfeld")[-1]
	assert_string_contains(c.stake_refusal({"type": "pink"}, "mill_road", rich, Session.build), "worth enough")
