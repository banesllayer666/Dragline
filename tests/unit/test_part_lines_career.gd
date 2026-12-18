extends GutTest
## Part lines through saves, storage, buying and selling, and the daily junkyard.

const SAVE := "user://test_part_lines.json"

var garage: Control


func before_each():
	Session.start_career("normal", 5)
	Session.career.money = 50000
	Session.career.tools.assign(Career.TOOLS.keys())
	garage = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	garage.scene_changer = func(_p): pass


func after_each():
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	for p in [SAVE, Session.CAREER_SAVE]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _last() -> Dictionary:
	return Session.career.inventory[-1]


func test_lines_survive_a_save():
	Session.build.install(PartCatalog.get_part("drag_radial"), "apex")
	Session.save_build(SAVE)
	Session.reset_to_stock()
	assert_true(Session.load_build(SAVE))
	assert_eq(Session.build.line_of("tyres"), "apex")
	assert_eq(Session.build.line_of("cams"), "standard")


func test_damaged_or_missing_lines_load_as_standard():
	var d := Session.build_to_dict()
	d.lines = {"tyres": "nope", "cams": 7, "power_adder": "apex", "no_slot": "apex"}
	assert_true(Session.build_from_dict(d))
	assert_true(Session.build.lines.is_empty())
	d.lines = "rubbish"
	assert_true(Session.build_from_dict(d))
	d.erase("lines")
	assert_true(Session.build_from_dict(d))
	assert_true(Session.build.lines.is_empty())


func test_multi_stage_nos_gets_the_line_too():
	Session.build.install(PartCatalog.get_part("nos_dual"))
	var base := Session.build.to_spec()
	Session.build.install(PartCatalog.get_part("nos_dual"), "apex")
	var s := Session.build.to_spec()
	assert_gt(base.nos_hp_by_gear.size(), 0)
	for i in base.nos_hp_by_gear.size():
		assert_almost_eq(s.nos_hp_by_gear[i], base.nos_hp_by_gear[i] * 1.02, 0.01)


func test_buying_a_line_costs_its_price_and_keeps_it():
	var part := PartCatalog.get_part("drag_radial")
	var before: int = Session.career.money
	assert_eq(garage.buy_new("drag_radial", "kessler"), "")
	assert_eq(before - Session.career.money, PartLine.price(part, "kessler"))
	assert_eq(_last(), {"part": "drag_radial", "wear": 0.0, "fault": "", "line": "kessler"})


func test_line_kept_from_storage_to_car_and_back():
	garage.buy_new("drag_radial", "endura")
	assert_eq(garage.fit_item(Session.career.inventory.size() - 1), "")
	assert_eq(Session.build.line_of("tyres"), "endura")
	Session.build.wear["tyres"] = 40.0
	garage.install_part_id("street_radial")
	assert_eq(Session.build.line_of("tyres"), "standard")
	assert_eq(_last(), {"part": "drag_radial", "wear": 40.0, "fault": "", "line": "endura"})


func test_fits_the_chosen_one_of_two():
	garage.buy_new("drag_radial")
	garage.buy_new("drag_radial", "apex")
	assert_eq(garage.fit_item(Session.career.inventory.size() - 1), "")
	assert_eq(Session.build.line_of("tyres"), "apex")
	assert_eq(Session.career.inventory[0].part, "drag_radial")
	assert_ne(garage.fit_item(99), "")


func test_parts_list_offers_each_owned_part():
	garage.buy_new("drag_radial")
	garage.buy_new("drag_radial", "apex")
	var texts: Array = garage.part_rows("tyres").map(func(r): return r.text)
	assert_true(texts.any(func(t): return t.contains("Apex") and t.contains("OWNED")), str(texts))
	assert_eq(texts.filter(func(t): return t.contains("OWNED")).size(), 2)


