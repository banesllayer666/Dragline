extends GutTest
## 0.16, section C: rebound and wheelie bar height, the Advanced page under Tune, and the car's notebook.

const DT := 1.0 / 120.0
const STREET := ["street_cam", "ported_heads", "long_runner", "perf_ignition", "drag_radial", "t61_turbo", "high_flow_fuel", "drag_shocks"]
const RACE := ["stroker_58", "race_cam", "race_heads", "single_plane", "race_fuel", "t76_turbo", "drag_4spd", "spool_diff", "twin_disc",
	"ladder_bar", "drag_struts", "wheelie_bars", "et_slick", "roll_cage"]

var g: Node


func after_each():
	TranslationServer.set_locale("en")
	Settings.language = ""
	Session.career = null
	Session.event = null
	Session.lesson = false
	Session.venue_id = ""
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	for f in [Session.CAREER_SAVE, Session.DEFAULT_SAVE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _car(id: String, parts := []) -> CarBuild:
	var b := CarBuild.stock(CarCatalog.get_model(id))
	for p in parts:
		assert_eq(b.install(PartCatalog.get_part(p)), "", p)
		if p.ends_with("turbo"):
			b.tune.boost_psi = 12.0
	b.apply_clamp()
	return b


func _nights() -> Dictionary:
	var wet := Conditions.standard().street()
	wet.wet = true
	return {"strip": Conditions.standard(), "street": Conditions.standard().street(), "wet": wet}


## Leaving with care, at four launches near each other where this car's tyres still hold on a strip. The quickest launch of all
## sits on the edge of spinning, where a few revs decide and a setting can't be told from luck.
func _careful(b: CarBuild, night: Conditions) -> float:
	var s := night.apply(b.to_spec())
	var sum := 0.0
	for rpm in [3000.0, 3150.0, 3300.0, 3450.0]:
		s.launch_rpm = rpm
		sum += float(Tuner.pass_of(s).et)
	return sum / 4.0


## The quickest over a range of launch revs: more or less grip asks for another launch.
func _quickest(b: CarBuild, night: Conditions) -> float:
	var s := night.apply(b.to_spec())
	var best := INF
	var from := s.launch_rpm
	for i in 11:
		s.launch_rpm = from - 2500.0 + i * 300.0
		best = minf(best, Tuner.pass_of(s).et)
	return best


func _run(b: CarBuild, night: Conditions = null, finish := Timeslip.QUARTER_M) -> DragRun:
	var c := night if night != null else Conditions.standard()
	var run := DragRun.new(c.apply(b.to_spec()), ChristmasTree.TreeType.PRO, 1)
	run.finish_m = finish
	var guard := 0
	while run.phase != DragRun.Phase.TREE and guard < 2000:
		run.step(RunInput.make(1.0, run.phase == DragRun.Phase.STAGED), DT)
		guard += 1
	while run.time_s < run.tree.green_time_s():
		run.step(RunInput.make(1.0, true), DT)
	var bot := BotDriver.new()
	while run.phase != DragRun.Phase.FINISHED and guard < 9000:
		run.step(bot.input_for(run.car), DT)
		guard += 1
	return run


## As it stands in a file: numbers there keep fifteen figures, and nobody minds the order.
func _written(book: Array) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(book)), "", true)


func _open() -> void:
	g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass


func _page(tab: String, page: String) -> void:
	g.select_tab(tab)
	g.show_section(tab, page)
	await wait_process_frames(2)


# --- rebound and bar height ------------------------------------------------------

func test_the_middle_is_exactly_as_before():
	for b in [_car("vortek_stinger_gt"), _car("vortek_stinger_gt", RACE)]:
		var s: CarSpec = b.to_spec()
		assert_eq([s.settle_rate, s.hold_rate, s.bar_height], [1.0, 1.0, 0.5])
		for night in _nights().values():
			var now: CarSpec = night.apply(s)
			var plain := Tuner.pass_of(now)
			# The same car when the new code is told nothing: the track's grip only matters with a setting that isn't 5.
			var old := now.duplicate(true)
			old.track_grip = 1.0
			assert_eq(Tuner.pass_of(old).et, plain.et)
	assert_almost_eq(BotDriver.run_quarter(CarSim.new(_car("vortek_stinger_gt").to_spec()), BotDriver.new()).et, 13.125, 0.05)


