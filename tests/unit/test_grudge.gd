extends GutTest
## Grudge night: when and where, what people say, the talk, the race without clocks, and the money.

const RACE := "res://src/race/race.tscn"
const GARAGE := "res://src/garage/garage.tscn"
const DT := 1.0 / 120.0

var c: Career
var rival: AiProfile


func before_each():
	_career(3)


func after_each():
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.last_night_message = ""
	Session.last_log = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _career(seed: int, day := 4) -> void:
	Session.start_career("normal", seed)
	c = Session.career
	c.day = day
	c.money = 20000
	rival = AiProfile.get_profile("regular")


func _usual(p := rival) -> Dictionary:
	return RaceEvent.ai_entrant(p)


func _history(won: int, lost: int, kind := "heads_up", venue := "mill_road") -> void:
	for i in won + lost:
		c.records.add_race({"day": c.day - 1 - i, "venue": venue, "kind": kind, "rival": "", "won": i < won, "place": 1, "of": 2, "et": -1.0, "rt": -1.0, "mph": -1.0, "finish": 201.168,
			"car": Session.build.model.id, "pay": 0})


## A talk that ended like this, without talking.
func _deal(start := 0, sum := 500, pink := false) -> void:
	var t := GrudgeNight.talk(c, rival.id)
	t.merge({"n": 1, "state": "deal", "sum": sum, "pink": pink, "start": start, "car": GrudgeNight.car_key(Session.build)}, true)


func _event(start := 0) -> RaceEvent:
	_deal(start)
	return GrudgeNight.event(c, RaceEvent.human_entrant("You", Session.build), GrudgeNight.entrant(c, rival, _usual()), 5)


## The same with the night begun, as from the garage.
func _go(start := 0) -> RaceEvent:
	c.day = 4
	c.bet_wait.clear()
	c.world.heat.clear()
	_deal(start)
	assert_eq(GrudgeNight.start_night(c, rival, Session.build), "")
	return _event(start)


func _bot(run: DragRun, hold_s := 0.25) -> RunInput:
	if run.phase == DragRun.Phase.STAGING:
		return RunInput.make(1.0, false)
	if run.phase < DragRun.Phase.RUNNING:
		return RunInput.make(1.0, run.tree == null or run.time_s < run.tree.green_time_s() + hold_s)
	var car := run.car
	return RunInput.make(1.0, false, car.engine_rpm >= car.spec.shift_light_rpm and not car.is_shifting and car.gear < car.spec.gear_count())


func _race_scene(ev: RaceEvent, bot := Callable()) -> Node:
	Session.event = ev
	var s: Node = load(RACE).instantiate()
	s.human_input_override = bot if bot.is_valid() else _bot
	s.scene_changer = func(_p): pass
	add_child_autofree(s)
	s.set_physics_process(false)
	return s


func _drive(s: Node) -> void:
	var n := 0
	while not s._results_shown and n < 120 * 90:
		s._physics_process(DT)
		n += 1
	assert_true(s._results_shown)


func _garage() -> Node:
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(_p): pass
	return g


# --- when and where -----------------------------------------------------------------------

func test_every_thursday_on_a_street():
	for d in range(1, 30):
		c.day = d
		assert_eq(GrudgeNight.is_tonight(c), c.weekday() == "Thu", "day %d" % d)
		assert_false(GrudgeNight.spot(c).legal)
	var spots := {}
	for w in 5:
		c.day = 4 + 7 * w
		spots[GrudgeNight.spot(c).id] = true
	assert_gt(spots.size(), 2, "another street every week")
	WorldState.all_open = false
	assert_null(GrudgeNight.spot(c), "no street is open on the first days")
	assert_false(GrudgeNight.is_tonight(c))
	WorldState.all_open = true


func test_who_works_for_you_is_not_there():
	var n := GrudgeNight.crowd(c).size()
	c.contracts.append({"id": GrudgeNight.crowd(c)[0], "loyalty": 60})
	assert_eq(GrudgeNight.crowd(c).size(), n - 1)


# --- what people say ------------------------------------------------------------------------

