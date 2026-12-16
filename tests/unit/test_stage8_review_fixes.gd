extends GutTest
## Regression tests for the stage-8 final review findings.

const GARAGE := "res://src/garage/garage.tscn"


func after_each():
	Session.livery = Livery.new()
	Session.driver_look = DriverLook.new()
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Net.disconnect_from_server()
	Net.transport = Callable()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _garage() -> Node:
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(_p): pass
	return g


# 1: every tab button fits on the 480x270 screen
func test_nav_fits_the_screen():
	for career in [true, false]:
		if career:
			Session.start_career("normal", 1)
		else:
			Session.enter_sandbox()
		var g := _garage()
		await wait_process_frames(2)
		# The tabs became things in places: in the garage itself there must be plenty to do, all on the screen.
		var buttons: Array = g.place_view.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.is_queued_for_deletion())
		assert_gt(buttons.size(), 8)
		for b in buttons:
			assert_lte(b.get_global_rect().end.y, 270.0, "%s (career %s)" % [b.text, career])


# 2: a refused change says why and the widgets snap back
func test_style_refusal_shown():
	Session.start_career("normal", 1)
	Session.career.money = 50
	var g := _garage()
	g.select_tab("style")
	g.style_pick("kit", "widebody")
	assert_eq(Session.livery.kit, "stock")
	assert_string_contains(g.style_message, "Not enough money")


# 3: colours show as swatches
func test_colour_rows_have_swatches():
	var g := _garage()
	g.select_tab("style")
	await wait_process_frames(1)
	var picks: Array = g.find_children("*", "OptionButton", true, false).filter(func(o): return o.has_meta("look_field") and o.get_meta("look_field") == "body")
	assert_eq(picks.size(), 1)
	assert_not_null(picks[0].get_item_icon(0))


# 4: the driver portrait on the timeslip
func test_portrait_on_timeslip():
	Session.driver_look.nickname = "Bane"
	var panel: TimeslipPanel = add_child_autofree(TimeslipPanel.new())
	var run := DragRun.new(load("res://data/cars/vortek_stinger_gt.tres"), ChristmasTree.TreeType.PRO, 1)
	run.timeslip = Timeslip.new(0.0, 0.4)
	panel.show_slip(run)
	var dv: Array = panel.find_children("*", "DriverView", true, false)
	assert_eq(dv.size(), 1)
	assert_eq(dv[0].look.nickname, "Bane")


# 5 (spec): rim colour is wheel work
func test_rim_colour_costs_like_wheels():
	Session.start_career("normal", 1)
	var g := _garage()
	g.set_look("rim_color", "f0f0f0")
	assert_eq(Session.career.money, 3500)


# 6: a restyle online is sent to friends
func test_restyle_resent_online():
	var sent: Array[Dictionary] = []
	Net.transport = func(m): sent.append(m)
	Net.receive({"t": "welcome", "id": 3.0})
	sent.clear()
	_garage().set_look("body", "2d6ac8")
	assert_eq(sent.size(), 1)
	assert_eq(sent[0].look.body, "2d6ac8")
