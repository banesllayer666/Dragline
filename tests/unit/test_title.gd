extends GutTest

const TITLE := "res://src/menu/title.tscn"
const GARAGE := "res://src/garage/garage.tscn"

var changed_to: Array[String] = []


func before_each():
	changed_to.clear()
	_clean()
	Session.career = null


func after_each():
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	_clean()


func _clean() -> void:
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _title() -> Node:
	var t = add_child_autofree(load(TITLE).instantiate())
	t.scene_changer = func(path: String): changed_to.append(path)
	return t


func test_continue_disabled_without_career():
	var t := _title()
	assert_true(t.buttons.continue.disabled)
	assert_false(t.buttons.normal.disabled)
	assert_false(t.buttons.sandbox.disabled)


func test_new_career_goes_to_garage():
	var t := _title()
	t.new_career("hardcore")
	assert_not_null(t.starter, "first you choose a car")
	t.starter.chosen.emit("brennwald_kurz")
	assert_eq(Session.build.model.id, "brennwald_kurz")
	t.asking.close()
	assert_not_null(Session.career)
	assert_eq(Session.career.difficulty, "hardcore")
	assert_eq(changed_to, [GARAGE] as Array[String])


func test_sandbox_clears_career():
	Session.start_career("normal", 1)
	var t := _title()
	t.sandbox()
	assert_null(Session.career)
	assert_eq(changed_to, [GARAGE] as Array[String])


func test_continue_loads_career():
	Session.start_career("normal", 1)
	Session.career.spend(123, "x")
	Session.save_build()
	Session.career = null
	var t := _title()
	assert_false(t.buttons.continue.disabled)
	assert_true(t.status_text().contains("Day 1"), t.status_text())
	t.continue_career()
	assert_eq(Session.career.money, 3877)
	assert_eq(changed_to, [GARAGE] as Array[String])


func test_over_career_cannot_continue():
	Session.start_career("hardcore", 1)
	Session.career.over = true
	Session.save_build()
	Session.career = null
	var t := _title()
	assert_true(t.buttons.continue.disabled)
	assert_true(t.status_text().contains("Career over"), t.status_text())
	t.continue_career()
	assert_eq(changed_to.size(), 0)


func test_damaged_save_shown():
	var f := FileAccess.open(Session.CAREER_SAVE, FileAccess.WRITE)
	f.store_string("garbage")
	f.close()
	var t := _title()
	assert_true(t.buttons.continue.disabled)
	assert_true(t.status_text().contains("damaged"), t.status_text())


func test_garage_header_in_career():
	Session.start_career("normal", 1)
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(_p): pass
	assert_eq(g.header_text(), "Day 1 Mon   $4,000   10.0 h left   Normal")
	Session.enter_sandbox()
	var s = add_child_autofree(load(GARAGE).instantiate())
	s.scene_changer = func(_p): pass
	assert_eq(s.header_text(), "Sandbox")


func test_main_scene_is_title():
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), TITLE)
