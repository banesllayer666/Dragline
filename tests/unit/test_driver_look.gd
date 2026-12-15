extends GutTest

const GARAGE := "res://src/garage/garage.tscn"


func after_each():
	Session.driver_look = DriverLook.new()
	Session.career = null
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Net.settings = Net.default_settings()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _garage() -> Node:
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(_p): pass
	return g


func test_nickname_is_your_name_in_events():
	Session.driver_look.nickname = "Bane"
	var g := _garage()
	g.start_bracket()
	assert_eq(Session.event.entrants[0].name, "Bane")


func test_header_shows_nickname_in_career():
	Session.start_career("normal", 1)
	Session.driver_look.nickname = "Bane"
	assert_eq(_garage().header_text(), "Bane - Day 1 Mon   $4,000   10.0 h left   Normal")


func test_friends_name_defaults_to_nickname():
	Session.driver_look.nickname = "Bane"
	Net.settings = Net.default_settings()
	assert_eq(_garage().friends_fields().name, "Bane")


func test_portrait_draws_every_style():
	for s in DriverLook.HAIR_STYLES:
		var look := DriverLook.new()
		look.hair_style = s
		var v: DriverView = add_child_autofree(DriverView.new())
		v.look = look
		v.queue_redraw()
	await wait_process_frames(2)
	for c in get_children():
		if c is DriverView:
			assert_gt(c.draw_count, 0)


func test_a_new_career_starts_with_a_fresh_driver():
	Session.driver_look.nickname = "Bane"
	Session.start_career("normal", 1)
	assert_eq(Session.driver_look.nickname, "You")
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)