func test_two_rumours_in_three_are_true():
	var right := 0
	var all := 0
	for day in range(4, 4 + 7 * 60, 7):
		c.day = day
		for p in AiProfile.for_region("harlan"):
			for said in GrudgeNight.rumours(c, p.id):
				all += 1
				right += int(said["true"])
	assert_between(right / float(all), 0.62, 0.72)


func test_the_same_all_night_and_no_numbers():
	for p in AiProfile.for_region("harlan"):
		var a := GrudgeNight.rumours(c, p.id)
		assert_eq(a, GrudgeNight.rumours(c, p.id))
		assert_eq(GrudgeNight.truth(c, p.id), GrudgeNight.truth(c, p.id))
		assert_eq(a.size(), 3)
		for said in a:
			for digit in "0123456789":
				assert_false(said.text.contains(digit), said.text)


func test_what_is_true_is_in_the_car_and_the_driver():
	var strong := 0
	for day in range(4, 4 + 7 * 20, 7):
		c.day = day
		var t := GrudgeNight.truth(c, rival.id)
		var e := GrudgeNight.entrant(c, rival, _usual())
		assert_almost_eq(e.build.power_tweak, rival.tweak * GrudgeNight.FORMS[t.form], 1e-6)
		assert_almost_eq(e.profile.reaction_mean_s, rival.reaction_mean_s + (GrudgeNight.TIRED_S if t.tired else 0.0), 1e-6)
		strong += int(t.form == 2)
	assert_between(strong, 2, 14)
	assert_eq(AiProfile.get_profile("regular").reaction_mean_s, rival.reaction_mean_s, "the driver of other nights stays as they are")


# --- the talk -------------------------------------------------------------------------------------

func test_what_your_car_won_makes_the_terms_worse():
	# A car that is far quicker than it was in the factory.
	for id in ["race_cam", "ported_heads", "drag_radial", "t61_turbo", "high_flow_fuel"]:
		Session.build.install(PartCatalog.get_part(id))
	var plain := GrudgeNight.gap(c, rival, Session.build, _usual())
	_history(4, 0)
	var known := GrudgeNight.gap(c, rival, Session.build, _usual())
	c.records.races.clear()
	_history(0, 3)
	var hidden := GrudgeNight.gap(c, rival, Session.build, _usual())
	assert_lt(known.seen, plain.seen)
	assert_lt(plain.seen, hidden.seen)
	assert_eq(known["true"], hidden["true"])
	assert_gt(GrudgeNight.sure(hidden, 0), GrudgeNight.sure(known, 0))
	c.records.races.clear()
	_history(5, 0, "test")
	assert_eq(GrudgeNight.credit(c, Session.build), GrudgeNight.SEEN_UNKNOWN, "nobody saw the test runs")
	c.records.races.clear()
	_history(3, 0, "heads_up", "dry_lake")
	assert_eq(GrudgeNight.credit(c, Session.build), GrudgeNight.SEEN_UNKNOWN, "that was in another region")
	_history(1, 0, GrudgeNight.KIND)
	assert_almost_eq(GrudgeNight.credit(c, Session.build), GrudgeNight.SEEN_UNKNOWN + (1 + GrudgeNight.BIG) * GrudgeNight.SEEN_PER_NIGHT, 1e-6, "a grudge is talked about more")
	assert_lte(hidden.seen - hidden["true"], GrudgeNight.HIDDEN_S, "but nobody hides a rocket")


func test_a_start_is_worth_more_the_further():
	for i in range(-GrudgeNight.STEPS, GrudgeNight.STEPS):
		assert_lt(GrudgeNight.worth_s(i, 36.0), GrudgeNight.worth_s(i + 1, 36.0), GrudgeNight.start_text(i))
	assert_eq(GrudgeNight.metres(-3), -20)
	assert_eq(GrudgeNight.start_text(-3), "They start 20 m ahead")
	assert_eq(GrudgeNight.start_text(2), "You leave first")


