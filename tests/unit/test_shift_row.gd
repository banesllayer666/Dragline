extends GutTest
## Perfect shifts in a row: what counts, what is written down, what it says on the slip, and what it never does.

const DT := 1.0 / 120.0


func after_each():
	TranslationServer.set_locale("en")
	Settings.calm = false
	Settings.language = ""
	Session.career = null
	Session.event = null
	Session.lesson = false
	Session.venue_id = ""
	Session.driver_id = ""
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	for f in [Session.CAREER_SAVE, Session.DEFAULT_SAVE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


## "p" perfect, "e" early, "l" late, "o" over-revved, "d" down: a gear change each, from first gear on.
func _log(kinds: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var gear := 1
	for k in kinds:
		var to := gear + (-1 if k == "d" else 1)
		out.append({"time_s": 0.0, "from_gear": gear, "to_gear": to, "rpm": 6000.0, "quality": {"p": "perfect", "e": "early", "l": "late", "o": "over_rev", "d": "down"}[k]})
		gear = to
	return out


func _row(kinds: String) -> Array:
	var r := ShiftRow.of(_log(kinds))
	return [r.now, r.best, r.good, r.of]


## A whole pass, shifting `by` revs past the lamp.
func _run(spec: CarSpec, by := 0.0, finish := Timeslip.QUARTER_M) -> DragRun:
	var run := DragRun.new(spec, ChristmasTree.TreeType.PRO, 3)
	run.finish_m = finish
	var p: AiProfile = AiProfile.get_profile("champ").duplicate()
	p.shift_error_rpm = 0.0
	var d := AiDriver.new(p, 5)
	d.shift_offset_rpm = by
	var guard := 0
	while run.phase != DragRun.Phase.FINISHED and guard < 9000:
		run.step(d.input_for(run), DT)
		guard += 1
	return run


# --- counting ---------------------------------------------------------------------------------------

func test_good_ones_count_up_and_a_miss_starts_over():
	assert_eq(_row(""), [0, 0, 0, 0])
	assert_eq(_row("p"), [1, 1, 1, 1])
	assert_eq(_row("ppp"), [3, 3, 3, 3])
	assert_eq(_row("ppe"), [0, 2, 2, 3])
	assert_eq(_row("ppep"), [1, 2, 3, 4])
	assert_eq(_row("lpp"), [2, 2, 2, 3])
	assert_eq(_row("op"), [1, 1, 1, 2])


func test_up_and_down_again_earns_nothing():
	assert_eq(_row("pdp"), [0, 1, 1, 1], "the same gear a second time isn't another good shift")
	assert_eq(_row("pdpp"), [1, 1, 2, 2])


func test_one_gear_has_nothing_to_count():
	var b := CarBuild.stock(CarCatalog.get_model("nordvik_volt"))
	var run := _run(b.to_spec())
	if run.car.spec.gear_count() == 1:
		assert_eq(ShiftRow.of(run.car.shift_log).of, 0)
		Notebook.write(b, run, null)
		assert_false(b.notebook[-1].has("row"), "and nothing is written about it")
		assert_eq(ShiftRow.words(b.notebook[-1]), "")
	for m in CarCatalog.all():
		if m.is_electric() and CarBuild.stock(m).to_spec().gear_count() == 1:
			assert_eq(ShiftRow.of(_run(CarBuild.stock(m).to_spec()).car.shift_log).of, 0, m.id)
			return


func test_an_automatic_counts_what_you_shifted():
	var b := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))
	assert_eq(b.install(PartCatalog.get_part("auto_6")), "")
	b.apply_clamp()
	var run := _run(b.to_spec())
	var r := ShiftRow.of(run.car.shift_log)
	assert_gt(r.of, 1)
	assert_eq(r.of, run.car.shift_log.size())


# --- kept --------------------------------------------------------------------------------------------

func test_the_notebook_has_the_row():
	var b := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))
	var run := _run(b.to_spec())
	var r := ShiftRow.of(run.car.shift_log)
	assert_gt(r.best, 1)
	Notebook.write(b, run, null)
	assert_eq(b.notebook[-1].row, [r.best, r.good, r.of])
	assert_eq(ShiftRow.words(b.notebook[-1]), "%d of %d good shifts, %d in a row" % [r.good, r.of, r.best])
	Notebook.write(b, run, null, "", 4, "Marisol")
	assert_false(b.notebook[-1].has("row"), "a hired driver's shifts aren't yours")