func test_settings_become_the_cars_numbers():
	var b := _car("vortek_stinger_gt", ["wheelie_bars"])
	b.tune.front_rebound = 0
	b.tune.rear_rebound = 8
	b.tune.wheelie_bar = 10
	var s := b.to_spec()
	assert_eq([s.settle_rate, s.hold_rate, s.bar_height], [1.5, 1.3, 1.0])
	b.remove("wheelie_bars")
	assert_eq(b.to_spec().bar_height, 0.5, "no bars, nothing to set")
	b.tune.front_rebound = 99
	b.tune.rear_rebound = -4
	assert_eq([b.to_spec().settle_rate, b.to_spec().hold_rate], [0.5, 0.5])


func test_they_travel_to_friends_as_they_are():
	var b := _car("vortek_stinger_gt", RACE)
	for v in 11:
		b.tune.front_rebound = v
		b.tune.rear_rebound = v
		b.tune.wheelie_bar = v
		var s := b.to_spec()
		var back := NetProtocol.spec_from_dict(NetProtocol.decode(NetProtocol.encode({"t": "x", "car": NetProtocol.spec_to_dict(s)})).car)
		assert_eq([back.settle_rate, back.hold_rate, back.bar_height, back.track_grip], [s.settle_rate, s.hold_rate, s.bar_height, 1.0])
	var old := NetProtocol.spec_to_dict(b.to_spec())
	for k in ["settle_rate", "hold_rate", "track_grip", "bar_height"]:
		old.erase(k)
	NetProtocol.fill_old(old)
	assert_eq(NetProtocol.spec_from_dict(old).hold_rate, 1.0, "a ghost from before")


## What the springs want: hard on a strip, gentle on the street, gentler still in the wet, more with sticky tyres.
func test_the_best_setting_moves_with_the_track_and_the_tyres():
	var n := _nights()
	var stock := _car("vortek_stinger_gt").to_spec()
	var slicks := _car("vortek_stinger_gt", RACE).to_spec()
	var want := func(s: CarSpec, night: String) -> float: return CarSim.spring_want(n[night].apply(s)).x
	assert_gt(want.call(stock, "strip"), 0.1)
	assert_lt(want.call(stock, "street"), -0.1)
	assert_lt(want.call(stock, "wet"), want.call(stock, "street"))
	assert_gt(want.call(slicks, "strip"), want.call(stock, "strip"))


func test_soft_in_front_wins_on_a_strip_and_loses_in_the_wet():
	var b := _car("vortek_stinger_gt", STREET + ["roll_bar"])  # or its body twists, and that is what you measure
	assert_lt(Chassis.twist(b), 1.0)
	var n := _nights()
	var et := {}
	for night in ["strip", "wet"]:
		for v in [1, 5, 10]:
			b.tune.front_rebound = v
			et[[night, v]] = _careful(b, n[night])
	gut.p(et)
	assert_lt(et[["strip", 1]], et[["strip", 10]])
	assert_lt(et[["strip", 1]], et[["strip", 5]])
	assert_lt(et[["wet", 10]], et[["wet", 5]])
	assert_lt(et[["wet", 5]], et[["wet", 1]])


## Slicks and a thousand horsepower want the bars low, a street car wants its weight carried, in the wet nobody's nose comes up.
func test_the_best_bar_height_depends_on_the_car_and_the_track():
	var n := _nights()
	var race := _car("vortek_stinger_gt", RACE)
	race.tune.rev_limiter_rpm = 7800.0
	race.tune.shift_light_rpm = 7500.0
	race.tune.boost_psi = 22.0
	race.apply_clamp()
	var street := _car("vortek_stinger_gt", ["street_cam", "drag_radial", "ladder_bar", "wheelie_bars"])
	var et := func(b: CarBuild, night: String, height: int) -> float:
		b.tune.wheelie_bar = height
		return _quickest(b, n[night])
	assert_lt(et.call(race, "strip", 4), et.call(race, "strip", 10))
	assert_lt(et.call(street, "strip", 8), et.call(street, "strip", 1))
	assert_eq(et.call(street, "wet", 10), et.call(street, "wet", 5))


# --- what a part's card says when only the launch is wrong now -----------------------