func test_three_offers_and_then_no_for_the_night():
	c.world.ladders.harlan = WorldState.default_ladder("harlan")
	var states := []
	for i in 3:  # nobody gives a stranger 40 metres
		states.append(GrudgeNight.offer(c, rival, Session.build, _usual(), 250, false, 4).state)
	assert_eq(states, ["more", "more", "no"])
	assert_eq(GrudgeNight.offers_left(c, rival.id), 0)
	assert_eq(GrudgeNight.offer(c, rival, Session.build, _usual(), 100, false, -4).state, "no", "not even for a gift")
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(GrudgeNight.talk(back, rival.id).state, "no", "and not after loading the game again")
	back.day += 7
	assert_eq(GrudgeNight.talk(back, rival.id).state, "open", "next week is another night")


func test_what_they_want_instead_is_enough_for_them():
	var agreed := 0
	for seed in range(1, 4):
		_career(seed)
		_history(3, 0)
		for p in AiProfile.for_region("harlan"):
			var a := GrudgeNight.offer(c, p, Session.build, _usual(p), 250 if p.skill > 1 else 100, false, 2)
			if a.state != "more":
				continue
			assert_ne(a.text, "")
			var t := GrudgeNight.talk(c, p.id).duplicate()
			assert_eq(GrudgeNight.agree(c, p, Session.build), "")
			assert_eq(GrudgeNight.talk(c, p.id).state, "deal")
			assert_lte(int(t.start), 2, "never more than you asked for")
			var g := GrudgeNight.gap(c, p, Session.build, _usual(p))
			assert_gte(GrudgeNight.sure(g, t.start), GrudgeNight.need(c, p, t.sum, t.pink) - 1e-6)
			agreed += 1
	assert_gt(agreed, 8)


func test_a_stranger_gets_little_money():
	var rich := AiProfile.get_profile("champ")
	assert_eq(GrudgeNight.limit(c, rich, Session.build), 500)
	_history(1, 3)
	assert_eq(GrudgeNight.limit(c, rich, Session.build), 2000, "who was seen often is taken seriously")


func test_respect_helps():
	var before := GrudgeNight.need(c, rival, 250, false)
	for i in 5:
		GrudgeNight.respect(c, rival.id)
	assert_almost_eq(GrudgeNight.need(c, rival, 250, false), before + GrudgeNight.PER_RESPECT * GrudgeNight.RESPECT_MAX, 1e-6)


func test_the_streets_rules_for_stakes_hold():
	c.money = 200
	assert_string_contains(GrudgeNight.offer(c, rival, Session.build, _usual(), 250, false, 0).text, "You don't have $250")
	c.money = 20000
	assert_string_contains(GrudgeNight.offer(c, rival, Session.build, _usual(), 500, true, 0).text, "second car")
	c.bet_wait[rival.id] = c.day + 2
	assert_string_contains(GrudgeNight.offer(c, rival, Session.build, _usual(), 250, false, 0).text, "lost enough to you")
	assert_eq(GrudgeNight.offers_left(c, rival.id), 3, "none of that was an offer")


func test_nobody_bets_their_car_against_a_wolf():
	Session.build = AiProfile.get_profile("champ").build()
	c.tools.append("bay_3")
	c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new()))
	_history(0, 3)
	var a := GrudgeNight.offer(c, rival, Session.build, _usual(), 500, true, 0)
	assert_eq(a.state, "more")
	assert_string_contains(a.text, "under your bonnet")
	assert_false(GrudgeNight.talk(c, rival.id).pink)
	assert_eq(GrudgeNight.offers_left(c, rival.id), 2, "and asking isn't free: it tells you something")


func test_the_deal_is_for_this_car_and_this_night():
	_deal()
	assert_string_contains(GrudgeNight.start_night(c, AiProfile.get_profile("sharp"), Session.build), "Agree on the terms")
	Session.build.install(PartCatalog.get_part("race_cam"))
	assert_string_contains(GrudgeNight.start_night(c, rival, Session.build), "isn't the car")
	assert_true(c.night.is_empty())
	c.day += 1
	assert_string_contains(GrudgeNight.start_night(c, rival, Session.build), "Thursdays")


