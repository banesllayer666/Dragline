extends GutTest
## Clear and usable for everybody: the focus is never lost and never looks like the choice, nothing hides below an edge, the dials
## fit the car, and what has to be held can also be pressed once (the screens review of 0.18).

const GARAGE := "res://src/garage/garage.tscn"
const RACE := "res://src/race/race.tscn"
const DT := 1.0 / 120.0

var _settings := ""


func before_each():
	_settings = FileAccess.get_file_as_string(Settings.PATH) if FileAccess.file_exists(Settings.PATH) else ""


func after_each():
	for a in KeyBinds.ACTIONS:
		Input.action_release(a)
	KeyBinds.reset()
	KeyBinds.on_pad = false
	if _settings == "":
		if FileAccess.file_exists(Settings.PATH):
			DirAccess.remove_absolute(Settings.PATH)
	else:
		SafeFile.write(Settings.PATH, _settings)
	Settings.language = ""
	Settings.breakdowns = 2
	Settings.brake_once = false
	Settings.hints = false
	Lang.apply()
	TranslationServer.set_locale("en")
	Mishap.next = {}
	Session.event = null
	Session.career = null
	Session.venue_id = ""
	Session.test_drive_m = 0.0
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _garage() -> Node:
	var g: Node = load(GARAGE).instantiate()
	g.scene_changer = func(_p): pass
	add_child_autofree(g)
	return g


func _career() -> Career:
	DayEvents.enabled = false
	Settings.hints = false
	Session.start_career("normal", 7)
	Session.career.money = 20000
	return Session.career


func _pt() -> void:
	Settings.language = "pt_PT"
	Lang.apply()


func _button(g: Node, begins: String) -> Button:
	for b in g.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.is_queued_for_deletion() and b.text.begins_with(begins):
			return b
	return null


# --- the focus ----------------------------------------------------------------------------

func test_a_choice_in_the_settings_keeps_the_focus():
	var s := SettingsScreen.new()
	add_child_autofree(s)
	for at in [["races", "Rare"], ["races", "Off"], ["races", "Realistic"], ["language", "pt_PT"], ["language", "en"], ["language", "again"]]:
		s.show_page(at[0])
		await wait_process_frames(2)
		s.boxes[at[1]].grab_focus()
		s.boxes[at[1]].pressed.emit()
		await wait_process_frames(3)
		var now := get_viewport().gui_get_focus_owner()
		assert_not_null(now, "%s: the keyboard still stands somewhere" % at[1])
		assert_eq(now, s.boxes[at[1]], "%s: on what was pressed" % at[1])


func test_the_focus_does_not_look_like_the_choice():
	var on := PixelSkin.button_box("focus")
	var chosen := PixelSkin.button_box("pressed")
	assert_ne(on.border_color, chosen.border_color)
	assert_gt(_contrast(on.border_color, PixelSkin.C_ASPHALT), 7.0)
	assert_gte(on.expand_margin_left, 2.0, "a dark gap keeps it off green and red buttons")
	assert_gt(_contrast(chosen.bg_color, PixelSkin.C_ACCENT), 4.5, "the words on the chosen one")
	assert_gt(chosen.bg_color.get_luminance(), PixelSkin.button_box("disabled").bg_color.get_luminance())


static func _contrast(a: Color, b: Color) -> float:
	var x := a.srgb_to_linear().get_luminance() + 0.05
	var y := b.srgb_to_linear().get_luminance() + 0.05
	return maxf(x, y) / minf(x, y)


func test_a_question_that_ran_out_leaves_the_button_as_it_was():
	var box := VBoxContainer.new()
	add_child_autofree(box)
	var b := Kit.ask(Kit.button(box, "Sign up", func(): pass, true), "Really? Press again", func(): pass)
	var was := b.get_theme_color("font_color")
	b.pressed.emit()
	assert_eq(b.text, "Really? Press again")
	for t in b.get_children():
		if t is Timer:
			t.timeout.emit()
	assert_eq(b.text, "Sign up")
	assert_eq(b.get_theme_color("font_color"), was, "dark on green, not pale")


# --- nothing below the edge ------------------------------------------------------------------

