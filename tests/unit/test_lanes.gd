extends GutTest
## Two lanes that differ: how they are rolled, kept and felt, who chooses, and that equal ones change nothing.

const RACE := "res://src/race/race.tscn"
const GARAGE := "res://src/garage/garage.tscn"


func before_each():
	Lanes.enabled = true


func after_each():
	Lanes.enabled = false
	Session.career = null
	Session.event = null
	Session.test_drive_m = 0.0
	Session.venue_id = ""
	Session.conditions = Conditions.standard()
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _night(left := 1.0, right := 1.0, bump_left := 0.0, bump_right := 0.0) -> Conditions:
	var c := Conditions.standard()
	c.lane_grip = [left, right] as Array[float]
	c.lane_bump = [bump_left, bump_right] as Array[float]
	return c


func _dice(s: int) -> RandomNumberGenerator:
	var d := RandomNumberGenerator.new()
	d.seed = s
	return d


func _alone(spec: CarSpec, profile := "champ") -> DragRun:
	return AiDriver.simulate([spec] as Array[CarSpec], [AiProfile.get_profile(profile)] as Array[AiProfile], 7, ChristmasTree.TreeType.PRO).lanes[0]


func _you() -> Dictionary:
	return RaceEvent.human_entrant("You", CarBuild.stock(load(Session.MODEL_PATH)))


func _them(id := "regular") -> Dictionary:
	return RaceEvent.ai_entrant(AiProfile.get_profile(id))


func _bot(run: DragRun) -> RunInput:
	if run.phase == DragRun.Phase.STAGING:
		return RunInput.make(1.0, false)
	if run.phase < DragRun.Phase.RUNNING:
		return RunInput.make(1.0, run.tree == null or run.time_s < run.tree.green_time_s() + 0.05)
	var car := run.car
	return RunInput.make(1.0, false, car.engine_rpm >= car.spec.shift_light_rpm and not car.is_shifting and car.gear < car.spec.gear_count())


func _scene(ev: RaceEvent) -> Node:
	Session.event = ev
	var s: Node = load(RACE).instantiate()
	s.human_input_override = _bot
	s.scene_changer = func(_p): pass
	add_child_autofree(s)
	s.set_physics_process(false)
	return s


func _drive(s: Node) -> void:
	var n := 0
	while not s._results_shown and n < 120 * 60:
		s._physics_process(1.0 / 120.0)
		n += 1


# --- the night ------------------------------------------------------------------------

func test_rolled_in_range_and_not_the_same():
	var bumps := 0
	var differ := 0
	for i in 400:
		var c := Conditions.standard()
		Lanes.roll(c, _dice(i))
		for lane in 2:
			assert_between(c.lane_grip[lane], Lanes.LOWEST, Lanes.HIGHEST)
			bumps += int(c.lane_bump[lane] > 0.0)
			if c.lane_bump[lane] > 0.0:
				assert_between(c.lane_bump[lane], Lanes.BUMP_FROM_M, Lanes.BUMP_TO_M)
		differ += int(not c.has_equal_lanes())
	assert_gt(differ, 395)
	assert_between(bumps / 800.0, 0.22, 0.38, "a bump now and then")


func test_a_career_rolls_them_without_touching_its_own_dice():
	Session.start_career("normal", 5)
	var on := Session.career.to_dict()
	Lanes.enabled = false
	Session.start_career("normal", 5)
	var off := Session.career.to_dict()
	assert_true(on.conditions.has("lane_grip"))
	assert_false(off.conditions.has("lane_grip"))
	on.conditions.erase("lane_grip")
	on.conditions.erase("lane_bump")
	assert_eq(JSON.stringify(on), JSON.stringify(off), "the same days, the same offers, the same luck")


func test_a_played_career_takes_as_long_as_before():
	var logs := []
	for on in [true, false]:
		Lanes.enabled = on
		var p := Campaign.new("decent", "normal", 3)
		p.run(2)  # (12 days were compared once by hand: the same to the dollar)
		logs.append(JSON.stringify([p.log, p.books]))
	assert_eq(logs[0], logs[1])