func test_a_lighter_part_on_an_edgy_launch_says_set_it_again():
	var b := _car("vortek_stinger_gt", STREET + ["roll_bar"])
	var again := "set launch and gearing again: the tyres let go sooner now"
	var wheels := PartCatalog.get_part("forged_wheels")
	var told := 0
	for i in 24:
		b.tune.launch_rpm = 3700.0 + 25.0 * i
		var d := CarStats.with_part(b, wheels)
		var said := CarStats.gains(d)
		if said.has(again):
			told += 1
			assert_eq(said[1], again, "right after what it costs")
			assert_gt(d.after.et, d.before.et)
			assert_gt(d.after.spin, d.before.spin)
	assert_gt(told, 0)
	b.tune.launch_rpm = 3000.0
	assert_false(CarStats.gains(CarStats.with_part(b, wheels)).has(again), "a calm launch takes it")
	# Carbon ones spin up when the boost comes, whatever the launch. Longer gears put it right, as the card says.
	var carbon := CarStats.with_part(b, PartCatalog.get_part("carbon_wheels"))
	assert_true(CarStats.gains(carbon).has(again))
	b.install(PartCatalog.get_part("carbon_wheels"))
	var best := INF
	for i in 8:
		b.tune.final_drive = 3.7 - 0.1 * i
		best = minf(best, Tuner.pass_of(b.to_spec(false)).et)
	assert_lt(best, float(carbon.before.et))


func test_it_says_nothing_when_something_else_is_to_blame():
	var a := {"et": 11.2, "spin": 0.0, "kg": 1500.0, "turns": 150.0, "grip": 1.8, "twist": 0.9}
	var z := a.duplicate()
	z.merge({"et": 11.7, "spin": 0.6, "kg": 1470.0}, true)
	assert_true(CarStats._launch_again(a, z))
	for other in [{"kg": 1500.0}, {"kg": 1520.0}, {"spin": 0.0}, {"et": 11.1}, {"grip": 1.5}, {"twist": 1.2}]:
		var y := z.duplicate()
		y.merge(other, true)
		assert_false(CarStats._launch_again(a, y), str(other))
	z.merge({"kg": 1500.0, "turns": 124.0}, true)
	assert_true(CarStats._launch_again(a, z), "lighter to turn is enough")


# --- the Advanced page -------------------------------------------------------------

func test_it_shows_only_what_the_parts_allow():
	assert_eq(AdvancedPage.offered(_car("vortek_stinger_gt")), ["fuel", "front_rebound", "rear_rebound"] as Array[String])
	var full := _car("vortek_stinger_gt", ["auto_6", "t61_turbo", "race_ecu", "wheelie_bars"])
	assert_eq(AdvancedPage.offered(full), ["stall_rpm", "boost_by_gear", "timing_by_gear", "fuel", "front_rebound", "rear_rebound", "wheelie_bar"] as Array[String])
	full.remove("power_adder")
	assert_false(AdvancedPage.offered(full).has("boost_by_gear"), "no boost, nothing to share out")
	full.install(PartCatalog.get_part("traction_box"))
	assert_true(AdvancedPage.offered(full).has("traction_control"))
	for m in CarCatalog.all():
		var on := AdvancedPage.offered(CarBuild.stock(m))
		assert_eq(on.has("fuel"), not m.is_electric(), m.id)


func test_every_setting_on_the_page_reaches_the_car():
	Session.reset_to_stock()
	_open()
	for id in ["auto_6", "t61_turbo", "race_ecu", "wheelie_bars"]:
		Session.build.install(PartCatalog.get_part(id))
	await _page("tune", "advanced")
	var page: AdvancedPage = g._advanced
	page._rows.stall_rpm.spin.value = 99999.0
	assert_eq(Session.build.tune.stall_rpm, 3600.0, "as far as this box goes")
	page._gears[0].boost.value = 60.0
	page._gears[5].timing.value = 4.0
	assert_almost_eq(Session.build.tune.boost_by_gear[0], 0.6, 1e-5)
	assert_eq(Session.build.tune.timing_by_gear[5], 4.0)
	assert_eq(page.value_of("boost_gear_1"), 60.0)
	page._fuel.item_selected.emit(2)
	assert_eq(Session.build.tune.fuel, 2)
	for f in ["front_rebound", "rear_rebound", "wheelie_bar"]:
		page._rows[f].spin.value = 8.0
		assert_eq(Session.build.tune.get(f), 8)
	assert_true(is_nan(page.value_of("traction_control")))
	Session.build.install(PartCatalog.get_part("traction_box"))
	g._refresh()
	page._rows.traction_control.spin.value = 40.0
	assert_almost_eq(Session.build.tune.traction_control, 0.4, 1e-6)