func test_old_and_broken_notes_load():
	var b := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))
	Notebook.write(b, _run(b.to_spec()), null)
	var good: Dictionary = JSON.parse_string(JSON.stringify(b.notebook[-1]))
	assert_eq(Notebook.clean([good])[0].row, b.notebook[-1].row)
	for bad in [null, "3", [1, 2], [1, 2, "x"], [3, 2, 2], [1, 5, 4], [-1, 0, 1], [0, 0, 0], [1, 1, 500], [NAN, 1, 1]]:
		var e := good.duplicate(true)
		e.row = bad
		var back: Array = Notebook.clean([e])
		assert_eq(back.size(), 1, str(bad))
		assert_false(back[0].has("row"), str(bad))
	good.erase("row")
	assert_false(Notebook.clean([good])[0].has("row"))


func test_records_keep_the_best_row_ever():
	Session.start_career("normal", 3)
	var c := Session.career
	assert_eq(int(c.records.row.n), 0)
	var run := _run(Session.build.to_spec())
	var best: int = ShiftRow.of(run.car.shift_log).best
	var money := c.money
	c.day = 6
	Session.after_run(run, 1, Conditions.standard(), "mill_road")
	assert_eq([int(c.records.row.n), int(c.records.row.day), c.records.row.car, c.records.row.venue], [best, 6, "vortek_stinger_gt", "mill_road"])
	assert_lte(c.money, money, "nobody pays for it")
	c.day = 7
	Session.after_run(run, 1, Conditions.standard(), "mill_road")
	assert_eq(int(c.records.row.day), 6, "the same again isn't more")
	assert_true(Session.load_career())
	assert_eq(int(Session.career.records.row.n), best)
	assert_eq(int(Session.career.records.row.day), 6)


func test_records_of_others_and_of_half_runs_do_not_count():
	Session.start_career("normal", 3)
	var c := Session.career
	Session.after_run(_run(Session.build.to_spec()), 1, Conditions.standard(), "mill_road", "Marisol")
	assert_eq(int(c.records.row.n), 0)
	var half := DragRun.new(Session.build.to_spec(), ChristmasTree.TreeType.PRO, 3)
	var d := AiDriver.new(AiProfile.get_profile("champ"), 5)
	while half.front_m < 200.0:
		half.step(d.input_for(half), DT)
	Session.after_run(half, 1, Conditions.standard(), "mill_road")
	assert_eq(int(c.records.row.n), 0, "it has to get to the line")
	Session.lesson = true
	Session.after_run(_run(Session.build.to_spec()), 1, Conditions.standard(), "mill_road")
	Session.lesson = false
	assert_eq(int(c.records.row.n), 0)


func test_old_and_broken_records_load():
	assert_eq(int(Records.from_dict({}).row.n), 0)
	for bad in [null, 4, {"n": "x"}, {"n": 3}, {"n": -2, "day": 1, "car": "a", "venue": "b"}, {"n": 900, "day": 1, "car": "a", "venue": "b"}]:
		assert_eq(int(Records.from_dict({"row": bad}).row.n), 0, str(bad))
	assert_eq(int(Records.from_dict({"row": {"n": 4.0, "day": 9.0, "car": "a", "venue": "b"}}).row.n), 4)


# --- the point that would have been quicker ---------------------------------------------------------

func test_a_lamp_set_wrong_is_told():
	var b := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))
	b.tune.shift_light_rpm = 5000.0
	b.tune.launch_rpm = 2500.0
	b.apply_clamp()
	var run := _run(b.to_spec())
	gut.p(run.car.shift_log.map(func(s): return [roundi(s.rpm), s.quality]))
	var t := Time.get_ticks_usec()
	var better := ShiftPoint.new(run).better()
	gut.p("worked out in %.1f ms: %s" % [(Time.get_ticks_usec() - t) / 1000.0, better])
	assert_gt(float(better.rpm), 5200.0)
	assert_gt(float(better.gain), ShiftPoint.WORTH_S)
	assert_ne(ShiftPoint.words(run), "")
	# And it is true: driven that way, the car is quicker.
	var quick := _run(b.to_spec(), float(better.rpm) - run.car.spec.shift_light_rpm)
	assert_lt(quick.timeslip.et_s(), run.timeslip.et_s() - ShiftPoint.WORTH_S * 0.5)


func test_it_is_quiet_when_there_is_nothing_to_say():
	var b := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))
	b.tune.shift_light_rpm = 4600.0
	b.apply_clamp()
	assert_eq(ShiftPoint.words(_run(b.to_spec(), 900.0)), "", "the shifts weren't at the lamp: that is said already")
	assert_eq(ShiftPoint.words(null), "")
	var best := Tuner.best(b, Timeslip.QUARTER_M, null, 1)
	b.tune = best.tune
	assert_eq(ShiftPoint.words(_run(b.to_spec())), "", "this lamp is where it should be")


