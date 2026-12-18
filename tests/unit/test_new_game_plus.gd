extends GutTest
## New Game+, the agreed balance changes, and a whole career played by a program.

var g: Node


func after_each():
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.place = "garage"
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.livery = Livery.new()
	Session.reset_to_stock()
	Legend._finish()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _won() -> Career:
	Session.start_career("normal", 5)
	var c := Session.career
	c.money = 90000
	c.tools.append("lift")
	c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new()))
	Session.build.install(PartCatalog.get_part("et_slick"))
	c.world.won = true
	return c


func test_it_takes_the_finals():
	Session.start_career("normal", 5)
	assert_string_contains(Session.start_new_game_plus(), "Grand Finals")


func test_what_stays_and_what_goes():
	_won()
	assert_eq(Session.start_new_game_plus(3), "")
	var c := Session.career
	assert_eq([c.difficulty, c.round_no, c.money, c.day], ["legend", 1, Legend.MONEY, 1])
	assert_eq(Session.build.parts.tyres.id, "et_slick", "your car as it is")
	assert_true(c.has_tool("lift"))
	assert_eq([c.cars.size(), c.inventory.size()], [0, 0])
	assert_eq(c.world.rank_of_player("harlan"), 9)
	assert_eq(c.world.unlocked, ["harlan"] as Array[String])
	assert_false(c.world.won)
	assert_eq(c.mode_name(), "New Game+")
	assert_true(Session.load_career())
	assert_eq([Session.career.difficulty, Session.career.round_no], ["legend", 1])
	Session.career.world.won = true
	Session.start_new_game_plus(4)
	assert_eq(Session.career.mode_name(), "New Game+ 2")


func test_they_leave_you_less_the_higher_they_stand():
	var last := 1.0
	for r in ["harlan", "sundown", "minato", "alpenfeld"]:
		var list := AiProfile.for_region(r)
		assert_lt(Legend.margin(list[-1], r), Legend.margin(list[0], r), r)
		assert_lt(Legend.margin(list[0], r), last, r)
		last = Legend.margin(list[0], r)
	var top: AiProfile = AiProfile.for_region("alpenfeld")[-1]
	assert_lte(Legend.margin(top, "finals"), 0.05, "the finals want a pass within five hundredths of perfect")
	assert_lt(Legend.margin(top, "harlan", 2), Legend.margin(top, "harlan", 1))
	assert_gte(Legend.margin(top, "finals", 9), Legend.LEAST)


func test_their_cars_match_yours_whatever_you_drive():
	for id in ["corvara_gelato", "corvara_zenit"]:
		var b := CarBuild.stock(CarCatalog.get_model(id))
		var cond := Conditions.standard()
		var p := AiProfile.get_profile("champ")
		var best := Legend.best(b, cond, Timeslip.EIGHTH_M)
		var r := Legend.entrant(p, "harlan", 1, b, cond, Timeslip.EIGHTH_M)
		var theirs := Tuner.steady_et(r.build.to_spec(), Timeslip.EIGHTH_M, best.nos_from)
		assert_almost_eq(theirs + r.profile.reaction_mean_s, float(best.et) + Legend.margin(p, "harlan", 1) + Legend.HUMAN_FLOOR_S, 0.012, id)
		assert_lte(float(best.et), Tuner.steady_et(b.to_spec(), Timeslip.EIGHTH_M, 1) + 0.001, "the best tune is at least as good as the factory's")


func test_the_meet_and_the_race_use_matched_cars():
	_won()
	Session.start_new_game_plus(3)
	Session.career.conditions = Conditions.standard()
	g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	g.go_to("meet")
	g.select_venue("mill_road")
	assert_eq(g.challenge("rookie"), "")
	var them: Dictionary = Session.event.entrants[1]
	assert_eq(them.build.model.id, Session.build.model.id)
	assert_ne(them.build.power_tweak, 1.0)
	assert_string_contains(g.next_step(), "matches your car")


func test_agreed_changes():
	_won()
	var c := Session.career
	c.conditions = Conditions.standard()
	var v := WorldData.venue("harlan_dragway")
	assert_eq(RaceTerms.prize(c, "heads_up", v), 800)
	assert_eq(RaceTerms.prize(c, "heads_up", WorldData.venue("mill_road")), Career.STREET_PRIZE)
	c.tools.append("bay_3")
	c.tools.append("bay_4")
	var rookie := AiProfile.get_profile("rookie")
	assert_string_contains(c.stake_refusal({"type": "pink"}, "mill_road", rookie, Session.build, 0.6), "quicker")
	assert_eq(c.stake_refusal({"type": "pink"}, "mill_road", rookie, Session.build, 0.95), "")


func test_a_whole_career_from_day_one_to_number_one():
	var p := Campaign.new("decent", "normal", 2)
	p.run(140)
	gut.p("number one on day %d, longest wait %d days, %s" % [p.c.day, p.longest_wait(), p.books])
	assert_true(p.c.world.won, "a decent player gets there")
	assert_between(p.c.day, 45, 140)  # a decent player lets go 0.30 s after green since 0.20.1 (was 0.24): seeds 1-4 take 91-132 days
	assert_lte(p.longest_wait(), 30, "and is never stuck for long")
	var total := 0
	for k in p.books:
		total += maxi(0, int(p.books[k]))
	for k in p.books:
		assert_lt(float(p.books[k]), total * 0.65, "%s isn't the only way to earn" % k)
