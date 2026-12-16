extends GutTest
## "Buttons and letters are very blurry, the UI is not clear" (2026-12-16): sharp type, readable sizes, every page
## within reach, and no button that is dead without a reason.

var g: Node


func before_each():
	Session.start_career("normal", 7)
	Session.career.money = 50000
	Session.career.conditions = Conditions.standard()


func after_each():
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _open() -> void:
	g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass


func test_type_is_drawn_at_the_screens_own_resolution():
	assert_eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items")
	for kind in ["text", "strong", "head"]:
		assert_string_contains(PixelSkin.font(kind).base_font.resource_path, "Barlow")
	assert_true(FileAccess.file_exists("res://art/fonts/OFL.txt"), "the font's licence goes with it")


func test_nothing_is_too_small_to_read():
	_open()
	for t in g.TABS:
		g.select_tab(t)
		await wait_process_frames(1)
		for c: Control in g.find_children("*", "Control", true, false):
			if (c is Label or c is BaseButton) and not c.is_queued_for_deletion():
				assert_gte(c.get_theme_font_size("font_size"), PixelSkin.SMALL, "%s: %s" % [t, c.text if "text" in c else ""])


func test_text_stands_out_from_what_is_behind_it():
	for pair in [[PixelSkin.C_TEXT, PixelSkin.C_STEEL_LIGHT], [PixelSkin.C_DIM, PixelSkin.C_PANEL], [PixelSkin.C_ACCENT, PixelSkin.C_PANEL],
			[PixelSkin.C_BAD, PixelSkin.C_PANEL], [PixelSkin.C_INK, PixelSkin.C_GO], [PixelSkin.C_INK, PixelSkin.C_PAPER]]:
		var a: float = pair[0].srgb_to_linear().get_luminance() + 0.05
		var b: float = pair[1].srgb_to_linear().get_luminance() + 0.05
		assert_gte(maxf(a, b) / minf(a, b), 4.5, "%s on %s" % [pair[0].to_html(), pair[1].to_html()])


func test_every_page_opens_and_only_one_shows():
	_open()
	for t in g.TABS:
		g.select_tab(t)
		for s in g.sections(t):
			g._pages[t].buttons[s].pressed.emit()
			var open: Array = g._pages[t].boxes.keys().filter(func(k): return g._scroll_over(g._pages[t].boxes[k]).visible)
			assert_eq(open, [s], t)


func test_a_race_that_cannot_run_says_why():
	_open()
	for venue in ["harlan_dragway", "mill_road"]:
		for wet in [false, true]:
			Session.career.conditions.wet = wet
			g.select_tab("race")
			g.select_venue(venue)
			for kind in g._race_rows:
				var row: Dictionary = g._race_rows[kind]
				assert_ne(row.what.text, "", kind)
				assert_eq(row.go.disabled, g._race_why(kind) != "", kind)
	Session.career.conditions.wet = false
	g.select_venue("harlan_dragway")
	assert_false(g._race_rows.bracket.go.disabled)
	assert_true(g._race_rows.wide.go.disabled)
	g.select_venue("mill_road")
	assert_true(g._race_rows.bracket.go.disabled)
	assert_false(g._race_rows.wide.go.disabled)


func test_every_kind_of_race_is_on_the_screen_at_once():
	_open()
	g.select_tab("race")
	await wait_process_frames(3)
	for kind in g._race_rows:
		assert_lte(g._race_rows[kind].go.get_global_rect().end.y, 270.0, kind)


func test_a_job_is_three_steps():
	_open()
	g.select_tab("jobs")
	var c := Session.career
	g.accept_job(c.jobs[0].id)
	var f := FaultCatalog.get_fault(c.jobs[0].fault)
	c.job_test(c.jobs[0].id, f.test)
	g._refresh()
	await wait_process_frames(2)
	var fit: Array = g._jobs_box.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Fit a new one"))
	fit[0].pressed.emit()
	assert_true(c.jobs[0].fixed, "the part that is at fault is already picked")


func test_parts_say_what_they_do():
	for p in PartCatalog.all():
		assert_ne(PartText.effects(p), "", p.id)
		assert_false(PartText.slot(p.slot).contains("_"))
		if p.required_tool != "":
			assert_false(PartText.a_tool(p.required_tool).contains("_"))