func test_usual_settings_put_this_page_back_and_nothing_else():
	_open()
	Session.build.install(PartCatalog.get_part("race_ecu"))
	var fresh := Session.build.tune.to_dict()
	g.set_tune("launch_rpm", 4200)
	g.set_tune("timing_gear_2", 7)
	g.set_tune("front_rebound", 1)
	g.set_tune("fuel", 3)
	await _page("tune", "advanced")
	var b: Button = g._panels.tune.find_children("*", "Button", true, false).filter(func(x): return x.text == "Usual settings")[0]
	b.pressed.emit()
	assert_eq(Session.build.tune.front_rebound, 1, "it asks first")
	b.pressed.emit()
	assert_eq(Session.build.tune.launch_rpm, 4200.0)
	fresh.launch_rpm = 4200.0
	assert_eq(Session.build.tune.to_dict(), fresh)


func test_the_tune_page_shows_what_it_did():
	_open()
	await _page("tune", "main")
	assert_true(g._spins.launch_rpm.is_visible_in_tree())
	assert_false(g._advanced._fuel.is_visible_in_tree())
	for f in Tune.ADVANCED:
		assert_false(g._spins.has(f), f)


func test_four_fuels_by_number():
	assert_eq(AdvancedPage.fuels().size(), 4)
	for f in AdvancedPage.fuels():
		for k in ["name", "price", "text"]:
			assert_true(f.has(k))
	assert_eq(AdvancedPage.fuel_name(0), "Pump petrol")
	assert_eq(AdvancedPage.fuels()[0].price, 0)


# --- the notebook --------------------------------------------------------------------

func test_a_pass_is_written_down_with_its_night_and_its_settings():
	var b := _car("vortek_stinger_gt", STREET)
	b.tune.launch_rpm = 4300.0
	var night := _nights().street as Conditions
	night.air_c = 12.0
	var run := _run(b, night)
	Notebook.write(b, run, night, "mill_road", 7)
	var e: Dictionary = b.notebook[0]
	assert_almost_eq(float(e.et), run.timeslip.et_s(), 0.001)
	assert_almost_eq(float(e.s201), run.timeslip.eighth_et_s(), 0.001)
	assert_almost_eq(float(e.s402), float(e.et), 0.001)
	assert_eq([e.day, e.venue, e.air, e.street, e.wet, e.tyre], [7, "mill_road", 12.0, true, false, 35.0])
	assert_eq(Notebook.tune_of(e).launch_rpm, 4300.0)
	assert_eq(NotebookPage.where_text(e), "Day 7, %s" % WorldData.venue("mill_road").display_name)
	Notebook.write(b, _run(b, null, Timeslip.EIGHTH_M), null)
	assert_eq(b.notebook[1].s402, 0.0, "past the line nothing is timed")
	assert_eq(b.notebook[1].finish, Timeslip.EIGHTH_M)


## The owner's rule: what is read is metric.
func test_it_reads_in_metres_and_bar():
	assert_eq(Units.distance(Timeslip.QUARTER_M), "402 m (1/4 mile)")
	assert_eq(Units.distance(Timeslip.HALF_M), "805 m (1/2 mile)")
	assert_almost_eq(Units.kmh(100.0), 160.9, 0.05)
	assert_eq(Notebook.value_text("boost_psi", 14.5), "1.00 bar")
	var b := _car("vortek_stinger_gt", STREET)
	Notebook.write(b, _run(b), null, "test_road")
	assert_true(Notebook.in_short(b.notebook[0]).has("Boost 0.83 bar"), str(Notebook.in_short(b.notebook[0])))
	assert_eq(NotebookPage.where_text(b.notebook[0]), "The airfield road", "a place that is on no map")
	b.notebook[0].finish = Timeslip.MILE_M
	assert_eq(Notebook.clean(b.notebook).size(), 1, "a mile is a distance too")


func test_a_run_on_the_track_lands_in_the_book():
	var race: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	race.scene_changer = func(_p): pass
	race.set_physics_process(false)
	var bot := BotDriver.new()
	race.human_input_override = func(r: DragRun) -> RunInput:
		if r.phase == DragRun.Phase.STAGING:
			return RunInput.make(1.0, false)
		return RunInput.make(1.0, true) if r.phase != DragRun.Phase.RUNNING and (r.tree == null or r.time_s < r.tree.green_time_s()) else bot.input_for(r.car)
	var guard := 0
	while not race._human_done and guard < 6000:
		race._step_solo()
		guard += 1
	assert_eq(Session.build.notebook.size(), 1)
	assert_almost_eq(float(Session.build.notebook[0].et), race.run.timeslip.et_s(), 0.001)


