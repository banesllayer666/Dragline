extends GutTest
## Where two features meet: what the review of 0.18 found.


func before_each():
	DayEvents.enabled = false
	Mishap.enabled = true
	Session.start_career("normal", 7)
	Session.career.day = 4
	Session.career.money = 8000
	Session.career.midnight = true


func after_each():
	Mishap.enabled = false
	Mishap.next = {}
	Session.enter_sandbox()


func _ruin(b: CarBuild) -> void:
	Mishap._known(b, Mishap.ENGINE_FAULT)


func test_a_grudge_is_about_the_car_as_it_was_shown():
	var c := Session.career
	var b := Session.build
	b.install(PartCatalog.get_part("t61_turbo"))
	var t := GrudgeNight.talk(c, "hothead")
	b.tune.boost_psi = 0.0
	t.merge({"state": "deal", "sum": 250, "car": GrudgeNight.car_key(b), "time": GrudgeNight.your_time(c, b), "n": 3}, true)
	assert_eq(GrudgeNight.turned_up(c, t, b), "", "the same car")
	b.tune.boost_psi = 5.0
	var p := AiProfile.get_profile("hothead")
	assert_string_contains(GrudgeNight.start_night(c, p, b), "quicker now")
	assert_eq(t.state, "open", "they talk again")
	assert_eq(GrudgeNight.offers_left(c, "hothead"), 1)
	b.tune.boost_psi = 0.0
	t.state = "deal"
	assert_eq(GrudgeNight.turned_up(c, t, b), "", "put back as it was")


func test_the_car_is_the_same_after_loading():
	var b := Session.build
	b.install(PartCatalog.get_part("t61_turbo"))
	b.install(PartCatalog.get_part("sport_exhaust"))
	var back := CarSave.parse(JSON.parse_string(JSON.stringify(CarSave.to_dict(b, Session.livery))))
	assert_eq(GrudgeNight.car_key(back), GrudgeNight.car_key(b))


func test_cars_break_on_grudge_nights_too():
	var c := Session.career
	var them := AiProfile.get_profile("hothead")
	var ev := GrudgeNight.event(c, RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(them), 5)
	assert_almost_eq(ev.mishaps, Mishap.share(), 0.001)
	assert_true(ev.on_road)


func test_every_breakdown_ends_a_grudge_race():
	var slow := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt")).to_spec()
	for start in [-1, 0, 1]:  # they have the break, the flag, you have it
		for kind in [Trouble.NO_START, Trouble.AXLE, Trouble.ANIMAL, Trouble.CLUTCH, Trouble.ENGINE]:
			for lane in 2:
				var specs: Array[CarSpec] = [slow.duplicate(), slow.duplicate()]
				Mishap.put(specs[lane], kind, 60.0 if kind == Trouble.ANIMAL else 0.0, 0.5)
				var r := GrudgeRace.new(specs, 5, Timeslip.EIGHTH_M, [0.0, 0.0], {-1: 1, 0: -1, 1: 0}[start], start == 1)
				var ai := [AiDriver.new(AiProfile.get_profile("champ"), 5), AiDriver.new(AiProfile.get_profile("regular"), 6)]
				var n := 0
				while not r.is_finished() and n < 120 * 90:
					var ins: Array[RunInput] = [ai[0].input_for(r.lanes[0]), ai[1].input_for(r.lanes[1])]
					r.step(ins, 1.0 / 120.0)
					n += 1
				assert_true(r.is_finished(), "%s in lane %d, start %d" % [kind, lane, start])
				assert_eq(r.results().size(), 2)


func test_the_animal_stays_when_the_lanes_are_chosen():
	var ev := RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile("regular")), 5)
	ev.animal_rolled = true
	ev.mishaps = 1.0
	ev.animal = {"run": 0, "at_m": 90.0, "strength": 0.4}
	Session.career.records.sums.races = 10
	var who: Array = ev.pending_human_race().entrants
	var specs: Array[CarSpec] = [Session.build.to_spec(), Session.build.to_spec()]
	Mishap.before_race(ev, who, specs)
	assert_eq(int(specs[0].mishap), Trouble.ANIMAL)
	assert_eq(int(specs[1].mishap), Trouble.ANIMAL)
	assert_almost_eq(specs[0].mishap_at_m, 90.0, 0.01)


func test_nobody_signs_up_for_road_week_with_a_ruined_engine():
	var c := Session.career
	c.world.region = WorldState.ORDER[RoadWeek.FIRST_REGION - 1]
	c.world.unlocked.append(c.world.region)
	c.midnight = false
	c.money = 20000
	assert_eq(RoadWeek.refusal(c, Session.build), "")
	_ruin(Session.build)
	assert_ne(RoadWeek.refusal(c, Session.build), "")


func test_road_week_is_nothing_people_saw():
	var c := Session.career
	var r := {"day": 3, "venue": GrudgeNight.spot(c).id, "kind": "road_week", "rival": "", "won": false, "place": 1, "of": 1, "et": 12.0, "rt": 0.5, "mph": 110.0, "finish": 402.336, "car": Session.build.model.id, "pay": 0}
	c.records.add_race(r)
	assert_eq(GrudgeNight.seen(c, Session.build), {"won": 0, "lost": 0, "big": 0})
	r = r.duplicate()
	r.kind = "heads_up"
	r.day = 60
	c.records.add_race(r)
	assert_eq(GrudgeNight.seen(c, Session.build).lost, 0, "a day that hasn't come yet belongs to the career before")


func test_new_game_plus_waits_for_road_week():
	var c := Session.career
	c.world.won = true
	c.midnight = false
	c.road = {"stage": "morning", "home": {"tools": ["welder"]}}
	if c.on_road():
		assert_ne(Session.start_new_game_plus(), "")
	assert_eq(Session.career, c)


func test_hoses_do_not_mend_a_dead_turbo():
	assert_false(RoadWeek.mendable(FaultCatalog.get_fault(Mishap.TURBO_FAULT)))
	assert_true(RoadWeek.mendable(FaultCatalog.get_fault(Mishap.PLUG_FAULT)))
	assert_true(RoadWeek.mendable(FaultCatalog.get_fault("boost_leak")))


func test_closing_the_game_costs_the_pot():
	var c := Session.career
	c.night = {"kind": "heads_up", "venue": "harlan_dragway", "opponent": "regular", "mult": 1.0, "pot": 130}
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(int(back.night.pot), 130)
	Session.career = back
	Session.event = null
	var had := back.money
	Session.settle_career_night()
	assert_eq(back.money, had - 130)
	assert_false(back.records.races[-1].won)


func test_the_driver_for_tonight_comes_back_after_a_test_drive():
	Session.driver_id = "regular"
	var g: Control = load("res://src/garage/garage.tscn").instantiate()
	g.scene_changer = func(_x): pass
	add_child_autofree(g)
	Session.career.midnight = false
	Session.driver_id = "regular"
	assert_eq(g.test_drive(Timeslip.QUARTER_M), "")
	assert_eq(Session.driver_id, "")
	var g2: Control = load("res://src/garage/garage.tscn").instantiate()
	add_child_autofree(g2)
	assert_eq(Session.driver_id, "regular")
	Session.driver_id = ""


func test_an_electric_car_does_not_cool_down():
	var ev := RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile("regular")), 5)
	var was := ev.engine_c
	EngineHeat.ran(ev, CarBuild.stock(CarCatalog.get_model("nordvik_lyn")))
	assert_eq(ev.engine_c, was)