func test_saved_with_the_night_and_kept_all_over():
	var c := _night(0.981, 1.013, 0.0, 23.5)
	var back := Conditions.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.lane_grip, c.lane_grip)
	assert_eq(back.lane_bump, c.lane_bump)
	assert_eq(back.street().lane_grip, c.lane_grip, "the street has them too")
	Session.conditions = c
	assert_eq(Session.night_at(WorldData.venue("storm_drain")).lane_grip, c.lane_grip, "and under the ground")


func test_old_and_broken_nights_have_equal_lanes():
	var old := Conditions.standard().to_dict()
	assert_false(old.has("lane_grip"), "nothing new in the file when there is nothing to say")
	assert_true(Conditions.from_dict(old).has_equal_lanes())
	for bad in ["x", [1.0], [1.0, "a"], [NAN, 1.0], {}, null]:
		old["lane_grip"] = bad
		old["lane_bump"] = bad
		assert_true(Conditions.from_dict(old).has_equal_lanes(), str(bad))
	old["lane_grip"] = [50.0, -3.0]
	assert_eq(Conditions.from_dict(old).lane_grip, [1.1, 0.9] as Array[float])


func test_an_old_ghost_has_an_equal_lane():
	var car := NetProtocol.spec_to_dict(CarBuild.stock(load(Session.MODEL_PATH)).to_spec())
	car.erase("lane_grip")
	car.erase("bump_at_m")
	assert_null(NetProtocol.spec_from_dict(car))
	NetProtocol.fill_old(car)
	var s := NetProtocol.spec_from_dict(car)
	assert_eq(s.lane_grip, 1.0)
	assert_eq(s.bump_at_m, 0.0)


# --- in the car --------------------------------------------------------------------------

func test_equal_lanes_are_bit_for_bit_as_before():
	for id in ["champ", "rookie"]:
		var spec := AiProfile.get_profile(id).build().to_spec()
		var before := _alone(Conditions.standard().apply(spec), id)
		for lane in [Lanes.LEFT, Lanes.RIGHT]:
			var now := _alone(Conditions.standard().apply(spec, lane), id)
			assert_eq(now.timeslip.et_s(), before.timeslip.et_s())
			assert_eq(now.timeslip.reaction_time_s(), before.timeslip.reaction_time_s())
			assert_eq(now.car.speed_mps, before.car.speed_mps)
			assert_eq(now.data_log.rpm, before.data_log.rpm)
		var other := _alone(_night(0.97, 1.02, 20.0, 0.0).apply(spec), id)
		assert_eq(other.timeslip.et_s(), before.timeslip.et_s(), "who has no lane feels none")


func test_a_lane_is_worth_hundredths():
	for id in ["rookie", "champ", "rina_kato", "yelena_moroz"]:
		for street in [false, true]:
			var spec := AiProfile.get_profile(id).build().to_spec()
			var c := _night(Lanes.LOWEST, Lanes.HIGHEST)
			c.prepped = not street
			var even := _alone(c.apply(spec), id).timeslip.et_s()
			var bad := _alone(c.apply(spec, Lanes.LEFT), id).timeslip.et_s()
			var good := _alone(c.apply(spec, Lanes.RIGHT), id).timeslip.et_s()
			assert_between(bad - even, 0.02, 0.15, id)
			assert_between(even - good, 0.01, 0.1, id)
			c = _night(1.0, 1.0, 20.0)
			c.prepped = not street
			even = _alone(c.apply(spec), id).timeslip.et_s()
			assert_between(_alone(c.apply(spec, Lanes.LEFT), id).timeslip.et_s() - even, 0.005, 0.1, id + " over a bump")


# --- who chooses -----------------------------------------------------------------------------