func test_only_what_got_to_the_line():
	var b := _car("vortek_stinger_gt")
	var run := _run(b)
	run.timeslip._crossings.erase(Timeslip.QUARTER_M)
	Notebook.write(b, run, null)
	Notebook.write(b, null, null)
	assert_eq(b.notebook, [])


func test_session_writes_every_pass_but_the_lesson():
	Session.start_career("normal", 5)
	Session.after_run(_run(Session.build), 1, null, "harlan_dragway")
	assert_eq(Session.build.notebook.size(), 1)
	assert_eq(Session.build.notebook[0].day, Session.career.day)
	Session.lesson = true
	Session.after_run(_run(Session.build), 1)
	assert_eq(Session.build.notebook.size(), 1)


func test_it_says_what_went_wrong():
	var b := _car("vortek_stinger_gt")
	var run := _run(b)
	run.data_log.events.append({"t": 1.0, "text": "Misfire above 5000 rpm"})
	for i in 20:
		run.data_log.wheelspin[i] = true
	var wrong := Notebook.went_wrong(run)
	assert_true(wrong.has("Misfire above 5000 rpm"))
	assert_true(wrong.any(func(w): return w.begins_with("Wheelspin for")), str(wrong))
	assert_lte(wrong.size(), Notebook.MAX_WRONG)


func test_what_changed_since_the_pass_before():
	var b := _car("vortek_stinger_gt")
	var run := _run(b)
	Notebook.write(b, run, null)
	Notebook.write(b, run, null)
	assert_eq(Notebook.changes(b.notebook, 0), [] as Array[String])
	assert_eq(Notebook.changes(b.notebook, 1), [] as Array[String])
	b.tune.launch_rpm = 4500.0
	b.tune.front_rebound = 2
	b.tune.fuel = 1
	b.tune.gear_ratios[2] = 1.4
	b.install(PartCatalog.get_part("race_cam"))
	b.remove("nos")
	Notebook.write(b, run, null)
	var said := Notebook.changes(b.notebook, 2)
	assert_true(said.has("Fitted: " + PartCatalog.get_part("race_cam").display_name), str(said))
	assert_true(said.has("Taken off: Nitrous"))
	assert_true(said.has("Launch at: 4500 rpm (was 5500 rpm)"))
	assert_true(said.has("Front rebound: 2 (was 5)"))
	assert_true(said.has("Fuel: Race fuel (was Pump petrol)"))
	assert_true(said.has("Gear 3: 1.40 (was 1.33)"))
	assert_eq(b.notebook.filter(func(e): return e.has("parts")).size(), 1, "only the newest knows all the parts")


func test_sixty_passes_and_the_best_stays():
	var b := _car("vortek_stinger_gt")
	var run := _run(b)
	for i in 75:
		Notebook.write(b, run, null, "", i + 1)
		b.notebook[-1].et = 11.0 if i == 2 else 13.0 + i * 0.001
	assert_eq(b.notebook.size(), Notebook.KEEP)
	assert_eq(b.notebook[0].day, 3, "the best one")
	assert_eq(b.notebook[-1].day, 75)
	assert_eq(b.notebook[Notebook.order(b.notebook, true)[0]].et, 11.0)
	assert_eq(Notebook.order(b.notebook, false)[0], 59)


func test_best_first_keeps_distances_apart():
	var book := [{"finish": Timeslip.EIGHTH_M, "et": 8.0}, {"finish": Timeslip.QUARTER_M, "et": 12.5}, {"finish": Timeslip.QUARTER_M, "et": 12.1}, {"finish": Timeslip.QUARTER_M, "et": 12.9}]
	assert_eq(Notebook.order(book, true), [2, 1, 3, 0])


func test_the_notebook_goes_with_the_car():
	Session.start_career("normal", 5)
	Session.after_run(_run(Session.build), 1, null, "harlan_dragway")
	var mine: Array = Session.build.notebook.duplicate(true)
	Session.career.cars.append(CarSave.to_dict(_car("kanzai_shiro"), Livery.new()))
	assert_eq(Session.drive_car(0), "")
	assert_eq(Session.build.notebook, [], "another car, another book")
	assert_eq(Session.save_build(), OK)
	assert_true(Session.load_career())
	assert_eq(Session.drive_car(0), "")
	assert_eq(_written(Session.build.notebook), _written(mine), "back with its book, through a file")
	assert_eq(_written(Career.clean_car(CarSave.to_dict(Session.build, Session.livery)).notebook), _written(mine))
	assert_eq(CarSave.twin(Session.build).notebook, [], "not with a copy to try things on")