func test_the_challenge_button_is_in_the_window_for_every_stake():
	var c := _career()
	c.midnight = true
	for pt in [false, true]:
		if pt:
			_pt()
		var g := _garage()
		for v in ["mill_road", "harlan_dragway"]:
			Session.venue_id = v
			g.rival_id = "rookie"
			for s in g.STAKES:
				g.stake_pick = s
				g.open_window("rival")
				await wait_process_frames(3)
				var b := _button(g, "Challenge")
				assert_not_null(b)
				var r := b.get_global_rect()
				assert_lte(r.end.y, g.WINDOW.end.y, "%s %s %s" % [v, s, "pt" if pt else "en"])
				var money := g.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree() and l.text == "if you lose")
				assert_eq(money.size(), 1)
				assert_lte(money[0].get_global_rect().end.y, b.get_global_rect().position.y, "what you can lose is in view too")
		g.queue_free()
		await wait_process_frames(1)


func test_every_slot_is_in_view():
	_career()
	var g := _garage()
	g.open_window("parts")
	await wait_process_frames(3)
	var l: ItemList = g._slot_select
	assert_eq(l.item_count, Part.SLOTS.size())
	for i in l.item_count:
		assert_lte(l.get_item_rect(i).end.y, l.size.y, l.get_item_text(i))
	assert_false(l.get_v_scroll_bar().visible)
	var seen := {}
	for i in l.item_count:
		l.select(i)
		seen[g._current_slot()] = true
	assert_eq(seen.size(), Part.SLOTS.size(), "each is there once")
	g._refresh_parts()
	assert_string_contains(l.get_item_text(PartText.ORDER.find("wheelie_bars")), "none", "said, not only grey")
	assert_true(g._fit_button.disabled, "nothing is picked yet")
	g.show_slot("tyres")
	g._refresh_parts()
	for i in g._part_list.item_count:
		if g._part_list.get_item_text(i).begins_with("Fitted"):
			g._part_list.select(i)
	g._refresh_part_info()
	assert_eq(g._current_slot(), "tyres")


func test_the_dyno_says_where_the_notebook_is():
	_career()
	var g := _garage()
	await wait_process_frames(1)
	var t: Array = g.place_view.things.filter(func(x): return x.id == "dyno")
	assert_string_contains(t[0].hint, "notebook")
	for b in g.place_view.buttons:
		assert_ne(b.accessibility_name, "", "every thing has a name for who hears the screen")


func test_a_tune_from_the_notebook_can_be_taken_back():
	_career()
	for et in [12.5, 12.9]:
		Session.build.tune.launch_rpm = 4000.0 + 100.0 * roundf(et * 10.0 - 120.0)
		var run := DragRun.new(Conditions.standard().apply(Session.build.to_spec()), ChristmasTree.TreeType.PRO, 2)
		var ai := AiDriver.new(AiProfile.get_profile("rookie"), 2)
		while run.phase != DragRun.Phase.FINISHED:
			run.step(ai.input_for(run), DT)
		Notebook.write(Session.build, run, Conditions.standard(), "mill_road", 3)
	Session.build.tune.launch_rpm = 6100.0  # never run
	var g := _garage()
	g.open_window("dyno", "notebook")
	for i in [1, 0]:  # two in a row: yours are still the ones from before both
		g._notebook.pick(i)
		g._notebook.use_tune()
		assert_ne(Session.build.tune.launch_rpm, 6100.0)
	await wait_process_frames(2)
	var b := _button(g, "Put mine back")
	assert_not_null(b)
	b.pressed.emit()
	assert_eq(Session.build.tune.launch_rpm, 6100.0)
	await wait_process_frames(2)
	assert_null(_button(g, "Put mine back"))
	assert_not_null(get_viewport().gui_get_focus_owner())


func test_the_tune_page_says_what_a_number_does():
	_career()
	var g := _garage()
	g.open_window("tune", "main")
	for f in g._spins:
		g._tell_tune(f)
		assert_ne(g._tune_help.text, g.TUNE_HELP_START, f)
	await wait_process_frames(2)
	assert_lte(g._tune_help.get_global_rect().end.y, g.WINDOW.end.y)
	g.show_section("tune", "advanced")
	assert_false(g._tune_help.visible)


