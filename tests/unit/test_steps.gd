extends GutTest
## A new career shows things step by step; a career from before, and "Show everything from the start", have all of it.

var c: Career


func before_each():
	Steps.enabled = true
	Settings.show_all = false
	WorldState.all_open = false  # by the real rules: places one by one
	Session.start_career("normal", 13)
	c = Session.career


func after_each():
	Steps.enabled = false
	Settings.show_all = false
	WorldState.all_open = true
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func test_day_one_has_the_table_and_no_more():
	assert_true(c.steps)
	for thing in ["jobs", "shop", "testdrive", "heads_up", "test", "cams"]:
		assert_true(Steps.has(c, thing), thing)
	for thing in ["bracket", "car_lot", "junkyard", "wide", "grudge", "lanes", "dial_in", "qualifying", "main_event", "sponsors", "staff", "cooling", "electronics", "roadweek"]:
		assert_false(Steps.has(c, thing), thing)
	assert_string_contains(c.start_night("bracket", "harlan_dragway"), "first win")
	assert_false(c._market_parts().any(func(p): return p.slot in ["cooling", "driveshaft", "wheels", "electronics"]))


func test_each_step_opens_and_says_so_once():
	assert_eq(Steps.fresh(c), [])
	c.world.beat("rookie")
	assert_true(Steps.has(c, "bracket"))
	assert_eq(Steps.fresh(c), ["win"])
	assert_eq(Steps.fresh(c), [], "once")
	c.world.beat("regular")
	assert_true(Steps.has(c, "grudge"), "the first street is open")
	for id in ["wildcard", "sharp"]:
		c.world.beat(id)
	assert_true(Steps.has(c, "sponsors"))
	assert_eq(Steps.fresh(c), ["street", "four"])
	c.world.unlocked.append("sundown")
	assert_true(Steps.has(c, "electronics"))
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_true(back.steps)
	assert_eq(back.steps_told, c.steps_told)


func test_careers_from_before_and_the_setting_have_everything():
	var d := c.to_dict()
	d.erase("steps")
	var old := Career.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_false(old.steps)
	assert_true(Steps.has(old, "bracket"))
	assert_eq(Steps.fresh(old), [])
	Settings.show_all = true
	assert_true(Steps.has(c, "roadweek"))
	assert_eq(Steps.fresh(c), [], "nothing to tell")


func test_the_garage_shows_what_is_open():
	var g: Node = load("res://src/garage/garage.tscn").instantiate()
	g.scene_changer = func(_p): pass
	add_child_autofree(g)
	await wait_process_frames(2)
	g.go_to("town")
	g._use_thing({"go": "car_lot"})
	assert_eq(g.place, "town", "the used car lot waits")
	assert_string_contains(g.race_message, "first win")
	Session.venue_id = "harlan_dragway"
	g.open_window("race")
	await wait_process_frames(2)
	assert_false(g._race_rows.bracket.card.visible)
	assert_true(g._race_rows.heads_up.card.visible)
	g.open_window("parts")
	assert_true(g._slot_select.is_item_disabled(Part.SLOTS.find("electronics")))
	c.world.beat("rookie")
	g.rest()
	assert_true(g.news.any(func(n): return n.text.begins_with("New: brackets")), str(g.news))
