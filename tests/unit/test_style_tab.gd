extends GutTest

const GARAGE := "res://src/garage/garage.tscn"


func after_each():
	Session.livery = Livery.new()
	Session.driver_look = DriverLook.new()
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _garage() -> Node:
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(_p): pass
	return g


func test_style_tab_and_fields_apply():
	var g := _garage()
	g.select_tab("style")
	assert_eq(g.tab, "style")
	assert_eq(g.set_look("body", "2d6ac8"), "")
	assert_eq(g.set_look("kit", "widebody"), "")
	assert_eq(g.set_look("number", 7), "")
	assert_eq(g.set_look("sponsor", "Kanzai Tyres"), "")
	assert_eq(g.set_look("driver_nickname", "Bane"), "")
	assert_eq(g.set_look("driver_helmet", "e0b020"), "")
	assert_eq(Session.livery.body, "2d6ac8")
	assert_eq(Session.livery.kit, "widebody")
	assert_eq(Session.livery.number, 7)
	assert_eq(Session.livery.sponsors, ["Kanzai Tyres"] as Array[String])
	assert_eq(Session.driver_look.nickname, "Bane")
	assert_eq(g.set_look("sponsor", "Kanzai Tyres"), "", "toggles off")
	assert_true(Session.livery.sponsors.is_empty())
	assert_true("\n".join(g.style_lines()).contains("widebody"))


func test_bad_values_refused():
	var g := _garage()
	assert_eq(g.set_look("kit", "rocket"), "Not an option")
	assert_eq(g.set_look("body", "123456"), "Not an option")
	assert_eq(g.set_look("driver_nickname", ""), "Nickname must be 1-16 characters")
	assert_eq(g.set_look("engine", "v12"), "Not an option")


func test_career_costs_hours_and_free_when_unchanged():
	Session.start_career("normal", 1)
	var g := _garage()
	assert_eq(g.set_look("kit", "widebody"), "")
	assert_eq(Session.career.money, 3200)
	assert_eq(Session.career.hours_left, 4.0)
	assert_eq(g.set_look("kit", "widebody"), "")
	assert_eq(Session.career.money, 3200, "same value is free")
	assert_eq(g.set_look("number", 22), "")
	assert_eq(Session.career.money, 3200, "numbers are free")
	Session.career.money = 50
	assert_string_contains(g.set_look("wing", "gt"), "Not enough money")
	assert_eq(Session.livery.wing, "lip")


func test_sandbox_free():
	var g := _garage()
	g.set_look("kit", "drag_lite")
	assert_eq(Session.workshop_money, 0)