func test_the_glossary_moves_without_a_mouse():
	var s := Glossary.new()
	add_child_autofree(s)
	s.show_page(0)
	await wait_process_frames(3)
	var e := InputEventAction.new()
	e.action = "ui_right"
	e.pressed = true
	s._input(e)
	assert_gt(s._scroll.scroll_vertical, 0)
	e.action = "ui_left"
	s._input(e)
	assert_eq(s._scroll.scroll_vertical, 0)


func test_a_starter_pressed_twice_leads_on():
	var s := StarterScreen.new()
	add_child_autofree(s)
	await wait_process_frames(2)
	s.cards[2].grab_focus()
	assert_eq(s.picked, 2)
	s.cards[2].pressed.emit()
	assert_eq(get_viewport().gui_get_focus_owner(), s.take)


func test_the_pits_numbers_take_a_gamepad():
	var box := VBoxContainer.new()
	add_child_autofree(box)
	var sb := SpinBox.new()
	sb.max_value = 100.0
	sb.step = 5.0
	box.add_child(sb)
	await wait_process_frames(1)
	sb.get_line_edit().grab_focus()
	var at := get_viewport().gui_get_focus_owner()
	assert_eq(at, sb.get_line_edit())
	var pad := PadStep.new()
	pad.advance(at, 1, DT)
	pad.advance(at, 1, DT)
	assert_eq(sb.value, 5.0, "one press, one step")
	pad.advance(at, 0, DT)
	pad.advance(at, -1, DT)
	assert_eq(sb.value, 0.0)
	for i in 120:
		pad.advance(at, 1, DT)
	assert_gt(sb.value, 20.0, "held, it runs")
	Session.event = RaceEvent.best_of_3(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile("regular")), 5)
	var r := _race()
	r.run.disqualify("Forfeit")
	var n := 0
	while not r._results_shown and n < 6000:
		r._step_event()
		n += 1
	r.pit_open()
	await wait_process_frames(2)
	var fields := 0
	for c in r._pit_panel.find_children("*", "SpinBox", true, false):
		c.get_line_edit().grab_focus()
		assert_eq(get_viewport().gui_get_focus_owner(), c.get_line_edit(), c.prefix)
		fields += 1
	assert_gt(fields, 2)


# --- the dials ----------------------------------------------------------------------------------

func _race() -> Node:
	var r: Node = load(RACE).instantiate()
	r.scene_changer = func(_p): pass
	add_child_autofree(r)
	r.set_physics_process(false)
	return r