func _best_of_3(c: Conditions, rival := "regular") -> RaceEvent:
	var ev := RaceEvent.best_of_3(_you(), _them(rival), 5)
	ev.conditions = c
	return ev


func test_nothing_to_choose_where_it_makes_no_difference():
	var c := _night(0.98, 1.0)
	var def := {"entrants": [0, 1]}
	assert_true(LaneChoice.matters(_best_of_3(c), def))
	assert_false(LaneChoice.matters(_best_of_3(_night()), def), "equal lanes")
	var dial := _best_of_3(c)
	dial.dial_in = true
	assert_false(LaneChoice.matters(dial, def), "everybody named their time already")
	var wide := RaceEvent.wide([_you(), _them(), _them("sharp")], 1)
	wide.conditions = c
	assert_false(LaneChoice.matters(wide, wide.next_race()))
	assert_eq(wide.race_spec(1).lane_grip, 1.0)
	var net := RaceEvent.bracket([RaceEvent.net_entrant("A", 1, CarSpec.new()), _them()], 1)
	net.conditions = c
	assert_false(LaneChoice.matters(net, def), "friends")


func test_the_one_called_out_first_then_the_quicker():
	var ev := _best_of_3(_night(0.98, 1.0))
	ev.lanes.called = 1
	ev.lanes.settle(ev, ev.next_race())
	assert_eq(ev.lanes.who, 1)
	assert_eq(ev.lanes.why, "called")
	assert_false(ev.lanes.asks())
	assert_ne(ev.lanes.side_of(0), ev.lanes.side_of(1))
	ev.lanes.last = {0: {"et": 12.0}, 1: {"et": 12.1}}
	ev.report([1, 0])
	assert_eq(ev.lanes.side_of(0), -1, "chosen again for every race")
	ev.lanes.settle(ev, ev.next_race())
	assert_eq(ev.lanes.who, 0, "quicker, though not the winner")
	assert_true(ev.lanes.asks())
	ev.lanes.take(ev.next_race(), 0, Lanes.LEFT)
	assert_eq([ev.lanes.side_of(0), ev.lanes.side_of(1)], [Lanes.LEFT, Lanes.RIGHT])
	assert_eq(ev.race_spec(1).lane_grip, 1.0)
	assert_eq(ev.race_spec(0).lane_grip, 0.98)


func test_on_the_street_a_coin():
	var mine := 0
	for i in 300:
		var ev := RaceEvent.heads_up(_you(), _them(), i)
		ev.conditions = _night(0.98, 1.0)
		ev.lanes.settle(ev, ev.next_race())
		assert_eq(ev.lanes.why, "coin")
		mine += int(ev.lanes.asks())
	assert_between(mine, 120, 180)


func test_better_drivers_choose_better():
	var found := {}
	for id in ["rookie", "champ"]:
		found[id] = 0
		for i in 300:
			var ev := RaceEvent.heads_up(_you(), _them(id), i)
			ev.conditions = _night(0.98, 1.01)
			found[id] += int(ev.lanes.picks(ev, 1) == Lanes.RIGHT)
	assert_between(found.rookie / 300.0, 0.5, 0.68)
	assert_gt(found.champ / 300.0, 0.82)


func test_computer_drivers_in_a_bracket_choose_too():
	var ev := RaceEvent.bracket([_you(), _them("rookie"), _them("champ"), _them("sharp")], 3)
	ev.conditions = _night(0.97, 1.02, 15.0)
	var def := {"entrants": [1, 2], "round": 0, "label": ""}
	ev.simulate_ai_only_race(def)
	assert_eq(ev.lanes.last.size(), 2)
	assert_ne(ev.lanes.last[1].side, ev.lanes.last[2].side)
	assert_lt(ev.lanes.last[2].et, 20.0)


# --- what you can know --------------------------------------------------------------------------

