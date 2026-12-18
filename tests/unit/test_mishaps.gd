extends GutTest
## Breakdowns and surprises (0.16): what each does on the road, what it leaves behind, what is said, how often, and that it is fair.

const RACE := "res://src/race/race.tscn"
const SAVE := "user://test_mishaps.json"
const DT := 1.0 / 120.0
const QUICK := ["forged_54", "race_cam", "race_heads", "single_plane", "race_fuel", "t76_turbo", "et_slick", "drag_shocks"]
const SENSIBLE := ["street_cam", "perf_ignition", "drag_radial", "street_clutch", "close_ratio_5", "limited_slip"]


func before_each():
	Mishap.enabled = true
	Settings.breakdowns = 2


func after_each():
	Mishap.enabled = false
	Mishap.next = {}
	Settings.breakdowns = 2
	Settings.driver_view = false
	Session.lesson = false
	Session.advice = ""
	Session.event = null
	Session.career = null
	Session.test_drive_m = 0.0
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	for f in [SAVE, Session.CAREER_SAVE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _car(ids: Array, model := "vortek_stinger_gt") -> CarBuild:
	var b := CarBuild.stock(CarCatalog.get_model(model))
	for id in ids:
		assert_eq(b.install(PartCatalog.equivalent(PartCatalog.get_part(id), b.model)), "", id)
	if b.parts.has("power_adder"):
		b.tune.boost_psi = float(b.effects().boost_max_psi) * 0.8
		b.tune.afr = b.best_afr()
		b.tune.ignition_adv_deg = b.best_adv()
		b.apply_clamp()
	return b


func _spec(kind: int, at_m := 0.0, strength := 1.0, b: CarBuild = null) -> CarSpec:
	var s := (b if b != null else _car([])).to_spec()
	if kind != Trouble.NONE:
		Mishap.put(s, kind, at_m, strength)
	return s


## A whole pass; `foot` changes what the driver does: called with the run and the input.
func _drive(s: CarSpec, foot := Callable(), finish := Timeslip.QUARTER_M) -> DragRun:
	var run := DragRun.new(s, ChristmasTree.TreeType.PRO, 3)
	run.finish_m = finish
	var ai := AiDriver.new(AiProfile.get_profile("champ"), 5)
	var guard := 0
	while run.phase != DragRun.Phase.FINISHED and guard < 120 * 90:
		var i := ai.input_for(run)
		if foot.is_valid():
			foot.call(run, i)
		run.step(i, DT)
		guard += 1
	return run


static func _flat_out(run: DragRun, i: RunInput) -> void:
	if run.phase == DragRun.Phase.RUNNING:
		i.throttle = 1.0


func _et(run: DragRun) -> float:
	return run.timeslip.et_s() if run.timeslip.is_complete() else INF


func _said(run: DragRun) -> Array:
	return run.data_log.events.map(func(e): return e.text)


# --- on the road --------------------------------------------------------------------

func test_a_car_without_one_is_the_same_as_ever():
	var s := _spec(Trouble.NONE)
	assert_null(CarSim.new(s).trouble)
	var other := _spec(Trouble.ENGINE, 9999.0)  # one that never comes changes nothing either
	var a := _drive(s)
	var b := _drive(other)
	assert_eq(a.timeslip.et_s(), b.timeslip.et_s())
	assert_eq(a.data_log.rpm, b.data_log.rpm)
	assert_eq(Trouble.without(s), s, "not even a copy")


func test_a_burst_tyre_wants_the_foot_off():
	var clean := _drive(_spec(Trouble.NONE))
	var calm := _drive(_spec(Trouble.TYRE, 250.0))
	var flat := _drive(_spec(Trouble.TYRE, 250.0), _flat_out)
	assert_true(calm.timeslip.is_complete(), "it still rolls over the line")
	assert_between(_et(calm) - _et(clean), 0.15, 2.0)
	assert_eq(calm.car.trouble.spins, 0)
	assert_gt(flat.car.trouble.spins, 0, "it came round")
	assert_gt(_et(flat), _et(calm) + 0.3)
	assert_has(_said(calm), "A tyre burst")
	assert_true(_said(flat).any(func(t): return "came round" in t))


func test_overheated_tyres_burst_and_others_do_not():
	var s := _spec(Trouble.TYRE, 200.0, 0.5)  # only from 30 °C over
	assert_false(_drive(s).car.trouble.on)
	var run := DragRun.new(s, ChristmasTree.TreeType.PRO, 3)
	run.car.tyre_c = s.tyre_opt_c + s.tyre_window_c + 45.0
	var ai := AiDriver.new(AiProfile.get_profile("champ"), 5)
	while run.phase != DragRun.Phase.FINISHED:
		run.step(ai.input_for(run), DT)
	assert_true(run.car.trouble.on)


func test_an_engine_that_lets_go_ends_the_run():
	var run := _drive(_spec(Trouble.ENGINE, 180.0))
	assert_true(run.car.broken)
	assert_eq(run.disqualified_reason, "Broke: engine")
	assert_between(run.car.distance_m, 180.0, 181.0)
	assert_has(_said(run), "The engine let go")


func test_the_limiter_kills_an_engine_only_if_you_sit_on_it():
	var s := _spec(Trouble.ENGINE, 100.0, 0.6)  # after 1.2 s of it
	assert_false(_drive(s).car.broken)
	var held := _drive(s, func(_run, i): i.shift_up = false)
	assert_true(held.car.broken)


func test_stuck_in_gear_goes_on_in_that_gear():
	var run := _drive(_spec(Trouble.STUCK, 60.0))
	assert_true(run.timeslip.is_complete())
	assert_lt(run.car.gear, run.car.spec.gear_count())
	assert_has(_said(run), "Stuck in gear %d" % run.car.gear)
	assert_gt(_et(run), _et(_drive(_spec(Trouble.NONE))) + 0.3)
	var late := _drive(_spec(Trouble.STUCK, 401.0))
	assert_false(late.car.trouble.on, "nobody wanted another gear: nothing happened")


func test_without_the_turbo_the_engine_goes_on():
	var b := _car(QUICK)
	var run := _drive(_spec(Trouble.TURBO, 120.0, 1.0, b))
	assert_true(run.timeslip.is_complete())
	var clean := _drive(_spec(Trouble.NONE, 0.0, 1.0, b))
	gut.p("turbo: %.2f s at %.0f km/h, without it %.2f at %.0f" % [_et(clean), Units.kmh(clean.timeslip.mph()), _et(run), Units.kmh(run.timeslip.mph())])
	assert_gt(_et(run), _et(clean) + 0.2)
	assert_lt(run.timeslip.mph(), clean.timeslip.mph() - 8.0)
	var d := run.data_log
	var before := 0.0
	var after := 0.0
	for i in d.size():
		if d.distance_m[i] > 121.0:
			after = maxf(after, d.boost_psi[i])
		else:
			before = maxf(before, d.boost_psi[i])
	assert_gt(before, 5.0, "it was there before")
	assert_eq(after, 0.0)
	assert_has(_said(run), "The turbo failed: no boost")


func test_a_fouled_plug_takes_one_cylinder():
	for at in [["vortek_stinger_gt", 8], ["kanzai_shiro", 4], ["corvara_pulce", 2]]:
		var b := _car([], at[0])
		var s := _spec(Trouble.PLUG, 0.0, 0.3, b)
		Mishap._cylinders(s, b.model.id)
		assert_almost_eq(s.mishap_strength, 1.0 / at[1], 0.001, at[0])
		var t := Trouble.new(s)
		t.on = true
		assert_almost_eq(t.torque(s, 4000.0, 1), s.engine_torque_at(4000.0) * (1.0 - 1.0 / at[1]), 0.5)
	var eighth := _spec(Trouble.PLUG, 0.0, 0.125)
	assert_between(_et(_drive(eighth)) - _et(_drive(_spec(Trouble.NONE))), 0.2, 1.5)


func test_a_dead_engine_starts_when_you_hold_the_throttle():
	var s := _spec(Trouble.NO_START, 0.0, 1.0)
	var run := DragRun.new(s, ChristmasTree.TreeType.PRO, 1)
	assert_eq(run.start_left_s, Trouble.CRANK_MOST_S, "six seconds at most")
	for i in 240:
		run.step(RunInput.make(0.0, false), DT)
	assert_eq(run.start_left_s, Trouble.CRANK_MOST_S, "nothing happens by itself")
	assert_eq(run.car.engine_rpm, 0.0)
	for i in 120:
		run.step(RunInput.make(0.2, true), DT)  # a light foot is enough, and no burnout with a dead engine
	assert_true(run.cranking)
	assert_eq(run.burnout_s, 0.0)
	assert_eq(run.front_m, DragRun.START_FRONT_M)
	for i in 120 * 5 + 2:
		run.step(RunInput.make(1.0, false), DT)
	assert_eq(run.start_left_s, 0.0)
	assert_true(run.car.trouble.on)
	assert_gte(run.car.engine_rpm, s.idle_rpm)
	assert_almost_eq(_et(_drive(s)), _et(_drive(_spec(Trouble.NONE))), 0.02, "after that the car is fine")


func test_the_rival_waits_a_moment_and_then_goes():
	var specs: Array[CarSpec] = [_spec(Trouble.NO_START, 0.0, 1.0), _spec(Trouble.NONE)]
	var race := MultiRace.new(specs, ChristmasTree.TreeType.PRO, 2)
	assert_eq(race.arm_timeout_s, MultiRace.ARM_TIMEOUT_S + Trouble.RIVAL_WAITS_S)
	var a := AiDriver.new(AiProfile.get_profile("champ"), 1)
	var b := AiDriver.new(AiProfile.get_profile("champ"), 2)
	while not race.is_finished():
		race.step([a.input_for(race.lanes[0]), b.input_for(race.lanes[1])] as Array[RunInput], DT)
	assert_true(race.lanes[0].timeslip.is_complete(), "enough time for who holds the key")
	race = MultiRace.new(specs, ChristmasTree.TreeType.PRO, 2)
	b = AiDriver.new(AiProfile.get_profile("champ"), 2)
	while not race.is_finished():
		race.step([RunInput.make(0.0, false), b.input_for(race.lanes[1])] as Array[RunInput], DT)
	assert_eq(race.lanes[0].disqualified_reason, "Didn't stage")
	assert_true(race.lanes[1].timeslip.is_complete())


func test_a_slipping_clutch_bites_again_after_a_shift():
	var s := _spec(Trouble.CLUTCH, 15.0, 0.8)
	var clean := _drive(_spec(Trouble.NONE))
	var run := _drive(s)
	assert_true(run.car.trouble.on)
	assert_false(run.car.trouble.slipping)
	assert_between(_et(run) - _et(clean), 0.02, 1.5)
	var ahead := 0.0
	var car := CarSim.new(s)
	for i in 900:
		car.step(RunInput.make(1.0, i < 60), DT)
		if car.trouble.slipping:
			ahead = maxf(ahead, car.engine_rpm - car._rpm_for(car.gear))
	assert_gt(ahead, 700.0, "the revs run away from the wheels")
	assert_lt(car.engine_rpm, s.rev_limiter_rpm + 1.0)
	assert_true(car.trouble.slipping, "as long as nobody shifts")
	for i in 40:
		car.step(RunInput.make(0.0, false), DT)
	assert_false(car.trouble.slipping, "or lifts")


func test_a_snapped_axle_stands_at_the_line():
	var run := _drive(_spec(Trouble.AXLE, 1.0))
	assert_eq(run.disqualified_reason, "Broke: axle")
	assert_lt(run.car.distance_m, 1.5)


func test_an_animal_wants_a_moment_of_your_foot():
	var clean := _et(_drive(_spec(Trouble.NONE)))
	var calm := _drive(_spec(Trouble.ANIMAL, 130.0, 1.0))
	var flat := _drive(_spec(Trouble.ANIMAL, 130.0, 1.0), _flat_out)
	var lucky := _drive(_spec(Trouble.ANIMAL, 130.0, 0.1), _flat_out)
	gut.p("animal: lifting costs %.2f s, swerving %.2f s" % [_et(calm) - clean, _et(flat) - clean])
	assert_between(_et(calm) - clean, 0.05, 0.45)
	assert_between(_et(flat) - clean, 0.35, 0.8, "about half a second")
	assert_gt(_et(flat), _et(calm))
	assert_almost_eq(_et(lucky), clean, 0.0001, "sometimes it is quick enough by itself")
	assert_has(_said(flat), "You had to swerve")


func test_on_a_strip_it_holds_the_start():
	var s := _spec(Trouble.ANIMAL, -1.0, 0.0)
	var run := DragRun.new(s, ChristmasTree.TreeType.PRO, 1)
	run.car.tyre_c = 70.0
	var ai := AiDriver.new(AiProfile.get_profile("champ"), 1)
	while run.tree == null:
		run.step(ai.input_for(run), DT)
	assert_gte(run.time_s, Trouble.HOLD_LEAST_S)
	assert_lt(run.car.tyre_c, 68.0, "the tyres cool meanwhile")
	var race := MultiRace.new([s, s] as Array[CarSpec], ChristmasTree.TreeType.PRO, 2)
	var two := [AiDriver.new(AiProfile.get_profile("champ"), 1), AiDriver.new(AiProfile.get_profile("champ"), 2)]
	while race.tree == null:
		race.step([two[0].input_for(race.lanes[0]), two[1].input_for(race.lanes[1])] as Array[RunInput], DT)
	assert_gte(race.time_s, Trouble.HOLD_LEAST_S)
	assert_almost_eq(_et(_drive(s)), _et(_drive(_spec(Trouble.NONE))), 0.02, "and nothing else")


# --- how often ----------------------------------------------------------------------

func _worn(ids: Array) -> CarBuild:
	var b := _car(ids)
	b.km = 160000
	for slot in b.parts:
		b.wear[slot] = 85.0
	b.tune.boost_psi = float(b.effects().get("boost_max_psi", 0.0))
	b.apply_clamp()
	return b


func test_the_rates():
	var fresh := [_car([]), _car(SENSIBLE), _car([], "kanzai_shiro"), _car([], "brennwald_stark")]
	var sum := 0.0
	for b in fresh:
		var c := Mishap.chance(b)
		sum += c
		gut.p("fresh %s: 1 in %.0f" % [b.model.id, 1.0 / c])
		assert_between(1.0 / c, 100.0, 230.0, b.model.id)
	assert_between(fresh.size() / sum, 130.0, 200.0, "about one in 150, a little less for a car straight from the factory")
	var old := _worn(QUICK)
	gut.p("worn and pushed: 1 in %.1f  %s" % [1.0 / Mishap.chance(old), Mishap.chances(old)])
	assert_between(1.0 / Mishap.chance(old), 6.5, 10.0, "about one in 8")
	var dice := RandomNumberGenerator.new()
	dice.seed = 1
	for at in [[fresh[1], 60000], [old, 8000]]:
		var risk := Mishap.risk(at[0])
		var n := 0
		for i in at[1]:
			var one := CarSpec.new()
			Mishap.roll(one, risk, Timeslip.QUARTER_M, dice)
			n += int(one.mishap > 0.0 and (one.mishap_strength >= 1.0 or not int(one.mishap) in [Trouble.TYRE, Trouble.ENGINE]))
		gut.p("rolled: 1 in %.1f" % (float(at[1]) / maxi(1, n)))
		assert_almost_eq(float(n) / at[1], Mishap.chance(at[0]), Mishap.chance(at[0]) * 0.15, "the dice do what is promised")


func test_every_cause_counts():
	var b := _car(QUICK)
	var usual := Mishap.chances(b)
	for at in [["tyres", "tyre"], ["short_block", "engine"], ["gearbox", "stuck"], ["power_adder", "turbo"], ["clutch", "clutch"], ["differential", "axle"], ["ignition", "plug"]]:
		b.wear = {at[0]: 90.0}
		assert_gt(Mishap.chances(b)[at[1]], usual[at[1]] * 1.3, at[1])
	b.wear = {}
	var s := b.to_spec()
	s.knock_room = -2.0
	assert_gt(Mishap.chances(b, s).engine, usual.engine + 0.01, "knocking")
	assert_gt(Mishap.chances(b, null, {"limiter_s": 2.0}).engine, usual.engine, "the limiter")
	assert_gt(Mishap.chances(b, null, {"overheat": 40.0}).tyre, usual.tyre + 0.02, "overheated tyres")
	assert_gt(Mishap.chances(b, null, {"air": -5.0}).no_start, usual.no_start * 2.0, "a cold night")
	assert_gt(Mishap.chances(b, null, {"launches": 8}).clutch, usual.clutch, "launch after launch")
	var strong := _car(QUICK + ["drag_4spd", "spool_diff"])
	assert_lt(Mishap.chances(strong).axle, usual.axle, "better parts hold")
	assert_lt(Mishap.chances(strong).stuck, usual.stuck)
	b.tune.afr = 10.6
	assert_gt(Mishap.chances(b).plug, usual.plug * 1.5, "too much fuel")


func test_only_what_the_car_has_can_break():
	var volt := Mishap.chances(_car([], "nordvik_volt"))
	for k in ["engine", "turbo", "plug", "no_start"]:
		assert_false(volt.has(k), k)
	assert_false(Mishap.chances(_car([])).has("turbo"))
	assert_false(Mishap.chances(_car(["auto_6"])).has("clutch"))


# --- fair -----------------------------------------------------------------------------

func _event(b: CarBuild, seed := 5) -> RaceEvent:
	var ev := RaceEvent.heads_up(RaceEvent.human_entrant("You", b), RaceEvent.ai_entrant(AiProfile.get_profile("veteran")), seed)
	ev.mishaps = 1.0
	return ev


## The same event many times over, each with its own dice: what your lane and the rival's got.
func _many(b: CarBuild, n: int, change := Callable()) -> Array:
	var ev := _event(b)
	var mine := ev.race_spec(0)
	var theirs := ev.race_spec(1)
	var out := []
	for i in n:
		ev.seed = i
		ev.animal_rolled = false
		ev.animal = {}
		if change.is_valid():
			change.call(ev)
		mine.mishap = 0.0
		theirs.mishap = 0.0
		Mishap.before_race(ev, [0, 1], [mine, theirs] as Array[CarSpec])
		out.append([int(mine.mishap), mine.mishap_at_m, mine.mishap_strength, int(theirs.mishap), theirs.mishap_at_m, theirs.mishap_strength])
	return out


func test_none_in_the_lesson_or_the_first_two_races():
	var b := _worn(QUICK)
	Session.start_career("normal", 3)
	for mode in ["first", "second", "lesson", "later"]:
		Session.career.records.sums.races = {"first": 0, "second": 1}.get(mode, 2)
		Session.lesson = mode == "lesson"
		var n := _many(b, 300).filter(func(r): return r[0] > 0 or r[3] > 0).size()
		for i in 100:
			b.km += 2
			var s := CarSpec.new()
			s.gear_ratios = PackedFloat32Array([3.0, 2.0, 1.0])
			s.torque_curve = PackedVector2Array([Vector2(1000, 300), Vector2(6000, 300)])
			Mishap.before_run(s, b, 400.0, {}, false, true)
			n += int(s.mishap > 0.0)
		if mode == "later":
			assert_gt(n, 30)
		else:
			assert_eq(n, 0, mode)


func test_rivals_have_them_as_a_well_kept_car():
	var n := _many(_worn(QUICK), 12000).filter(func(r): return r[3] > 0 and r[3] != Trouble.ANIMAL).size()
	assert_between(12000.0 / n, 105.0, 170.0)


func test_animals_come_to_everybody_once_in_25_nights():
	var all := _many(_car([]), 5000, func(ev): ev.on_road = true)
	var seen := all.filter(func(r): return r[0] == Trouble.ANIMAL)
	assert_between(5000.0 / seen.size(), 20.0, 31.0)
	for r in seen:
		assert_eq(r.slice(0, 3), r.slice(3), "the same for both")
		assert_gt(r[1], 0.0)
	for r in _many(_car([]), 500):
		assert_true(r[0] != Trouble.ANIMAL or r[1] < 0.0, "on a strip it holds the start")
	for r in _many(_car([]), 500, func(ev): ev.animals = false):
		assert_ne(r[0], Trouble.ANIMAL, "none in a tunnel")


func test_the_setting_and_hardcore():
	assert_eq(Mishap.share(), 1.0)
	Settings.breakdowns = 1
	assert_eq(Mishap.share(), Mishap.RARE)
	Settings.breakdowns = 0
	assert_eq(Mishap.share(), 0.0)
	Session.start_career("hardcore", 3)
	assert_eq(Mishap.share(), 1.0)
	assert_eq(Mishap.setting(), 2)
	Mishap.enabled = false
	assert_eq(Mishap.share(), 0.0, "the other tests want peace")


func test_the_settings_screen():
	var was := FileAccess.get_file_as_string(Settings.PATH) if FileAccess.file_exists(Settings.PATH) else ""
	var s := SettingsScreen.new()
	add_child_autofree(s)
	s.show_page("races")
	s.boxes["Rare"].pressed.emit()
	assert_eq(Settings.breakdowns, 1)
	Settings.breakdowns = 2
	Settings.load_from()
	assert_eq(Settings.breakdowns, 1, "it is kept")
	if was == "":
		DirAccess.remove_absolute(Settings.PATH)
	else:
		SafeFile.write(Settings.PATH, was)


func test_starting_over_does_not_change_the_dice():
	Session.start_career("normal", 3)
	Session.career.records.sums.races = 9
	var b := _worn(QUICK)
	for i in 40:
		b.km += 2
		var one := b.to_spec()
		var two := b.to_spec()
		Mishap.before_run(one, b, 400.0, {}, true, true)
		Mishap.before_run(two, b, 400.0, {}, true, true)
		assert_eq([one.mishap, one.mishap_at_m, one.mishap_strength], [two.mishap, two.mishap_at_m, two.mishap_strength])


func test_a_stake_is_lost_by_losing_only():
	# Who breaks down loses like anybody who doesn't finish; a breakdown that still wins costs nothing more.
	var specs: Array[CarSpec] = [_spec(Trouble.NONE), _spec(Trouble.ENGINE, 50.0)]
	var race := AiDriver.simulate(specs, [AiProfile.get_profile("rookie"), AiProfile.get_profile("champ")] as Array[AiProfile], 1, ChristmasTree.TreeType.PRO)
	assert_eq(race.results()[0].lane, 0)
	assert_eq(race.results()[1].reason, "Broke: engine")


# --- afterwards -------------------------------------------------------------------------

func _after(kind: int, b: CarBuild, at_m := 60.0, strength := 1.0) -> String:
	var run := _drive(_spec(kind, at_m, strength, b))
	assert_eq(Mishap.of(run), kind)
	return Mishap.after(b, run)


func test_what_each_leaves_behind():
	for at in [[Trouble.TYRE, "burst_tyre", "tyres"], [Trouble.ENGINE, "blown_engine", "short_block"], [Trouble.STUCK, "broken_gearbox", "gearbox"],
			[Trouble.TURBO, "dead_turbo", "power_adder"], [Trouble.PLUG, "fouled_plug", "ignition"], [Trouble.AXLE, "snapped_axle", "differential"]]:
		var b := _car(QUICK)
		var fine := b.to_spec()
		var say := _after(at[0], b, 2.0 if at[0] == Trouble.AXLE else 60.0)
		assert_string_contains(say, "Service", at[1])
		assert_true(b.has_fault(at[1]), at[1])
		assert_true(b.faults.filter(func(f): return f.id == at[1])[0].diagnosed, "you were there")
		assert_gt(float(b.wear.get(at[2], 0.0)), 29.0 if at[0] != Trouble.PLUG else -1.0, at[1])
		var now := b.to_spec()
		match at[0]:
			Trouble.TYRE:
				assert_lt(now.tyre_grip, fine.tyre_grip * 0.8)
			Trouble.STUCK:
				assert_gt(now.shift_time_s, fine.shift_time_s * 1.7)
			Trouble.TURBO:
				assert_eq(now.boost_psi, 0.0)
			Trouble.PLUG:
				assert_almost_eq(now.torque_at(4500.0) / fine.torque_at(4500.0), 0.875, 0.02)
			_:
				assert_gte(now.break_at_m, 0.0)
		b.replace_part(at[2])
		assert_false(b.has_fault(at[1]), "a new one fixes it")
	var b := _car([])
	_after(Trouble.CLUTCH, b, 15.0, 0.5)
	assert_eq(b.wear.clutch, Mishap.CLUTCH_WEAR)
	assert_true(b.faults.is_empty())
	_after(Trouble.ANIMAL, b, 130.0)
	assert_true(b.faults.is_empty())
	_after(Trouble.NO_START, b)
	assert_true(b.faults.all(func(f): return f.id == "ignition_coil" and not f.diagnosed), "nothing, or something to find")


func test_nothing_happened_nothing_is_left():
	var b := _car([])
	var run := _drive(_spec(Trouble.STUCK, 401.0, 1.0, b))
	assert_eq(Mishap.after(b, run), "")
	assert_true(b.faults.is_empty() and b.wear.is_empty())


func test_they_never_come_by_themselves():
	assert_eq(FaultCatalog.all().size(), 12)
	for id in [Mishap.TYRE_FAULT, Mishap.ENGINE_FAULT, Mishap.GEARBOX_FAULT, Mishap.TURBO_FAULT, Mishap.PLUG_FAULT, Mishap.AXLE_FAULT]:
		assert_true(FaultCatalog.get_fault(id).earned, id)
		for k in FaultCatalog.get_fault(id).effects:
			assert_has(Fault.EFFECT_KEYS, k)


func test_it_is_saved():
	var b := _car(QUICK)
	_after(Trouble.ENGINE, b)
	b.add_fault(Mishap.PLUG_FAULT, 0.0)
	var back := CarSave.parse(JSON.parse_string(JSON.stringify(CarSave.to_dict(b, Livery.new()))))
	assert_eq(back.faults.map(func(f): return f.id), b.faults.map(func(f): return f.id))
	assert_eq(float(back.wear.short_block), 100.0)
	assert_ne(Mishap.refusal(back), "")


func _garage() -> Node:
	var g: Node = load("res://src/garage/garage.tscn").instantiate()
	g.scene_changer = func(_p): pass
	add_child_autofree(g)
	return g


func test_a_ruined_engine_with_no_money_is_no_end():
	Session.start_career("normal", 3)
	var c := Session.career
	c.money = 0
	Mishap._known(Session.build, Mishap.ENGINE_FAULT)
	Session.build.wear["short_block"] = 100.0
	var g := _garage()
	await wait_process_frames(2)
	assert_string_contains(g.test_drive(Timeslip.QUARTER_M), "ruined")
	assert_string_contains(c.start_night("test", "harlan_dragway"), "ruined")
	g.open_window("service")
	await wait_process_frames(1)
	var patch: Array = g._service_box.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Patch it up"))
	assert_eq(patch.size(), 1)
	assert_string_contains(g.replace_part("short_block"), "Not enough money")
	patch[0].pressed.emit()
	assert_eq(Mishap.refusal(Session.build), "")
	assert_eq(c.money, 0)
	assert_eq(c.loan, 0)
	assert_eq(float(Session.build.wear.short_block), Mishap.PATCH_WEAR, "nearly worn out")
	assert_lte(c.hours_left, 0.01, "a whole day's work")
	assert_eq(g.patch_part("short_block"), "Nothing to patch up there")


func test_cleaning_the_plugs_is_cheap():
	Session.start_career("normal", 3)
	Mishap._known(Session.build, Mishap.PLUG_FAULT)
	var money := Session.career.money
	var hours := Session.career.hours_left
	var g := _garage()
	await wait_process_frames(2)
	g.open_window("service")
	assert_string_contains(g.clean_plugs(), "Cleaned")
	assert_eq(Session.career.money, money - Mishap.PLUGS_PRICE)
	assert_almost_eq(Session.career.hours_left, hours - 0.5, 0.001)
	assert_false(Session.build.has_fault(Mishap.PLUG_FAULT))


# --- what is said -------------------------------------------------------------------------

func test_the_car_gives_signs():
	assert_true(Mishap.sign_of(_car(SENSIBLE)).is_empty(), "a good car keeps quiet")
	for at in [["gearbox", "The gearbox is whining"], ["tyres", "The tyres are worn thin"], ["clutch", "The clutch smells burnt"], ["short_block", "The engine rattles"]]:
		var b := _car([])
		b.wear[at[0]] = 98.0
		assert_eq(Mishap.sign_of(b).get("text", ""), at[1])
	var b := _car(QUICK)
	var s := b.to_spec()
	s.knock_room = -3.0
	assert_eq(Mishap.sign_of(b, s).text, Mishap.KNOCK_SIGN)
	b = _car([])
	b.wear["ignition"] = 95.0
	assert_eq(Mishap.sign_of(b).text, Mishap.SIGNS.plug)
	b.tune.afr = 10.6
	assert_eq(Mishap.sign_of(b).text, Mishap.SOOT_SIGN)
	assert_eq(Mishap.odds_text(0.02), "about 1 run in 50")


func test_a_blower_is_called_one():
	var b := _car(["roots_blower"])
	var run := _drive(_spec(Trouble.TURBO, 60.0, 1.0, b))
	assert_has(_said(run), "The blower failed: no boost")
	assert_eq(Mishap.after(b, run), "Renew the blower: see Service")
	assert_eq(Mishap.named("The turbo fails", _car(QUICK).to_spec()), "The turbo fails")


func test_everything_has_its_words_and_sounds():
	for kind in Mishap.KEYS:
		for list in [Mishap.BANNERS, Mishap.RIVALS, Mishap.LAMPS, Mishap.DO]:
			assert_true(list.has(kind), Mishap.KEYS[kind])
		assert_true(Mishap.SIGNS.has(Mishap.KEYS[kind]) and Mishap.MAY.has(Mishap.KEYS[kind]))
	for id in MishapShow.SOUNDS.values() + ["starter", "bark"]:
		assert_true(ResourceLoader.exists(Sound.FX + id + ".wav"), id)
	# What goes on the slip fits on its paper.
	var lines := Mishap.SIGNS.values() + Mishap.DO.values() + [Mishap.KNOCK_SIGN, Mishap.SOOT_SIGN, "The turbo failed: no boost", "A fouled plug: one cylinder missing", "The car came round: foot off next time"]
	for l in lines:
		assert_lte(PixelSkin.font().get_string_size(" " + l, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x, TimeslipPanel.SIZE.x - 12.0, l)
	assert_has(Glossary.PAGES.map(func(p): return p[0]), "mishaps")


func test_the_animals():
	var seen := {}
	for id in Trouble.ANIMALS:
		for f in RoadAnimal.FRAMES:
			var img := RoadAnimal.draw(id, f)
			var n := 0
			for y in img.get_height():
				for x in img.get_width():
					n += int(img.get_pixel(x, y).a > 0.0)
			assert_gt(n, 60, id)
			seen[img.get_data().hex_encode().hash()] = true
	assert_eq(seen.size(), Trouble.ANIMALS.size() * RoadAnimal.FRAMES, "each runs")


# --- in the race ---------------------------------------------------------------------------

func _race() -> Node:
	var r: Node = load(RACE).instantiate()
	r.scene_changer = func(_p): pass
	add_child_autofree(r)
	r.set_physics_process(false)
	return r


func _play(r: Node) -> void:
	var ai := AiDriver.new(AiProfile.get_profile("veteran"), 5)
	r.human_input_override = func(run): return ai.input_for(run)
	var guard := 0
	while not (r._human_done and (r.race == null or r._results_shown)) and guard < 120 * 90:
		if r.race == null:
			r._step_solo()
		else:
			r._step_event()
		r._update_views()
		guard += 1
	for i in 60:
		r._update_views()


func test_every_kind_on_a_test_drive():
	Session.save_path = SAVE
	for seat in [false, true]:
		Settings.driver_view = seat
		for kind in Mishap.KEYS.keys() + [Trouble.ANIMAL]:
			Session.build = _car(QUICK)
			Session.test_drive_m = Timeslip.QUARTER_M
			Mishap.next = {"kind": kind, "at_m": {Trouble.AXLE: 1.0, Trouble.CLUTCH: 10.0, Trouble.NO_START: 0.0, Trouble.PLUG: 0.0}.get(kind, 80.0), "strength": 1.0}
			var r := _race()
			assert_true(Mishap.next.is_empty(), "used up")
			_play(r)
			var name: String = Mishap.KEYS.get(kind, "animal")
			assert_eq(Mishap.of(r.run), kind, name)
			assert_has(r.mishaps.told, Mishap.banner(kind, r.run.car.spec) if Mishap.BANNERS.has(kind) else "A dog! Let go of THROTTLE (W)", name)
			var slip: Array = r.timeslip_panel.lines()
			assert_true(slip.any(func(l): return l.strip_edges() == r.run.data_log.events[0].text), name)
			if kind != Trouble.ANIMAL:
				assert_has(slip, " " + Mishap.DO[kind], name)
				assert_eq(Session.advice, Mishap.DO[kind])
			assert_lte(slip.size(), TimeslipPanel.max_lines(), name)
			assert_eq(Session.last_log, r.run.data_log, "the run log says the same")
			if r.run.timeslip.is_complete():
				assert_true(Session.build.notebook[-1].wrong.has(r.run.data_log.events[0].text), "and so does the notebook")
			r.queue_free()
			await wait_process_frames(1)


func test_over_the_line_while_it_comes_round():
	Session.save_path = SAVE
	Session.build = _car([])
	Mishap.next = {"kind": Trouble.TYRE, "at_m": 330.0, "strength": 1.0}
	var r := _race()
	var ai := AiDriver.new(AiProfile.get_profile("veteran"), 5)
	r.human_input_override = func(run):
		var i := ai.input_for(run)
		_flat_out(run, i)
		return i
	var turned := false
	while not r._human_done:
		r._step_solo()
		r._update_views()
		turned = turned or r.car_view.scale.x < 0.0
	assert_true(turned, "it was seen from behind for a moment")
	for i in 600:
		r._update_views()
	assert_eq(r.car_view.scale.x, r.car_view.scale.y, "it stands straight in the end")
	assert_eq(r.cockpit.yaw, 0.0)


func test_a_rival_that_breaks_is_told():
	Session.save_path = SAVE
	var ev := _event(_car([]))
	ev.mishaps = 0.0
	Session.build = ev.entrants[0].build
	Session.event = ev
	var r := _race()
	var theirs: CarSim = r.race.lanes[1].car
	Mishap.put(theirs.spec, Trouble.ENGINE, 50.0, 1.0)
	theirs.trouble = Trouble.new(theirs.spec)
	_play(r)
	assert_has(r.mishaps.told, Mishap.RIVALS[Trouble.ENGINE] % AiProfile.get_profile("veteran").display_name)
	assert_eq(ev.human_place(), 1, "who gets there wins")
	assert_eq(Session.advice, "")


func test_a_ruined_car_does_not_go_again():
	Session.save_path = SAVE
	Session.build = _car([])
	Mishap.next = {"kind": Trouble.ENGINE, "at_m": 40.0, "strength": 1.0}
	var r := _race()
	_play(r)
	var run: DragRun = r.run
	r.restart()
	assert_eq(r.run, run, "still the same one")
	assert_string_contains(r.overlay.banner(), "ruined")
	r.queue_free()
	# In a series the other one drives alone, and you don't have to push yours to the line.
	var ev := RaceEvent.best_of_3(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 4)
	Session.event = ev
	r = _race()
	assert_eq(r.run.disqualified_reason, "The car is ruined")
	_play(r)
	assert_eq(ev.wins, [0, 1] as Array[int])


func test_fouled_plugs_are_cleaned_in_the_pits():
	Session.save_path = SAVE
	Session.build = _car([])
	var ev := RaceEvent.best_of_3(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 4)
	Session.event = ev
	Mishap.next = {"kind": Trouble.PLUG}
	var r := _race()
	_play(r)
	assert_true(Session.build.has_fault(Mishap.PLUG_FAULT))
	r.pit_open()
	var b: Array = r._pit_panel.find_children("*", "Button", true, false).filter(func(x): return x.text == "Clean the plugs")
	assert_eq(b.size(), 1)
	b[0].pressed.emit()
	assert_false(Session.build.has_fault(Mishap.PLUG_FAULT))
	assert_eq(ev.waited_min, EngineHeat.WAIT_STEP_MIN, "it takes its time")


func test_a_sign_is_on_the_slip():
	Session.save_path = SAVE
	Session.build = _car([])
	Session.build.wear["gearbox"] = 97.0
	var r := _race()
	r.run.car.trouble = null
	r.run.car.spec.mishap = 0.0
	_play(r)
	assert_has(r.timeslip_panel.lines(), " The gearbox is whining")


func test_the_dog_on_the_strip():
	Session.save_path = SAVE
	Mishap.next = {"kind": Trouble.ANIMAL, "at_m": -1.0, "strength": 0.0}
	var r := _race()
	r._update_views()
	assert_true(r.mishaps.is_animal_out())
	assert_has(r.mishaps.told, "A %s on the track. The crew is chasing it" % Trouble.animal(-1.0))
	_play(r)
	assert_false(r.mishaps.is_animal_out())
	assert_true(r.run.timeslip.is_complete())


func test_service_shows_what_is_near():
	Session.start_career("normal", 3)
	Session.build.wear["gearbox"] = 97.0
	var g := _garage()
	await wait_process_frames(2)
	g.open_window("service")
	await wait_process_frames(1)
	var words: Array = g._service_box.find_children("*", "Label", true, false).map(func(l): return l.text)
	assert_has(words, "The gearbox sticks")
	assert_true(words.any(func(w): return w.begins_with("about 1 run in ")))
	Settings.breakdowns = 0
	g._refresh()
	await wait_process_frames(1)
	words = g._service_box.find_children("*", "Label", true, false).map(func(l): return l.text)
	assert_false(words.has("The gearbox sticks"))


# --- friends -----------------------------------------------------------------------------------

func test_it_travels_with_the_car():
	var s := _spec(Trouble.CLUTCH, 33.3, 0.456)
	var d: Dictionary = NetProtocol.decode(NetProtocol.encode({"t": "x", "car": NetProtocol.spec_to_dict(s)})).car
	var back := NetProtocol.spec_from_dict(d)
	assert_eq([back.mishap, back.mishap_at_m, back.mishap_strength], [s.mishap, s.mishap_at_m, s.mishap_strength])
	assert_almost_eq(_et(_drive(back)), _et(_drive(s)), 0.000001)
	for bad in [["mishap", 12.0], ["mishap_at_m", 99999.0], ["mishap_strength", 2.0], ["mishap", "x"]]:
		var wrong := d.duplicate(true)
		wrong[bad[0]] = bad[1]
		assert_null(NetProtocol.spec_from_dict(wrong), bad[0])
	for f in ["mishap", "mishap_at_m", "mishap_strength"]:
		d.erase(f)
	assert_null(NetProtocol.spec_from_dict(d), "a car over the network is complete")
	NetProtocol.fill_old(d)
	assert_eq(NetProtocol.spec_from_dict(d).mishap, 0.0)
	assert_eq(Mishap.clean_risk({"tyre": 99, "engine": -3, "nonsense": 1, "stuck": "x", "cylinders": 6}), {"tyre": Mishap.MOST * 2.0, "engine": 0.0, "cylinders": 6})
	assert_eq(Mishap.clean_risk(null), {})


func _room(breakdowns, risk := {}) -> Loopback:
	var lb := Loopback.new(3)
	lb.join(1, "Ana", _car([]).to_spec())
	lb.join(2, "Rui", _car([]).to_spec())
	for p in [1, 2]:
		lb.send(p, {"t": "set_car", "car": NetProtocol.spec_to_dict(_car([]).to_spec()), "risk": risk})
	var msg := {"t": "create_room", "format": "heads_up", "size": 2}
	if breakdowns != null:
		msg["breakdowns"] = breakdowns
	lb.send(1, msg)
	lb.send(2, {"t": "join_room", "room": lb.room().id})
	return lb


func test_friends_see_the_same_and_the_host_decides():
	var all := {"engine": Mishap.MOST * 2.0, "axle": Mishap.MOST * 2.0}
	var n := 0
	for i in 16:
		var lb := _room(2, all)
		lb.lobby.rng.seed = i
		lb.send(1, {"t": "start_room"})
		lb.tick()
		var one: NetRace = lb.clients[1].race
		var two: NetRace = lb.clients[2].race
		for k in 2:
			assert_eq(one.lanes[k].car.spec.mishap, two.lanes[k].car.spec.mishap)
			assert_eq(one.lanes[k].car.spec.mishap_at_m, two.lanes[k].car.spec.mishap_at_m)
			n += int(one.lanes[k].car.spec.mishap in [float(Trouble.ENGINE), float(Trouble.AXLE)])
	assert_between(n, 3, 18, "never more than three in ten")
	for off in [0, null]:
		for i in 6:
			var lb := _room(off, all)
			lb.lobby.rng.seed = i
			lb.send(1, {"t": "start_room"})
			lb.tick()
			assert_eq(lb.clients[1].race.lanes[0].car.spec.mishap + lb.clients[1].race.lanes[1].car.spec.mishap, 0.0)


func test_a_friends_car_breaks_on_your_screen_too():
	var lb := _room(0)
	lb.send(1, {"t": "start_room"})
	lb.tick()
	for c in lb.clients.values():
		var car: CarSim = c.race.lanes[0].car
		Mishap.put(car.spec, Trouble.ENGINE, 60.0, 1.0)
		car.trouble = Trouble.new(car.spec)
	assert_true(lb.run_until(func(): return lb.is_done(1) and lb.is_done(2), 60.0))
	assert_true(lb.clients[2].race.lanes[0].car.broken, "seen from the other car")
	assert_eq(RemoteRun.new(_spec(Trouble.NO_START), ChristmasTree.TreeType.PRO, 1).start_left_s, Trouble.CRANK_MOST_S)
	var far := RemoteRun.new(_spec(Trouble.NO_START), ChristmasTree.TreeType.PRO, 1)
	far.apply({"f": -1.2, "v": 0.0, "w": 0.0, "sp": false, "n": false, "p": 0})
	assert_eq(far.start_left_s, 0.0, "a friend's car that moves is running")
	assert_string_contains(str(lb.last_results(2).rows[1].text), "engine")


func test_a_car_cannot_bring_its_own_luck():
	var lb := _room(0)
	lb.send(1, {"t": "set_car", "car": NetProtocol.spec_to_dict(_spec(Trouble.TURBO, 1.0))})
	assert_eq(lb.lobby.players[1].car.mishap, 0.0)


func test_the_ladder_keeps_what_the_car_can_do():
	var run := _drive(_spec(Trouble.CLUTCH, 15.0, 0.2))
	assert_true(run.timeslip.is_complete())
	var g := Ghost.from_run(run, Livery.new())
	if not g.is_empty():  # a red light leaves no ghost
		assert_eq(float(g.car.mishap), 0.0)
		assert_true(Hall.is_plausible(g))


func test_what_the_game_sends():
	Session.start_career("normal", 3)
	assert_eq(Mishap.mine(), {}, "a beginner is left in peace by friends too")
	Session.career.records.sums.races = 5
	var mine := Mishap.mine()
	assert_eq(mine.cylinders, 8)
	assert_true(mine.has("tyre") and mine.has("hot") and mine.has("revs"))
	assert_eq(Mishap.clean_risk(JSON.parse_string(JSON.stringify(mine))).size(), mine.size())


# --- a career ------------------------------------------------------------------------------------

func test_a_career_with_breakdowns_goes_on():
	var p := Campaign.new("new", "normal", 4)
	p.run(60)
	gut.p("60 days: %d runs, %s, $%d" % [p.runs_raced, p.mishaps, p.c.money])
	assert_false(p.c.over)
	assert_gte(p.c.day, 60)
	# The worst that can happen: everything ruined, and nothing in the pocket.
	p.c.money = 0
	for id in [Mishap.ENGINE_FAULT, Mishap.AXLE_FAULT]:
		Mishap._known(p.build, id)
	p.run(p.c.day + 8)
	assert_eq(Mishap.refusal(p.build), "", "it runs again within a few days")