func test_broken_saves():
	for bad in [null, 3, {}, {"day": "x", "talks": [], "respect": 3}, {"day": 4, "talks": {"nobody": {}, "regular": {"n": 1, "state": "deal", "sum": 123456, "start": 0, "pink": false}}}]:
		assert_eq(GrudgeNight.clean(bad).talks, {})
	var ok := GrudgeNight.clean({"day": 4.0, "talks": {"regular": {"n": 9.0, "state": "more", "sum": 500.0, "start": -70.0, "pink": false, "car": "1"}}, "respect": {"regular": 99.0}})
	assert_eq(ok.talks.regular, {"n": 3, "state": "more", "sum": 500, "pink": false, "start": -4, "car": "1", "time": 0.0})
	assert_eq(ok.respect, {"regular": 3})


# --- the race ------------------------------------------------------------------------------------------

func _simulate(ahead: Array, p_break := -1, by_hand := false, hands: Array = [0.25, 0.25]) -> GrudgeRace:
	var spec := CarBuild.stock(load(Session.MODEL_PATH)).to_spec()
	var r := GrudgeRace.new([spec, spec.duplicate()] as Array[CarSpec], 3, Timeslip.EIGHTH_M, ahead, p_break, by_hand)
	var n := 0
	while not r.is_finished() and n < 120 * 60:
		r.step([_bot(r.lanes[0], hands[0]), _bot(r.lanes[1], hands[1])] as Array[RunInput], DT)
		n += 1
	return r


func test_metres_ahead_win_between_equal_cars():
	var r := _simulate([0.0, 20.0])
	assert_eq(r.results()[0].lane, 1)
	assert_almost_eq(r.behind_m(0, r.results()[0].total_s), 20.0, 1.0)
	assert_eq(r.told(r.results()[1]), "four or five cars behind")
	assert_eq(r.told(r.results()[0]), "first")
	assert_eq(_simulate([10.0, 0.0]).results()[0].lane, 0)


func test_the_break_by_hand_and_by_the_other():
	var r := _simulate([], 0, true, [2.0, 0.25])
	assert_true(r.lanes[0].timeslip.is_complete())
	assert_false(r.lanes[0].timeslip.red_light(), "they go when they like")
	assert_eq(r.results()[0].lane, 0)
	assert_almost_eq(r.lanes[1].launch_time_s() - r.lanes[0].launch_time_s(), 0.25, 0.03, "and the other follows")
	r = _simulate([], 1, false)
	assert_eq(r.results()[0].lane, 1)
	r = _simulate([], 1, false, [-99999.0, 0.25])
	assert_true(r.lanes[0].timeslip.red_light(), "not before they move")
	assert_eq(r.results()[0].lane, 1)
	assert_eq(r.told(r.results()[1]), "Left too soon")


func test_on_the_flag_as_ever():
	var spec := CarBuild.stock(load(Session.MODEL_PATH)).to_spec()
	var p := AiProfile.get_profile("champ")
	var a := MultiRace.new([spec, spec.duplicate()] as Array[CarSpec], ChristmasTree.TreeType.FLAG, 9, Timeslip.EIGHTH_M)
	var b := GrudgeRace.new([spec, spec.duplicate()] as Array[CarSpec], 9, Timeslip.EIGHTH_M)
	for race in [a, b]:
		var drivers := [AiDriver.new(p, 72), AiDriver.new(p, 73)]
		while not race.is_finished():
			race.step([drivers[0].input_for(race.lanes[0]), drivers[1].input_for(race.lanes[1])] as Array[RunInput], DT)
	assert_eq(a.results().map(func(r): return r.lane), b.results().map(func(r): return r.lane))
	for k in 2:
		assert_eq(a.lanes[k].timeslip.et_s(), b.lanes[k].timeslip.et_s())


func test_gaps_in_words():
	assert_eq(GrudgeRace.words(0.1), "inches behind")
	assert_eq(GrudgeRace.words(0.5), "half a car behind")
	assert_eq(GrudgeRace.words(2.1), "two cars behind")
	assert_eq(GrudgeRace.words(50.0), "out of sight")