func test_the_rev_counter_goes_as_far_as_the_engine():
	for m in CarCatalog.all():
		if m.is_electric():
			continue
		var s := CarBuild.stock(m).to_spec()
		var top := Hud.rev_top(s)
		assert_gte(top, s.rev_limiter_rpm, m.id)
		assert_lt(s.shift_light_rpm / top, 0.98, "%s: there is red to see" % m.id)
		var f := Hud.rev_figures(top)
		assert_gt(f.size(), 4, m.id)
		assert_gt(f[-1] * 1000.0, top * 0.7, "%s: figures up to the end" % m.id)
	assert_eq(Hud.rev_top(CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt")).to_spec()), 8000.0)


func test_the_captions_leave_the_thermometer_free():
	_pt()
	var r := _race()
	var font := PixelSkin.font("strong")
	for tree in [ChristmasTree.TreeType.PRO, ChristmasTree.TreeType.FLAG]:
		r.run.tree_type = tree
		for s in ["Burnout: THROTTLE (%s) + TRANSBRAKE (%s) until the tyres are in the green", "Full THROTTLE (%s). Let go of TRANSBRAKE (%s) when the flag drops"]:
			var t := Lang.t(s % ["W", "Space"])
			var c: Rect2 = r.hud.caption_rect(font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x, 37.0)
			assert_gte(c.position.x, r.hud.clear_x(), t)
			assert_lte(c.end.x, 480.0, t)


func test_the_gear_window_says_shift():
	var r := _race()
	r.run.phase = DragRun.Phase.RUNNING
	r.run.car.engine_rpm = r.run.car.spec.shift_light_rpm
	assert_true(r.hud.shift_now())
	r.run.car.gear = r.run.car.spec.gear_count()
	assert_false(r.hud.shift_now(), "there is no next one")


# --- what has to be held --------------------------------------------------------------------------

func _press(a: String, r: Node) -> RunInput:
	Input.action_press(a)
	var i: RunInput = r.read_input()
	Input.action_release(a)
	r.read_input()
	return i


func test_one_press_holds_the_transbrake():
	var s := SettingsScreen.new()
	add_child_autofree(s)
	s.show_page("races")
	assert_false(Settings.brake_once, "held, as it always was")
	s.boxes["Press once"].pressed.emit()
	Settings.brake_once = false
	Settings.load_from()
	assert_true(Settings.brake_once, "it is kept")
	var r := _race()
	await wait_physics_frames(2)
	assert_false(r.read_input().transbrake)
	assert_true((_press("transbrake", r)).transbrake)
	assert_true(r.read_input().transbrake, "it holds by itself")
	assert_string_contains(r.hud._hint(), "THROTTLE")
	assert_false((_press("transbrake", r)).transbrake, "and the next one lets go")
	_press("transbrake", r)
	r.start_new_run(5)
	assert_false(r.read_input().transbrake, "a new run begins without it")
	_press("transbrake", r)
	r.run.phase = DragRun.Phase.RUNNING
	assert_false(r.read_input().transbrake, "under way it is off")
	Settings.brake_once = false
	Input.action_press("transbrake")
	assert_true(r.read_input().transbrake)
	Input.action_release("transbrake")
	assert_false(r.read_input().transbrake)


## A whole pass the way somebody plays it who can hold one thing at a time.
func test_a_whole_pass_with_one_key_at_a_time():
	Settings.brake_once = true
	var r := _race()
	var held := ""
	var most := 0
	var n := 0
	var lit := false
	_press("transbrake", r)
	while r.run.phase != DragRun.Phase.FINISHED and n < 120 * 60:
		var run: DragRun = r.run
		var gas := true
		var brake := false
		match run.phase:
			DragRun.Phase.STAGING:
				if run.car.tyre_state() >= 0 and r.hud.brake_on:
					gas = false
					brake = true
			DragRun.Phase.STAGED:
				gas = false
				brake = not r.hud.brake_on
			DragRun.Phase.TREE:
				brake = run.time_s >= run.tree.green_time_s() and not lit
				lit = lit or brake
			DragRun.Phase.RUNNING:
				gas = true
		for a in [["throttle", gas], ["transbrake", brake]]:
			if a[1]:
				Input.action_press(a[0])
			else:
				Input.action_release(a[0])
		run.step(r.read_input(), DT)
		await wait_physics_frames(1)
		if run.phase == DragRun.Phase.RUNNING:
			break
		n += 1
	assert_eq(r.run.phase, DragRun.Phase.RUNNING, "away")
	if r.run.timeslip != null:
		assert_false(r.run.timeslip.red_light())


func test_pit_and_menu_are_in_the_keys_screen():
	assert_eq(KeyBinds.hint("pit"), "P")
	assert_eq(KeyBinds.hint("menu"), "Esc")
	KeyBinds.on_pad = true
	assert_eq(KeyBinds.hint("pit"), "D-down")
	assert_eq(KeyBinds.hint("menu"), "B")
	var r := _race()
	r._update_views()
	assert_eq(r.buttons.menu.text, "B menu")
	assert_eq(r.buttons.pit.text, "D-down pit stop")
	KeyBinds.on_pad = false
	r._update_views()
	assert_eq(r.buttons.menu.text, "Esc menu")


func test_keys_from_before_still_load():
	var old := KeyBinds.defaults()
	old.erase("pit")
	old.erase("menu")
	old.transbrake = {"key1": KEY_P, "pad": "b1"}  # somebody's own, where the new ones would be
	KeyBinds.from_dict(JSON.parse_string(JSON.stringify(old)))
	assert_eq(KeyBinds.code("transbrake", "pad"), "b1")
	assert_eq(int(KeyBinds.code("transbrake", "key1")), KEY_P)
	assert_null(KeyBinds.code("menu", "pad"), "the new one gives way")
	assert_null(KeyBinds.code("pit", "key1"))
	assert_eq(KeyBinds.hint("menu"), "Esc")
	KeyBinds.reset()
	KeyBinds.clear("menu", "key1")
	var r := _race()
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.physical_keycode = KEY_ESCAPE
	e.pressed = true
	r._input(e)
	assert_not_null(r.menu, "Esc opens it whatever was changed")
	assert_eq(int(KeyBinds._clean("menu", "key1", float(KEY_ESCAPE))), KEY_ESCAPE)
	assert_null(KeyBinds._clean("nos", "key1", float(KEY_ESCAPE)))


# --- an animal: more time for you, the same for them -----------------------------------------------

const PRESENT := {"rookie": [0.4894, 0.2956, 0.1034], "regular": [0.4893, 0.2950, 0.1025], "sharp": [0.4904, 0.2947, 0.1019], "champ": [0.4903, 0.2943, 0.1012]}


func _et(p: String, s: CarSpec) -> float:
	var run := DragRun.new(s, ChristmasTree.TreeType.PRO, 3)
	var ai := AiDriver.new(AiProfile.get_profile(p), 5)
	var n := 0
	while run.phase != DragRun.Phase.FINISHED and n < 120 * 60:
		run.step(ai.input_for(run), DT)
		n += 1
	return run.timeslip.et_s()


## PRESENT: what it cost them when it was in sight for 1.25 s (measured before that became 1.6).
func test_an_animal_costs_the_others_no_more_than_it_did():
	for p in PRESENT:
		var clean := _et(p, CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt")).to_spec())
		for i in 3:
			var s := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt")).to_spec()
			Mishap.put(s, Trouble.ANIMAL, [40.0, 130.0, 260.0][i], 1.0)
			var lost := _et(p, s) - clean
			gut.p("%s at %d m: %.3f s (was %.3f)" % [p, [40, 130, 260][i], lost, PRESENT[p][i]])
			assert_lte(lost, PRESENT[p][i] + 0.0005, p)
			assert_gt(lost, 0.03, "they still lift")


func test_there_is_time_to_see_it_and_lift():
	for lifts_at in [1.2, 1.5]:
		var s := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt")).to_spec()
		Mishap.put(s, Trouble.ANIMAL, 60.0, 1.0)
		var run := DragRun.new(s, ChristmasTree.TreeType.PRO, 3)
		var ai := AiDriver.new(AiProfile.get_profile("champ"), 5)
		while run.phase != DragRun.Phase.FINISHED:
			var i := ai.input_for(run)
			if run.phase == DragRun.Phase.RUNNING:
				i.throttle = 0.0 if run.car.trouble.animal_seen_s > lifts_at and run.car.trouble.animal_left_s > 0.0 else 1.0
			run.step(i, DT)
		var swerved: bool = run.data_log.events.any(func(e): return "swerve" in e.text)
		assert_eq(swerved, lifts_at > 1.3, "off the throttle %.1f s after it came into sight" % lifts_at)


func test_the_banner_names_the_key():
	var s := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt")).to_spec()
	assert_eq(Mishap.banner(Trouble.TYRE, s), "A TYRE BURST! Let go of THROTTLE (W)")
	assert_eq(Mishap.banner(Trouble.CLUTCH, s), "The clutch slips! Shift up (E)")
	assert_string_contains(Mishap.animal_banner(60.0), "Let go of THROTTLE (W)")
	KeyBinds.on_pad = true
	assert_string_contains(Mishap.animal_banner(60.0), "(RT)")
	for k in Mishap.BANNERS:
		assert_false("%" in Mishap.banner(k, s))


# --- Road Week and grudge night ------------------------------------------------------------------------

func test_no_arrow_leads_nowhere():
	var c := _career()
	c.day = 4
	c.midnight = true
	Session.venue_id = "mill_road"
	var g := _garage()
	g.open_window("grudge")
	await wait_process_frames(2)
	if _button(g, "Make the offer") == null:
		fail_test("no talk")
		return
	for i in 20:
		g.grudge_page._more_start(1)
		g.grudge_page._more_money(1)
	await wait_process_frames(2)
	var on := g.find_children("*", "Button", true, false).filter(func(b): return b.text == ">" and b.is_visible_in_tree() and not b.is_queued_for_deletion())
	assert_eq(on.size(), 2)
	for b in on:
		assert_true(b.disabled, "that is as far as it goes")