func test_selling_and_replacing_use_the_line_price():
	var item := {"part": "drag_radial", "wear": 50.0, "fault": "", "line": "kessler"}
	var new_price := PartLine.price(PartCatalog.get_part("drag_radial"), "kessler")
	assert_eq(Career.sell_value(item), roundi(new_price * Career.SELL_RATE * 0.5))
	garage.buy_new("drag_radial", "kessler")
	garage.fit_item(Session.career.inventory.size() - 1)
	var before: int = Session.career.money
	garage.replace_part("tyres")
	assert_eq(before - Session.career.money, new_price)
	assert_eq(Session.build.line_of("tyres"), "kessler")


func test_junkyard_offers_each_morning():
	var seen_fault := 0
	var seen_lines := {}
	var total := 0
	for day in 40:
		Session.career.end_day()
		Session.career.over = false
		Session.career.money = 50000
		assert_eq(Session.career.junk_offers.size(), Career.JUNK_OFFERS)
		for o in Session.career.junk_offers:
			total += 1 if not FaultCatalog.for_slot(PartCatalog.get_part(o.part).slot).is_empty() else 0  # where the slot has faults
			var line: String = o.get("line", "standard")
			seen_lines[line] = true
			seen_fault += 1 if o.fault != "" else 0
			assert_between(float(o.wear), 50.0, 90.0)
			assert_gt(int(o.price), Career.sell_value(o), "never resold at a profit")
			var list_price := PartLine.price(PartCatalog.get_part(o.part), line)
			if int(o.price) > list_price * Career.JUNK_PRICE_MAX + 1:
				assert_eq(int(o.price), Career.part_floor(Career.clean_item(o)) + 1, "dearer only when it is worth that done up (Career.part_floor)")
			assert_lt(int(o.price), list_price * 0.6, "still a junkyard price")
	assert_eq(seen_lines.size(), 5, "every line turns up")
	assert_between(float(seen_fault) / total, 0.3, 0.65)


func test_buying_junk():
	Session.career.roll_junk_offers()
	var o: Dictionary = Session.career.junk_offers[0].duplicate()
	var before: int = Session.career.money
	assert_eq(garage.buy_junk(0), "")
	assert_eq(before - Session.career.money, int(o.price))
	o.erase("price")
	assert_eq(_last(), o)
	assert_eq(Session.career.junk_offers.size(), Career.JUNK_OFFERS - 1)
	assert_ne(garage.buy_junk(99), "")


func test_junk_offers_saved_and_cleaned():
	Session.career.roll_junk_offers()
	var d: Dictionary = JSON.parse_string(JSON.stringify(Session.career.to_dict()))
	var c := Career.from_dict(d)
	assert_eq(c.junk_offers.size(), Career.JUNK_OFFERS)
	assert_eq(c.junk_offers[0].get("line", "standard"), Session.career.junk_offers[0].get("line", "standard"))
	d.junk_offers = [{"part": "nope", "price": 5}, {"part": "drag_radial", "wear": 60, "price": 90, "line": "nope"}, 4]
	c = Career.from_dict(d)
	assert_eq(c.junk_offers.size(), 1)
	assert_false(c.junk_offers[0].has("line"))
	d.erase("junk_offers")
	assert_not_null(Career.from_dict(d), "older saves have none")


func test_shop_line_picker_changes_the_price_shown():
	garage.select_tab("shop")
	garage.set_shop_line("rusk")
	var price := Career.fmt_money(PartLine.price(PartCatalog.get_part("drag_radial"), "rusk"))
	assert_true(garage.shop_part_labels().any(func(t): return t.contains("Drag radial") and t.contains(price)), str(garage.shop_part_labels()))


func test_sandbox_fits_the_picked_line_free():
	Session.enter_sandbox()
	Session.reset_to_stock()
	var g: Control = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.set_shop_line("apex")
	assert_eq(g.install_part_id("drag_radial"), "")
	assert_eq(Session.build.line_of("tyres"), "apex")