func test_no_times_anywhere():
	var passes := Session.build.notebook.size()
	var s := _race_scene(_go())
	assert_true(s.race is GrudgeRace)
	assert_true(s.track_view.flag_start)
	_drive(s)
	var digits := RegEx.create_from_string("[0-9]\\.[0-9]")
	for line in s.timeslip_panel.lines() + Session.last_slip_lines + [s.overlay.banner(), s.hud.watch_text, s.hud.lane_text, Session.last_night_message]:
		assert_null(digits.search(line), line)
		assert_false(line.contains("reaction"), line)
	assert_true(s.timeslip_panel.lines().any(func(l): return l.contains("first")))
	assert_eq(Session.build.notebook.size(), passes, "nothing in the notebook")
	assert_null(Session.last_log, "nor in the run log")
	var r: Dictionary = c.records.races[-1]
	assert_eq([r.et, r.rt, r.mph], [-1.0, -1.0, -1.0])
	assert_eq(r.kind, "grudge")
	assert_eq(r.rival, rival.id)
	assert_true(c.records.top.is_empty(), "no best time")
	assert_eq(c.records.sums.races, 1, "but won or lost it counts")


func test_the_break_in_the_race_scene():
	var ev := _go(GrudgeNight.BREAK_STEP)
	assert_eq(ev.break_for, 0)
	var s := _race_scene(ev, _bot.bind(1.5))
	assert_string_contains(s.hud.start_hint, "Your break")
	_drive(s)
	assert_false(s.run.timeslip.red_light())
	s = _race_scene(_go(-GrudgeNight.BREAK_STEP))
	assert_string_contains(s.hud.start_hint, "Their break")
	_drive(s)


func test_a_head_start_is_seen():
	var s := _race_scene(_go(-3))
	assert_eq(s._view_front[1] - s._view_front[0], 20.0)
	assert_eq(s.hud.current_place(), 2)
	assert_eq(s.track_view.finish_m, Session.event.finish_m)
	assert_eq(s.track_view.stands, [[1, 20.0]])
	_drive(s)
	s = _race_scene(_go(4))
	assert_eq(s._view_front[0] - s._view_front[1], 40.0)
	assert_eq(s.track_view.finish_m, Session.event.finish_m, "the line stays where it is")
	assert_eq(s.hud.current_place(), 1)


func test_lanes_by_a_coin_here_too():
	Lanes.enabled = true
	Lanes.roll(c.conditions, c.own_dice("lanes"))
	Lanes.enabled = false
	var ev := _event()
	assert_false(ev.conditions.has_equal_lanes())
	ev.lanes.settle(ev, ev.next_race())
	assert_eq(ev.lanes.why, "coin")
	for lane in 2:
		for line in ev.lanes.known(ev, ev.next_race(), lane):
			assert_false(line.contains(" s,"), line)


# --- the money --------------------------------------------------------------------------------------------

func _night(won: bool, start := 0, sum := 500, finished := true) -> void:
	_deal(start, sum)
	assert_eq(GrudgeNight.start_night(c, rival, Session.build), "")
	var ev := _event(start)
	if finished:
		ev.report([0, 1] if won else [1, 0])
	Session.event = ev if finished else null
	Session.settle_career_night()


func test_the_winner_takes_what_both_put_in():
	var m := c.money
	var rep := c.reputation
	_night(true)
	assert_eq(c.money, m + 500, "no entry, no prize, no other pot")
	assert_eq(c.reputation, rep + 1 + 2 + GrudgeNight.REPUTATION, "word gets round")
	assert_string_contains(Session.last_night_message, "won $500 from %s" % rival.display_name)
	assert_eq(c.weekday(), "Fri")
	assert_gt(int(c.bet_wait[rival.id]), c.day, "they keep their money in their pocket for some days")
	assert_gt(c.world.heat.values().max(), 0.0, "and the neighbours heard it")


func test_losing_or_leaving_costs_it():
	var m := c.money
	_night(false)
	assert_eq(c.money, m - 500)
	assert_string_contains(Session.last_night_message, "lost $500 to")
	_career(4)
	m = c.money
	_night(true, 0, 500, false)
	assert_eq(c.money, m - 500)


func test_winning_with_their_help_doesnt_count_as_beating_them():
	_night(true, 3)
	assert_false(c.world.has_beaten(rival.id))
	_career(5)
	_night(true, 0)
	assert_true(c.world.has_beaten(rival.id))


