extends GutTest

const GARAGE := "res://src/garage/garage.tscn"

var garage: Node


func before_each():
	Session.start_career("normal", 1)
	garage = add_child_autofree(load(GARAGE).instantiate())
	garage.scene_changer = func(_p): pass


func after_each():
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _own(id: String, wear := 0.0, fault := "") -> void:
	Session.career.inventory.append({"part": id, "wear": wear, "fault": fault})


func _count(id: String) -> int:
	return Session.career.inventory.filter(func(i): return i.part == id).size()


func test_refuse_unowned():
	assert_eq(garage.install_part_id("drag_radial"), "You don't own one - buy or order it first")
	assert_eq(Session.build.parts.tyres.id, "street_radial")


func test_refuse_without_tool():
	_own("t61_turbo")
	var day := Session.career.hours_left
	assert_eq(Session.career.fit_hours(PartCatalog.get_part("t61_turbo")), maxf(10.0, PartCatalog.get_part("t61_turbo").install_hours * 3.0), "no lift: a day or more")
	assert_eq(day, Session.career.hours_left)
	Session.career.tools.append("lift")
	assert_eq(garage.install_part_id("t61_turbo"), "")


func test_fit_moves_parts_and_spends_hours():
	_own("drag_radial", 10.0)
	Session.build.wear["tyres"] = 55.0
	Session.build.add_fault("flat_spot", 100.0)
	assert_eq(garage.install_part_id("drag_radial"), "")
	assert_eq(Session.build.parts.tyres.id, "drag_radial")
	assert_eq(Session.build.wear.tyres, 10.0)
	assert_false(Session.build.has_fault("flat_spot"))
	assert_eq(Session.career.hours_left, 9.0, "drag radials take 1 h")
	assert_eq(_count("drag_radial"), 0)
	var old: Array = Session.career.inventory.filter(func(i): return i.part == "street_radial")
	assert_eq(old.size(), 1)
	assert_eq(old[0].wear, 55.0)
	assert_eq(old[0].fault, "flat_spot", "the fault stays with the part")


func test_used_part_fault_arrives_hidden():
	_own("ported_heads", 40.0, "head_gasket")
	garage.install_part_id("ported_heads")
	assert_true(Session.build.has_fault("head_gasket"))
	assert_false(Session.build.faults[0].diagnosed)


func test_no_duplicates_fitting_back_and_forth():
	_own("drag_radial")
	garage.install_part_id("drag_radial")
	garage.install_part_id("street_radial")
	garage.install_part_id("drag_radial")
	assert_eq(_count("drag_radial"), 0)
	assert_eq(_count("street_radial"), 1)
	assert_eq(Session.build.parts.tyres.id, "drag_radial")


func test_short_of_hours_carries_over():
	_own("drag_radial")
	Session.career.use_hours(9.5)
	assert_eq(garage.install_part_id("drag_radial"), "")
	assert_eq(Session.career.carry_hours, 0.5)


func test_remove_optional_part_to_inventory():
	assert_eq(garage.remove_slot("nos"), "")
	assert_false(Session.build.parts.has("nos"))
	assert_eq(_count("nos_single"), 1)
	assert_eq(Session.career.hours_left, 8.5, "half of 3 h")
	assert_ne(garage.remove_slot("tyres"), "")


func test_sandbox_install_still_free():
	Session.enter_sandbox()
	Session.reset_to_stock()
	assert_eq(garage.install_part_id("t61_turbo"), "")
	assert_eq(Session.build.parts.power_adder.id, "t61_turbo")


func test_big_install_runs_into_tomorrow():
	_own("t61_turbo")
	Session.career.tools.append("lift")
	Session.career.use_hours(1.0)
	assert_eq(garage.install_part_id("t61_turbo"), "", "12 h job started with 9 h left")
	assert_eq(Session.career.hours_left, 0.0)
	assert_eq(Session.career.carry_hours, 3.0)
	Session.career.end_day()
	assert_eq(Session.career.hours_left, 7.0)
	assert_eq(Session.career.carry_hours, 0.0)


func test_no_install_with_zero_hours_left():
	_own("drag_radial")
	Session.career.use_hours(10.0)
	assert_string_contains(garage.install_part_id("drag_radial"), "Not enough hours left today")
