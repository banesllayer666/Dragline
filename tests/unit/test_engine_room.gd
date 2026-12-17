extends GutTest
## The engine room (0.16): fuel and knocking, engine heat, the spark plugs and the exhaust.

const RACE := "res://src/race/race.tscn"
const SAVE := "user://test_engine_room.json"
const T61 := ["street_cam", "ported_heads", "long_runner", "perf_ignition", "drag_radial", "t61_turbo", "high_flow_fuel", "drag_shocks"]
const T76 := ["forged_54", "race_cam", "race_heads", "single_plane", "race_fuel", "t76_turbo", "drag_4spd", "spool_diff", "triple_disc", "ladder_bar", "drag_struts", "wheelie_bars", "et_slick", "roll_cage"]


func after_each():
	Session.event = null
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	for f in [SAVE, Session.CAREER_SAVE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _car(ids: Array, model := "vortek_stinger_gt", share := 0.8) -> CarBuild:
	var b := CarBuild.stock(CarCatalog.get_model(model))
	for id in ids:
		assert_eq(b.install(PartCatalog.equivalent(PartCatalog.get_part(id), b.model)), "", id)
	_boost(b, share)
	return b


## That share of the turbo's boost, with the mixture and the advance the engine likes then.
func _boost(b: CarBuild, share: float) -> void:
	b.tune.boost_psi = float(b.effects().get("boost_max_psi", 0.0)) * share
	b.tune.afr = b.best_afr()
	b.tune.ignition_adv_deg = b.best_adv()
	b.apply_clamp()


func _room(b: CarBuild) -> float:
	return b.to_spec().knock_room


func _night(air: float) -> Conditions:
	var c := Conditions.standard()
	c.air_c = air
	return c


func _turbos() -> Array:
	return (PartCatalog.all() + PartCatalog.black()).filter(func(p): return p.slot == "power_adder")


# --- knocking -------------------------------------------------------------------

func test_factory_cars_never_knock():
	for m in CarCatalog.all():
		var b := CarBuild.stock(m)
		assert_gt(_room(b), 3.0, m.id)
		assert_gt(_night(38.0).apply(b.to_spec()).knock_room, 2.0, m.id)
		b.tune.afr = 15.0  # as silly as the sliders allow
		b.tune.ignition_adv_deg = 6.0
		assert_gt(_room(b), 0.0, m.id)


func test_every_turbo_is_safe_at_its_usual_boost():
	assert_gt(_turbos().size(), 5)
	for p in _turbos():
		for model in ["vortek_stinger_gt", "kanzai_raijin", "brennwald_blitz", "ashdown_meteor"]:
			var b := _car([p.id], model)
			assert_gt(_room(b), 0.0, "%s in %s" % [p.id, model])
			assert_eq(Knock.power_left(_room(b)), 1.0)


func test_the_biggest_ask_for_more_at_full_boost():
	for id in ["t76_turbo", "bm_turbo"]:
		assert_lt(_room(_car([id], "vortek_stinger_gt", 1.0)), 0.0, id)
	for id in ["t51_turbo", "t61_turbo", "twin_t58", "roots_blower", "centrifugal"]:
		assert_gte(_room(_car([id], "vortek_stinger_gt", 1.0)), 0.0, id)
	for help in ["front_intercooler", "ice_box", "race_cooling"]:
		assert_gt(_room(_car(["t76_turbo", help], "vortek_stinger_gt", 1.0)), 0.0, help)


func test_what_brings_it_on_and_what_keeps_it_away():
	var b := _car(T76)
	var usual := _room(b)
	assert_lt(_night(35.0).apply(b.to_spec()).knock_room, usual, "hot air")
	assert_gt(_night(5.0).apply(b.to_spec()).knock_room, usual, "cold air")
	var s := b.to_spec()
	EngineHeat.apply(s, 125.0)
	assert_lt(s.knock_room, usual, "hot engine")
	b.tune.afr += 1.0
	assert_lt(_room(b), usual, "lean")
	b.tune.afr -= 2.0
	assert_gt(_room(b), usual, "rich")
	_boost(b, 0.8)
	b.tune.ignition_adv_deg += 3.0
	assert_lt(_room(b), usual, "early spark")
	_boost(b, 0.8)
	for i in [Fuel.RACE, Fuel.E85, Fuel.METHANOL]:
		b.tune.fuel = i
		assert_gt(_room(b), usual, Fuel.of(i).name)


func test_knocking_costs_power_and_wear_but_only_below_zero():
	assert_eq(Knock.power_left(0.0), 1.0)
	assert_eq(Knock.wear("short_block", 0.0), 1.0)
	assert_lt(Knock.power_left(-2.0), 0.95)
	assert_gte(Knock.power_left(-90.0), 1.0 - Knock.LOSS_MOST)
	var calm := _car(T76)
	var hard := _car(T76)
	var log := DataLog.new()
	FaultModel.after_run(calm, log, RandomNumberGenerator.new())
	log.knock = 2.0
	FaultModel.after_run(hard, log, RandomNumberGenerator.new())
	assert_gt(hard.wear.short_block, calm.wear.short_block * 2.5)
	assert_almost_eq(hard.wear.gearbox, calm.wear.gearbox, 1e-6)


func test_pistons_break_only_far_over():
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var broke := 0
	for i in 200:
		var b := _car(["t61_turbo"])
		assert_false(Knock.breaks_piston(b, 3.0, rng))
		broke += int(Knock.breaks_piston(b, 4.5, rng))
	assert_between(broke, 20, 70)
	assert_false(FaultCatalog.all().any(func(f): return f.id == Knock.PISTON), "never by itself")
	var b := _car(["t61_turbo"])
	b.add_fault(Knock.PISTON, 100.0)
	assert_eq(b.to_spec().break_reason, "piston")
	b.replace_part("short_block")
	assert_false(b.has_fault(Knock.PISTON))


func test_no_dice_are_thrown_for_an_engine_that_is_fine():
	var a := RandomNumberGenerator.new()
	a.seed = 7
	var before := a.state
	Knock.breaks_piston(_car([]), 0.0, a)
	assert_eq(a.state, before)


func test_the_tuner_finds_a_tune_that_does_not_knock():
	for p in ["t76_turbo", "twin_t58"]:
		var b := _car([p, "race_fuel", "et_slick", "triple_disc"], "kanzai_raijin")
		for cond in [null, _night(34.0)]:
			b.tune = Tuner.best(b, Timeslip.QUARTER_M, cond, 1).tune
			var s: CarSpec = b.to_spec() if cond == null else cond.apply(b.to_spec())
			assert_gt(s.knock_room, -0.15, p)


func test_rivals_are_as_quick_as_before():
	for p in AiProfile.finals_field():
		var b := p.build()
		assert_eq(b.to_spec().knock_room, Knock.NEVER)
	var won := AiProfile.finals_field()[-1].own_car()
	assert_gte(_room(won), 0.0, "a car you win comes on the fuel it needs")


# --- fuel -----------------------------------------------------------------------

func test_fuels_have_two_sides():
	assert_eq(Fuel.ALL[0].price, 0)
	for f in Fuel.ALL:
		assert_ne(f.name, "")
		assert_ne(f.what, "")
	var street := _car(["street_cam", "ported_heads", "perf_ignition"])
	var pump := CarBuild.peak_hp(street.to_spec())
	street.tune.fuel = Fuel.METHANOL
	assert_lt(CarBuild.peak_hp(street.to_spec()), pump, "the factory pump can't feed it")
	assert_true(Fuel.starved(street))
	street.install(PartCatalog.get_part("race_fuel"))
	assert_gt(CarBuild.peak_hp(street.to_spec()), pump)
	assert_false(Fuel.starved(street))


func test_electric_cars_have_no_fuel():
	for m in CarCatalog.all():
		if m.is_electric():
			var b := CarBuild.stock(m)
			var was := CarBuild.peak_hp(b.to_spec())
			b.tune.fuel = Fuel.METHANOL
			assert_eq(b.clamped_tune().fuel, Fuel.PUMP)
			assert_eq(CarBuild.peak_hp(b.to_spec()), was)
			assert_eq(b.to_spec().exhaust_open, 0.0)
			return
	fail_test("no electric car")


func _done_run() -> DragRun:
	var run := DragRun.new(Session.race_spec(), ChristmasTree.TreeType.PRO, 3)
	var bot := AiDriver.new(AiProfile.get_profile("champ"), 3)
	while run.phase != DragRun.Phase.FINISHED:
		run.step(bot.input_for(run), 1.0 / 120.0)
	return run


func test_a_run_is_paid_for_in_a_career_only():
	Session.save_path = SAVE
	Session.build.tune.fuel = Fuel.RACE
	Session.after_run(_done_run(), 1)
	assert_eq(Session.build.tune.fuel, Fuel.RACE, "free in the sandbox")
	Session.start_career("normal", 5)
	Session.build.tune.fuel = Fuel.RACE
	var money := Session.career.money
	Session.after_run(_done_run(), 1)
	assert_eq(Session.career.money, money - int(Fuel.of(Fuel.RACE).price))
	assert_eq(Records.group_of(Session.career.ledger[-1].text), "Fuel and ice")


func test_no_money_means_pump_petrol_and_they_say_so():
	Session.start_career("normal", 5)
	Session.build.tune.fuel = Fuel.RACE
	assert_eq(Fuel.short_of_money(Session.build, Session.career), "")
	Session.career.money = 10
	assert_string_contains(Fuel.short_of_money(Session.build, Session.career), "pump petrol")
	var on_pump := CarBuild.stock(Session.build.model).to_spec()
	assert_almost_eq(CarBuild.peak_hp(Session.race_spec()), CarBuild.peak_hp(on_pump), 0.5)
	Session.after_run(_done_run(), 1)
	assert_eq(Session.career.money, 10)
	assert_eq(Session.build.tune.fuel, Fuel.RACE, "the choice stays")


# --- engine heat ------------------------------------------------------------------

func test_a_good_engine_makes_no_difference():
	var b := _car(T61)
	var s := b.to_spec()
	var was := s.torque_curve.duplicate()
	EngineHeat.apply(s, EngineHeat.GOOD_C)
	assert_eq(s.torque_curve, was)
	assert_eq(EngineHeat.power(80.0), 1.0)
	assert_eq(EngineHeat.power(95.0), 1.0)
	assert_lt(EngineHeat.power(30.0), 1.0)
	assert_gte(EngineHeat.power(300.0), 1.0 - EngineHeat.HOT_LOSS - 1e-6)


func test_what_heats_and_what_cools():
	var mild := _car([])
	var strong := _car(T76)
	assert_gt(EngineHeat.after_run(strong, 90.0), EngineHeat.after_run(mild, 90.0) + 8.0)
	assert_gt(EngineHeat.after_run(mild, 90.0, 35.0), EngineHeat.after_run(mild, 90.0, 10.0))
	var cooled := EngineHeat.cooled(strong, 120.0, 10.0)
	var heated := EngineHeat.after_run(strong, 90.0)
	strong.install(PartCatalog.get_part("electric_fans"))
	assert_lt(EngineHeat.cooled(strong, 120.0, 10.0), cooled - 5.0)
	strong.install(PartCatalog.get_part("big_radiator"))
	assert_lt(EngineHeat.after_run(strong, 90.0), heated)
	assert_lt(EngineHeat.final_loss(mild), 0.01, "a factory car hardly notices")


func test_waiting_has_an_end():
	var b := _car(T76)
	var ev := RaceEvent.best_of_3(RaceEvent.human_entrant("You", b), RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 4)
	EngineHeat.ran(ev, b)
	var hot := ev.engine_c
	assert_gt(hot, 100.0)
	var n := 0
	while EngineHeat.wait(ev, b) == "":
		n += 1
	assert_between(n, 2, 4)
	assert_lt(ev.engine_c, hot)
	assert_string_contains(EngineHeat.wait(ev, b), "won't wait")
	assert_string_contains(EngineHeat.ice(ev, b, null), "ice-box")
	b.install(PartCatalog.get_part("ice_box"))
	var before := ev.engine_c
	assert_eq(EngineHeat.ice(ev, b, null), "")
	assert_lt(ev.engine_c, before)
	assert_ne(EngineHeat.ice(ev, b, null), "", "once a round")


func _between_rounds(b: CarBuild) -> Node:
	Session.save_path = SAVE
	Session.loaded_from_disk = true
	Session.build = b
	Session.event = RaceEvent.best_of_3(RaceEvent.human_entrant("You", b), RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 4)
	var r: Node = add_child_autofree(load(RACE).instantiate())
	r.scene_changer = func(_p): pass
	r.set_physics_process(false)
	return r


func test_the_pit_panel_cools_the_engine_for_the_next_run():
	var b := _car(T76 + ["ice_box"])
	var r := _between_rounds(b)
	assert_eq(r.run.car.spec.engine_c, EngineHeat.GOOD_C)
	var ai := AiDriver.new(AiProfile.get_profile("champ"), 3)
	r.human_input_override = func(run): return ai.input_for(run)
	for i in 120 * 60:
		if r._results_shown:
			break
		r._step_event()
	assert_true(r._results_shown)
	var hot: float = Session.event.engine_c
	assert_gt(hot, EngineHeat.BEST_HIGH_C)
	assert_false(b.plugs.is_empty())
	r.pit_open()
	await wait_process_frames(3)
	var panel: Control = r._pit_panel
	assert_true(Rect2(0, 0, 480, 270).encloses(panel.get_global_rect()), str(panel.get_global_rect()))
	assert_eq(r.pit_engine("wait"), "")
	assert_eq(r.pit_engine("ice"), "")
	assert_lt(Session.event.engine_c, hot - 20.0)
	var now: float = Session.event.engine_c
	r.pit_open("")
	r.continue_event()
	assert_eq(r.run.car.spec.engine_c, now)


# --- plugs ------------------------------------------------------------------------

func test_plugs_tell_the_direction():
	var b := _car(T61)
	assert_eq(Plugs.after(b, b.to_spec()), {"mix": 0, "spark": 0, "specks": 0})
	b.tune.afr = b.best_afr() - 1.5
	assert_eq(Plugs.after(b, b.to_spec()).mix, -2)
	b.tune.afr = b.best_afr() + 0.7
	assert_eq(Plugs.after(b, b.to_spec()).mix, 1)
	_boost(b, 0.8)
	b.tune.ignition_adv_deg = 6.0
	assert_eq(Plugs.after(b, b.to_spec()).spark, 1)
	b.tune.ignition_adv_deg = -6.0
	assert_eq(Plugs.after(b, b.to_spec()).spark, -1)
	var big := _car(["t76_turbo", "race_fuel"], "vortek_stinger_gt", 1.0)
	assert_eq(Plugs.after(big, big.to_spec()).specks, 2)
	big.add_fault(Knock.PISTON, 100.0)
	assert_eq(Plugs.after(big, big.to_spec()).specks, 3)
	var thirsty := _car(["t76_turbo"], "vortek_stinger_gt", 0.8)
	assert_gt(Plugs.after(thirsty, thirsty.to_spec()).mix, 0, "a pump that is too small shows as lean")


func test_plugs_are_saved_and_new_with_a_new_ignition():
	var b := _car(T61)
	b.plugs = {"mix": -1, "spark": 1, "specks": 2}
	var back := CarSave.parse(JSON.parse_string(JSON.stringify(CarSave.to_dict(b, Livery.new()))))
	assert_eq(back.plugs, b.plugs)
	assert_eq(Plugs.clean({"mix": 99, "spark": 0.0, "specks": 1}).mix, 2)
	assert_eq(Plugs.clean({"mix": "x"}), {})
	back.replace_part("ignition")
	assert_eq(back.plugs, {})


func test_every_plug_has_its_own_picture_and_words():
	var seen := {}
	for mix in range(-2, 3):
		for spark in range(-1, 2):
			for specks in 4:
				var p := {"mix": mix, "spark": spark, "specks": specks}
				seen[Plugs.draw(p).get_data().hex_encode().hash()] = true
				assert_false(Plugs.words(p).contains("%"))
	assert_eq(seen.size(), 60)
	assert_eq(Plugs.draw({}).get_size(), Vector2i(Plugs.W, Plugs.H))
	assert_ne(Plugs.words({}), "")


# --- exhaust ----------------------------------------------------------------------

func test_open_pipes_are_heard():
	var e: EngineSound = add_child_autofree(EngineSound.new())
	e.set_car("vortek_stinger_gt")
	assert_eq([e.loudness(), e.brightness()], [1.0, 1.0], "as before with factory pipes")
	e.set_car("vortek_stinger_gt", null, "", 1.0, true)
	var seat := e.loudness()
	e.set_car("vortek_stinger_gt", null, "", 1.0, false)
	assert_gt(e.loudness(), seat)
	assert_gt(seat, 1.0)
	assert_gt(e.brightness(), 1.5)


func test_open_pipes_crackle_when_the_throttle_shuts():
	var count := func(open: float) -> int:
		var e: EngineSound = add_child_autofree(EngineSound.new())
		e.set_car("vortek_stinger_gt", null, "", open)
		for i in 60:
			e.drive(6000.0, 1.0, 1.0 / 60.0)
		assert_eq(e.pops, 0, "never with the foot down")
		for i in 60:
			e.drive(5000.0, 0.0, 1.0 / 60.0)
		return e.pops
	assert_eq(count.call(0.2), 0)
	assert_gt(count.call(1.0), count.call(0.45))


func test_noise_brings_the_police():
	assert_eq(Career.street_noise(_car([])), 1.0)
	assert_almost_eq(Career.street_noise(_car(["open_zoomies"])), 1.5, 1e-6)
	assert_between(Career.street_noise(_car(["sport_exhaust"])), 1.1, 1.2)
	Session.start_career("normal", 5)
	Session.build.install(PartCatalog.get_part("open_zoomies"))
	var spot: String = WorldData.venues_in("harlan").filter(func(v): return not v.legal and not v.roofed)[0].id
	Session.career.night = {"kind": "heads_up", "venue": spot, "opponent": "", "mult": 1.0}
	Session.career._night_results(2)
	assert_almost_eq(Session.career.world.heat_at(spot), 30.0, 1e-4)


# --- words ------------------------------------------------------------------------

func test_parts_say_what_they_do():
	for p in PartCatalog.all():
		if p.slot in ["exhaust", "cooling"]:
			var said := PartText.effects(p)
			assert_ne(said, "as the factory made it", p.id)
			assert_false(said.contains("%d") or said.contains("%s"), said)
	var b := _car(["t76_turbo", "race_fuel"], "vortek_stinger_gt", 1.0)
	assert_true("the engine no longer knocks" in CarStats.gains(CarStats.with_part(b, PartCatalog.get_part("ice_box"))))


func test_glossary_has_the_pages():
	var ids := Glossary.PAGES.map(func(p): return p[0])
	for id in ["fuel", "heat", "plugs", "exhaust"]:
		assert_has(ids, id)


func test_a_car_travels_with_its_engine():
	var s := _car(T76).to_spec()
	var back := NetProtocol.spec_from_dict(NetProtocol.decode(NetProtocol.encode({"t": "x", "car": NetProtocol.spec_to_dict(s)})).car)
	assert_eq(back.knock_room, s.knock_room)
	assert_eq(back.exhaust_open, s.exhaust_open)