func test_pink_slips_change_hands():
	c.tools.append("bay_3")
	c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new()))
	_deal(0, 500, true)
	var m := c.money
	assert_eq(GrudgeNight.start_night(c, rival, Session.build), "")
	var ev := GrudgeNight.event(c, RaceEvent.human_entrant("You", Session.build), _usual(), 5)
	ev.report([0, 1])
	Session.event = ev
	Session.settle_career_night()
	assert_eq(c.cars.size(), 2)
	assert_eq(c.money, m)
	assert_string_contains(Session.last_night_message, "is yours")


## Whatever is agreed, at least $100 of your own is gone before the start, and what can be won is what they put in.
func test_no_money_without_risk():
	for sum in GrudgeNight.SUMS:
		for start in range(-GrudgeNight.STEPS, GrudgeNight.STEPS + 1):
			_career(7)
			_history(2, 2)
			_deal(start, sum)
			var m := c.money
			if sum > RaceTerms.bet_limit(rival):
				assert_ne(GrudgeNight.refusal(c, rival, Session.build, sum, false), "", "more than they have")
				continue
			assert_eq(GrudgeNight.start_night(c, rival, Session.build), "")
			assert_eq(c.money, m - sum)
			assert_eq(c.night.stake, {"type": "bet", "amount": sum, "odds": 1.0})
			assert_eq(int(c.night.pot), 0, "what you agreed takes the place of the usual pot")
			c.night = {}
	assert_eq(Career.payout("grudge", 1, 2, true), 0, "nobody else pays")
	assert_ne(c.start_night("grudge", "mill_road", rival.id, {"type": "bet", "amount": 0, "odds": 99.0}), "never")
	assert_eq(int(c.night.stake.amount), Career.BET_MIN)
	assert_lte(float(c.night.stake.odds), Career.ODDS_MAX)


func test_a_played_career_never_goes_there():
	var p := Campaign.new("decent", "normal", 3)
	p.run(8)
	assert_false(p.c.records.races.any(func(r): return r.kind == "grudge"))
	assert_true(p.c.grudge.get("talks", {}).is_empty())


# --- the way in --------------------------------------------------------------------------------------------------

func _buttons(g: Node) -> Array:
	return g._boxes.grudge.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion() and not g._going(b))


func _press(g: Node, text: String) -> void:
	var b: Array = _buttons(g).filter(func(x): return x.text.begins_with(text))
	assert_eq(b.size(), 1, text)
	if b.size() == 1:
		b[0].pressed.emit()


func test_from_the_meet_to_the_line():
	var g := _garage()
	g.go_to("meet")
	assert_true(g.place_view._signs.get_children().any(func(b): return b.text == "Grudge night"))
	g.open_window("grudge")
	_press(g, rival.display_name)
	assert_eq(g.grudge_page.rival, rival.id)
	for i in 4:  # the other start, until it helps them all it can
		g.grudge_page._more_start(-1)
	assert_eq(g.grudge_page.start, -4)
	_press(g, "Make the offer (3 left)")
	if GrudgeNight.talk(c, rival.id).state == "more":
		_press(g, "Agree")
	assert_eq(GrudgeNight.talk(c, rival.id).state, "deal")
	_press(g, "Race")
	assert_not_null(Session.event)
	assert_true(Session.event.no_times)
	assert_eq(c.night.kind, "grudge")
	assert_eq(Session.event.ahead, {1: 40.0})


func test_other_nights_say_when():
	c.day = 5
	var g := _garage()
	g.go_to("meet")
	g.open_window("grudge")
	assert_eq(_buttons(g).size(), 0)
	var text := " ".join(g._boxes.grudge.find_children("*", "Label", true, false).map(func(l): return l.text))
	assert_string_contains(text, "Come back on Thursday")


func test_the_rumours_hide_the_numbers():
	var g := _garage()
	g.open_window("grudge")
	var text := " ".join(g._boxes.grudge.find_children("*", "Label", true, false).map(func(l): return l.text))
	assert_false(text.contains(" hp"), text)
	assert_false(RegEx.create_from_string("[0-9]\\.[0-9]").search(text) != null, text)


func test_glossary_tells_about_both():
	var ids := Glossary.PAGES.map(func(p): return p[0])
	assert_has(ids, "lanes")
	assert_has(ids, "grudge")