func test_old_and_broken_books():
	var d := CarSave.to_dict(_car("vortek_stinger_gt"), Livery.new())
	assert_false(d.has("notebook"))
	assert_eq(CarSave.parse(d).notebook, [])
	var b := _car("vortek_stinger_gt", STREET)
	Notebook.write(b, _run(b), null, "mill_road", 3)
	var good: Dictionary = b.notebook[0]
	for bad in ["x", 5, null, {}, [null, 3, "a", {}, {"et": "fast"}, {"et": -3.0, "finish": 402.336}, {"et": 12.0, "finish": 77.0}, {"et": NAN, "finish": 402.336}]]:
		d["notebook"] = bad
		assert_eq(CarSave.parse(d).notebook, [], str(bad))
	var odd := good.duplicate(true)
	odd.tune = {"launch_rpm": "high", "afr": INF, "gear_ratios": [1, "two"], "nonsense": 4, "front_rebound": 3.0, "boost_psi": 1e9}
	odd.wrong = [3, "x".repeat(500), {}, "fine", "a", "b", "c"]
	odd.swapped = ["no_such_part", "-nowhere", "race_cam", "-nos", 7]
	odd.venue = 12
	odd.parts = "all"
	d["notebook"] = [odd, good]
	var e: Dictionary = CarSave.parse(d).notebook[0]
	assert_eq(e.tune, {"front_rebound": 3})
	assert_eq(e.swapped, ["race_cam", "-nos"])
	assert_eq(e.venue, "")
	assert_false(e.has("parts"))
	for w in e.wrong:
		assert_lte(w.length(), Notebook.TEXT_LEN)
	assert_eq(_written(Notebook.clean(JSON.parse_string(JSON.stringify(b.notebook)))), _written(b.notebook), "the same after a save")


## A pink slip sends the car over the friends' server, which takes 64 KB at a time.
func test_a_full_book_still_fits_in_a_message():
	var b := _car("vortek_stinger_gt", RACE + ["nos_triple", "race_ecu"])
	var run := _run(b)
	for i in 60:
		b.tune.launch_rpm = 4000.0 + i
		Notebook.write(b, run, null, "harlan_dragway", i, "Somebody With A Name")
		b.notebook[-1].wrong = ["Engine cut out at 123 m", "Wheelspin for 2.2 s", "Front wheels up for 1.4 s", "Shifted too early: 3 times"]
	var bytes := NetProtocol.encode({"t": "accept_stake", "car": CarSave.to_dict(b, Livery.new())}).to_utf8_buffer().size()
	gut.p("a full notebook: %d bytes" % bytes)
	assert_lt(bytes, 60000)


func test_use_this_tune_goes_through_the_clamps():
	var b := _car("vortek_stinger_gt", ["t61_turbo", "race_cam", "wheelie_bars"])
	b.tune.boost_psi = 11.0
	b.tune.rev_limiter_rpm = 7200.0
	b.tune.wheelie_bar = 8
	b.apply_clamp()
	Notebook.write(b, _run(b), null)
	var was := b.tune.to_dict()
	b.tune.boost_psi = 3.0
	b.tune.wheelie_bar = 2
	b.tune.rear_shock = 9
	assert_true(Notebook.use(b, b.notebook[0]))
	for f in was:
		var same: bool = was[f] == b.tune.to_dict()[f] if was[f] is Array else is_equal_approx(was[f], b.tune.get(f))
		assert_true(same, f)
	b.remove("power_adder")
	b.install(PartCatalog.get_part("drag_4spd"))
	assert_false(Notebook.use(b, b.notebook[0]), "not all of it fits this car any more")
	assert_eq(b.tune.boost_psi, 0.0)
	assert_eq(b.tune.gear_ratios.size(), 4)
	assert_eq(b.tune.to_dict(), b.clamped_tune().to_dict())


