extends GutTest

const GARAGE := "res://src/garage/garage.tscn"
const SAVE := "user://test_service.json"

var garage: Node


func before_each():
	Session.save_path = SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.workshop_money = 0
	Session.workshop_hours = 0.0
	garage = add_child_autofree(load(GARAGE).instantiate())
	garage.scene_changer = func(_p): pass


func after_each():
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	Session.workshop_money = 0
	Session.workshop_hours = 0.0
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func _diagnosed(id: String) -> bool:
	for f in Session.build.faults:
		if f.id == id:
			return f.diagnosed
	return false


func test_service_tab_exists():
	garage.select_tab("service")
	assert_eq(garage.tab, "service")


func test_test_reveals_matching_fault_only():
	Session.build.add_fault("head_gasket", 100.0)
	Session.build.add_fault("ignition_coil", 0.0)
	var lines: Array[String] = garage.run_test("compression")
	assert_true(_diagnosed("head_gasket"))
	assert_false(_diagnosed("ignition_coil"))
	assert_true("\n".join(lines).contains("Cylinder 3 low"), "\n".join(lines))
	assert_eq(Session.workshop_money, 40)
	assert_eq(Session.workshop_hours, 1.0)
	var none: Array[String] = garage.run_test("scan")
	assert_true("\n".join(none).contains("nothing found"), "\n".join(none))


func test_dyno_reports_power_loss():
	Session.build.add_fault("head_gasket", 100.0)
	var lines: Array[String] = garage.run_test("dyno")
	assert_true("\n".join(lines).contains("-12%"), "\n".join(lines))
	assert_false(_diagnosed("head_gasket"), "the dyno says power is down, not why")
	Session.reset_to_stock()
	assert_true("\n".join(garage.run_test("dyno")).contains("as expected"))


func test_replace_fixes_and_costs():
	Session.build.wear["tyres"] = 70.0
	Session.build.add_fault("flat_spot", 0.0)
	var msg: String = garage.replace_part("tyres")
	assert_false(Session.build.has_fault("flat_spot"))
	assert_eq(float(Session.build.wear.get("tyres", 0.0)), 0.0)
	assert_eq(Session.workshop_money, 150, "stock part: flat $150")
	assert_eq(Session.workshop_hours, 0.5)
	assert_true(msg.contains("Street radials"), msg)


func test_wrong_replace_costs_but_doesnt_fix():
	Session.build.add_fault("ignition_coil", 0.0)
	garage.install_part_id("drag_radial")
	garage.replace_part("tyres")
	assert_true(Session.build.has_fault("ignition_coil"))
	assert_eq(Session.workshop_money, 900, "drag radials cost their price")
	assert_eq(Session.workshop_hours, 1.0)


func test_totals_saved_and_lines():
	garage.run_test("multimeter")
	Session.build.wear["clutch"] = 33.0
	var text := "\n".join(garage.service_lines())
	assert_true(text.contains("clutch"), text)
	assert_true(text.contains("33%"), text)
	assert_true(text.contains("$20"), text)
	Session.workshop_money = 0
	Session.load_build()
	assert_eq(Session.workshop_money, 20)


func test_unknown_test_or_slot():
	assert_eq(garage.run_test("x-ray").size(), 1)
	assert_eq(Session.workshop_money, 0)
	assert_eq(garage.replace_part("wheelie_bars"), "Nothing fitted there")