func test_no_numbers_about_the_lane_are_shown():
	for i in 60:
		var c := Conditions.standard()
		Lanes.roll(c, _dice(i))
		var ev := _best_of_3(c)
		for lane in 2:
			for s in ev.lanes.known(ev, ev.next_race(), lane):
				assert_false(s.contains("%.3f" % c.lane_grip[lane]), s)
				assert_false(s.contains("%"), s)


func test_the_looks_tell_the_truth_roughly():
	assert_string_contains(LaneChoice.looks(_night(1.01, 0.98), Lanes.LEFT), "Darker")
	assert_string_contains(LaneChoice.looks(_night(1.01, 0.98), Lanes.RIGHT), "Paler")
	assert_string_contains(LaneChoice.looks(_night(1.0, 0.996), Lanes.LEFT), "same")


func test_earlier_cars_hint_at_the_better_lane():
	var right := 0
	for i in 200:
		var c := _night(0.975 + i * 0.00001, 1.015)
		var ev := _best_of_3(c)
		var left := ev.lanes.known(ev, ev.next_race(), Lanes.LEFT)[1].split(" ")
		right += int(left[2].to_int() * 2 < left[4].to_int())
	assert_between(right, 120, 195, "often, not always")


func test_your_own_run_is_remembered():
	var s := _scene(_best_of_3(_night(1.0, 0.98, 0.0, 20.0)))
	if s.lane_card != null:
		s.lane_card.chosen.emit(Lanes.RIGHT)
	elif Session.event.lanes.side_of(0) != Lanes.RIGHT:
		Session.event.lanes.take(s.race_def, 0, Lanes.RIGHT)
		s.start_new_run(5)
	_drive(s)
	assert_true(s.run.data_log.events.any(func(e): return str(e.text).contains("bump in this lane, 20 m")), "it is on the slip")
	var known: Array = Session.event.lanes.known(Session.event, s.race_def, Lanes.RIGHT)
	assert_true(known.any(func(l): return l.begins_with("You: 18 m in ") and l.contains("jumped 20 m out")), str(known))
	assert_true(Session.event.lanes.known(Session.event, s.race_def, Lanes.LEFT).any(func(l): return l.begins_with("Lou") or l.contains(": 18 m in")))


# --- the race ---------------------------------------------------------------------------------------

func _asking(seed_from := 1) -> RaceEvent:
	for i in range(seed_from, seed_from + 50):
		var ev := RaceEvent.heads_up(_you(), _them(), i)
		ev.conditions = _night(0.975, 1.015, 18.0)
		ev.lanes.settle(ev, ev.next_race())
		if ev.lanes.asks():
			ev.lanes.clear()
			return ev
	return null


func test_the_card_waits_and_the_car_goes_where_you_say():
	var s := _scene(_asking())
	assert_not_null(s.lane_card)
	assert_eq(s.lane_card.buttons.size(), 3)
	s._physics_process(1.0 / 120.0)
	assert_eq(s.race.time_s, 0.0, "nothing moves while you think")
	s.lane_card.chosen.emit(Lanes.LEFT)
	assert_null(s.lane_card)
	assert_eq(s.run.car.spec.lane_grip, 0.975)
	assert_eq(s.run.car.spec.bump_at_m, 18.0)
	assert_eq(s.race.lanes[1].car.spec.lane_grip, 1.015)
	assert_lt(s.lane_y(0), s.lane_y(1), "the left lane is the far one")
	s.cockpit.visible = true
	s._update_views()
	assert_eq(s.cockpit.others[0].side, 1.0, "they are on your right")
	_drive(s)
	assert_true(Session.event.is_done())


func test_the_keys_choose_and_a_held_key_does_not():
	var s := _scene(_asking())
	var got := []
	s.lane_card.chosen.disconnect(s.lane_card.chosen.get_connections()[0].callable)
	s.lane_card.chosen.connect(func(l): got.append(l))
	s.lane_card.buttons[1].pressed.emit()
	assert_eq(got, [], "just opened: that was the key of the race before")
	s.lane_card._open_at -= 1000
	s.lane_card.buttons[1].pressed.emit()
	assert_eq(got, [Lanes.RIGHT])
	for b in s.lane_card.buttons:
		assert_eq(b.focus_mode, Control.FOCUS_ALL)