func test_the_page_beside_the_dyno():
	Session.start_career("normal", 5)  # without a dyno: the notebook needs none
	_open()
	await _page("dyno", "notebook")
	var page: NotebookPage = g._notebook
	assert_true(page._empty.is_visible_in_tree())
	var run := _run(Session.build)
	for i in 3:
		g.set_tune("launch_rpm", 4000 + 500 * i)
		Notebook.write(Session.build, run, null, "harlan_dragway", 2 + i)
		Session.build.notebook[-1].et = [12.5, 12.1, 12.9][i]
	g._refresh()
	await wait_process_frames(2)
	assert_eq(page.lines(), ["12.900 s, 402 m, day 4, changed", "12.100 s, 402 m, day 3, changed", "12.500 s, 402 m, day 2"] as Array[String])
	page.sort_by(true)
	assert_eq(page.shown().et, 12.1)
	page.pick(2)
	assert_eq(page.shown().et, 12.9)
	page.pick(0)
	page.use_tune()
	assert_eq(Session.build.tune.launch_rpm, 4500.0)
	assert_eq(page.shown().et, 12.1, "still the same pass on show")
	await wait_process_frames(2)
	var b: Array = page._page.find_children("*", "Button", true, false)
	assert_eq(b[0].text, "In the car now")
	assert_true(Session.load_career())
	assert_eq(Session.build.tune.launch_rpm, 4500.0, "and saved")


# --- how it looks ------------------------------------------------------------------------

## Nothing sticks out, and every line is whole: in English, and with words a quarter longer.
func test_the_pages_fit_with_everything_fitted():
	Session.start_career("normal", 5)
	for id in ["auto_6", "t61_turbo", "race_ecu", "wheelie_bars", "nos_triple"]:
		Session.build.install(PartCatalog.get_part(id))
	var run := _run(Session.build)
	for i in 12:
		Session.build.tune.launch_rpm = 4000.0 + 100.0 * i
		Session.build.tune.boost_by_gear[i % 6] = 0.5
		Notebook.write(Session.build, run, null, "alpenfeld_airfield", 100 + i, "Somebody With A Name")
	_open()
	for where in [["tune", "main"], ["tune", "advanced"], ["dyno", "main"], ["dyno", "notebook"]]:
		await _page(where[0], where[1])
		for c: Control in g._panels[where[0]].find_children("*", "Control", true, false):
			if not c.is_visible_in_tree() or not (c is Label or c is BaseButton or c is SpinBox or c is ItemList):
				continue
			var r := c.get_global_rect()
			assert_gte(r.position.x, g.AREA.position.x - 1.0, "%s: %s" % [where, c])
			assert_lte(r.end.x, g.AREA.end.x + 1.0, "%s: %s" % [where, c.text if "text" in c else c])
			if c is Label and c.clip_text:
				var need: float = c.get_theme_font("font").get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
				assert_lte(need, r.size.x + 0.5, "cut off: " + c.text)


func test_the_keyboard_gets_to_everything():
	for id in ["auto_6", "t61_turbo", "race_ecu", "wheelie_bars"]:
		Session.build.install(PartCatalog.get_part(id))
	Session.build.notebook = []
	Notebook.write(Session.build, _run(Session.build), null)
	_open()
	await _page("tune", "advanced")
	var stops: Array = g._stops()
	assert_true(stops.has(g._advanced._fuel))
	assert_true(stops.has(g._advanced._gears[5].timing.get_line_edit()))
	await _page("dyno", "notebook")
	assert_true(g._stops().has(g._notebook._list))
	g._notebook._list.grab_focus()
	g._notebook.use_tune()
	await wait_process_frames(2)
	assert_not_null(get_viewport().gui_get_focus_owner(), "the focus isn't lost")


func test_there_is_a_page_about_both():
	var ids := Glossary.PAGES.map(func(p): return p[0])
	for id in ["suspension", "notebook"]:
		assert_true(ids.has(id))
	for id in ["tune/advanced", "dyno/notebook"]:
		assert_eq(Hints.words(id).size(), 2, id)


func test_the_hint_of_a_page_comes_when_the_page_does():
	_open()
	Settings.hints = true
	Settings.hints_seen.assign(["tune", "garage"])
	await _page("tune", "main")
	assert_null(g.get_node_or_null("Hint"))
	g.show_section("tune", "advanced")
	assert_eq(g.get_node("Hint").get_meta("id"), "tune/advanced")
	g.get_node("Hint").got_it()
	assert_true(Settings.hints_seen.has("tune/advanced"))
	Settings.hints = false
	Settings.hints_seen.clear()