func test_the_race_is_the_same_with_and_without():
	var b := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))
	var run := _run(b.to_spec())
	var et := run.timeslip.et_s()
	var rpm := run.car.spec.shift_light_rpm
	ShiftPoint.new(run).better()
	assert_eq(run.car.spec.shift_light_rpm, rpm)
	assert_eq(_run(b.to_spec()).timeslip.et_s(), et)


func test_bit_by_bit_is_the_same_answer():
	var b := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))
	b.tune.shift_light_rpm = 5000.0
	b.tune.launch_rpm = 2500.0
	b.apply_clamp()
	var run := _run(b.to_spec())
	var slow := ShiftPoint.new(run)
	var steps := 0
	while not slow.is_done():
		slow.work(200)
		steps += 1
	gut.p("%d bits" % steps)
	assert_gt(steps, 5)
	assert_eq(slow.better(), ShiftPoint.new(run).better())


# --- on the screen ------------------------------------------------------------------------------------

func _race() -> Node:
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.set_physics_process(false)
	return scene


## Drives the scene's own run to the line with a good hand.
func _drive(scene: Node, by := 0.0) -> void:
	var p: AiProfile = AiProfile.get_profile("champ").duplicate()
	p.shift_error_rpm = 0.0
	var d := AiDriver.new(p, 5)
	d.shift_offset_rpm = by
	scene.human_input_override = func(run): return d.input_for(run)
	var guard := 0
	while scene.run.phase != DragRun.Phase.FINISHED and guard < 9000:
		scene._step_solo()
		scene._update_views()
		guard += 1


func test_the_race_counts_aloud():
	var scene := _race()
	Sound.asked.clear()
	scene.start_new_run(4)
	_drive(scene)
	var n := int(scene.hud.row.now)
	assert_gt(n, 1)
	assert_eq(Sound.asked.filter(func(s): return s == "row").size(), n, "one sound for each")
	assert_true(scene.hud.yours)
	scene.start_new_run(4)
	assert_eq(int(scene.hud.row.now), 0, "a new run starts from nothing")


func test_a_miss_is_quiet():
	var scene := _race()
	Session.build.tune.shift_light_rpm = 5000.0
	Session.build.tune.launch_rpm = 2500.0
	scene.start_new_run(4)
	Sound.asked.clear()
	_drive(scene, 600.0)
	assert_eq(int(scene.hud.row.now), 0)
	assert_false(Sound.asked.has("row"))


func test_the_sound_rises():
	var last := 0.0
	for n in range(1, 12):
		assert_gt(RaceSound.row_pitch(n), last)
		last = RaceSound.row_pitch(n)
	assert_lt(last, 4.5, "and stays where it can be heard")
	assert_true(ResourceLoader.exists("res://audio/fx/row.wav"))


func test_a_driver_of_yours_is_not_counted_for_you():
	var scene := _race()
	scene.start_new_run(4)
	scene._driver_ai = AiDriver.new(AiProfile.get_profile("champ"), 5)
	Sound.asked.clear()
	_drive(scene)
	assert_false(scene.hud.yours)
	assert_false(Sound.asked.has("row"))


func test_less_flashing_keeps_still():
	var h: Hud = autofree(Hud.new())
	h.row_age = 0.0
	Settings.calm = true
	assert_eq(h.row_size(), h.row_size_at_rest())
	Settings.calm = false
	assert_gt(h.row_size(), h.row_size_at_rest())
	h.row_age = 5.0
	assert_eq(h.row_size(), h.row_size_at_rest())


func test_the_slip_says_it():
	Session.start_career("normal", 3)
	Session.build.tune.shift_light_rpm = 5000.0
	Session.build.tune.launch_rpm = 2500.0
	Session.build.apply_clamp()
	var scene := _race()
	scene.start_new_run(4)
	_drive(scene)
	var told: Array = scene.timeslip_panel.lines().filter(func(l): return l.contains("Shifting at"))
	assert_eq(told.size(), 1)
	assert_false(Session.build.notebook[-1].wrong.any(func(w): return w.contains("Shifting at")), "it isn't something that went wrong")
	for l in scene.timeslip_panel.lines():
		assert_lte(PixelSkin.font().get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x, TimeslipPanel.SIZE.x - 10.0, l)