func test_the_road_from_the_seat_shows_both_lanes():
	var s := _scene(_asking())
	s.lane_card.chosen.emit(Lanes.LEFT)
	s.cockpit.visible = true
	s._update_views()
	var road: ShaderMaterial = s.cockpit.strip._road
	assert_almost_eq(road.get_shader_parameter("ink").x, Lanes.ink(0.975), 1e-5)
	assert_almost_eq(road.get_shader_parameter("ink").y, Lanes.ink(1.015), 1e-5)
	assert_eq(road.get_shader_parameter("bump"), Vector2(18.0, 0.0))
	var names := road.shader.get_shader_uniform_list().map(func(u): return u.name)
	assert_has(names, "ink", "the shader reads them")
	assert_has(names, "bump")


func test_let_them_choose_is_polite_once():
	Session.start_career("normal", 4)
	var s := _scene(_asking())
	var rep := Session.career.reputation
	s.lane_card.chosen.emit(-1)
	assert_eq(Session.career.reputation, rep + 1)
	assert_eq(int(Session.career.grudge.respect.regular), 1)
	assert_ne(Session.event.lanes.side_of(0), -1)
	assert_null(s.lane_card)
	Session.event.lanes.clear()
	Session.event.lanes.who = 0
	Session.event.lanes.let_them(Session.event, s.race_def, Session.career)
	assert_eq(Session.career.reputation, rep + 1, "not twice a night")


func test_giving_up_on_the_card_loses():
	var s := _scene(_asking())
	s.restart()
	assert_null(s.lane_card)
	_drive(s)
	assert_eq(Session.event.champion(), 1)


func test_equal_night_asks_nothing_and_you_are_in_front():
	var ev := RaceEvent.heads_up(_you(), _them(), 1)
	ev.conditions = _night()
	var s := _scene(ev)
	assert_null(s.lane_card)
	assert_eq(s.lane_y(0), s.GROUND_Y)
	assert_eq(s.track_view.inks, [])
	assert_eq(s.hud.lane_text, "")


func test_alone_you_are_on_the_right_and_the_test_road_is_even():
	Session.conditions = _night(0.97, 1.015, 0.0, 30.0)
	var s: Node = load(RACE).instantiate()
	add_child_autofree(s)
	s.set_physics_process(false)
	assert_eq(s.run.car.spec.lane_grip, 1.015)
	assert_eq(s.run.car.spec.bump_at_m, 30.0)
	Session.test_drive_m = Timeslip.QUARTER_M
	s = load(RACE).instantiate()
	add_child_autofree(s)
	s.set_physics_process(false)
	assert_eq(s.run.car.spec.lane_grip, 1.0)


func test_friends_have_equal_lanes_whatever_the_night_says():
	var spec := CarBuild.stock(load(Session.MODEL_PATH)).to_spec()
	var def := {"race_id": 1, "seed": 3, "cond": _night(0.97, 1.02, 20.0).to_dict(), "lanes": [{"name": "A", "peer": 1, "car": NetProtocol.spec_to_dict(spec)}, {"name": "B", "peer": 2, "car": NetProtocol.spec_to_dict(spec)}]}
	var r := NetRace.new(def, 1)
	for l in r.lanes:
		assert_eq(l.car.spec.lane_grip, 1.0)
		assert_eq(l.car.spec.bump_at_m, 0.0)


func test_call_outs_from_the_garage_know_who_was_called():
	Session.start_career("normal", 6)
	Session.career.conditions.wet = false
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(_p): pass
	g.start_heads_up(Session.career.world.callout_targets("harlan")[1])
	assert_eq(Session.event.lanes.called, 1)
	assert_eq(Session.event.conditions.lane_grip, Session.career.conditions.lane_grip)
