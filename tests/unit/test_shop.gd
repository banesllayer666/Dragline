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


func test_shop_tab_exists():
	garage.select_tab("shop")
	assert_eq(garage.tab, "shop")
	assert_true("\n".join(garage.shop_lines()).contains("Money"))


func test_buy_new():
	assert_eq(garage.buy_new("drag_radial"), "")
	assert_eq(Session.career.money, 3100)
	assert_eq(Session.career.inventory[-1], {"part": "drag_radial", "wear": 0.0, "fault": ""})
	assert_eq(Session.career.ledger[-1].amount, -900)


func test_refuse_when_broke():
	assert_string_contains(garage.buy_new("t76_turbo"), "Not enough money")
	assert_true(Session.career.inventory.is_empty())
	assert_eq(Session.career.money, 4000)


func test_used_offers_ranges_and_determinism():
	var a := Career.create("normal", 77)
	var b := Career.create("normal", 77)
	assert_eq(a.used_offers, b.used_offers)
	assert_eq(a.used_offers.size(), 4)
	var faults := 0
	var can := 0
	for d in 60:
		a.end_day()
		for o in a.used_offers:
			var p := PartCatalog.get_part(o.part)
			assert_gt(p.price, 0, "no stock parts on the used market")
			assert_between(float(o.price), p.price * 0.45 - 1.0, p.price * 0.65 + 1.0)
			assert_between(o.wear, 30.0, 70.0)
			can += 1 if not FaultCatalog.for_slot(p.slot).is_empty() else 0
			if o.fault != "":
				faults += 1
				assert_eq(FaultCatalog.get_fault(o.fault).slot, p.slot)
	assert_between(float(faults) / maxi(1, can), 0.12, 0.45, "about a quarter of the offers where the slot has faults")


func test_buy_used():
	var offer: Dictionary = Session.career.used_offers[0].duplicate()
	Session.career.money = 99999
	assert_eq(garage.buy_used(0), "")
	assert_eq(Session.career.inventory[-1], {"part": offer.part, "wear": offer.wear, "fault": offer.fault})
	assert_eq(Session.career.money, 99999 - offer.price)
	assert_eq(Session.career.used_offers.size(), 3)
	assert_ne(garage.buy_used(7), "")


func test_tools():
	assert_eq(garage.buy_tool("lift"), "")
	assert_true(Session.career.has_tool("lift"))
	assert_eq(Session.career.money, 1500)
	assert_ne(garage.buy_tool("lift"), "", "already owned")
	assert_ne(garage.buy_tool("laser"), "")


func test_sell_values():
	Session.career.inventory.append({"part": "drag_radial", "wear": 0.0, "fault": ""})
	Session.career.inventory.append({"part": "drag_radial", "wear": 50.0, "fault": ""})
	Session.career.inventory.append({"part": "street_radial", "wear": 10.0, "fault": ""})
	assert_eq(Career.sell_value(Session.career.inventory[0]), 360)
	assert_eq(Career.sell_value(Session.career.inventory[1]), 180)
	assert_eq(Career.sell_value(Session.career.inventory[2]), 20)
	assert_eq(garage.sell(1), "")
	assert_eq(Session.career.money, 4180)
	assert_eq(Session.career.inventory.size(), 2)


func test_dyno_needs_tool_in_career():
	var lines: Array[String] = garage.run_test("dyno")
	assert_eq(lines, ["Needs a dyno - the speed shop sells one"] as Array[String])
	assert_eq(Session.career.money, 4000)
	Session.career.tools.append("dyno")
	assert_true("\n".join(garage.run_test("dyno")).contains("Dyno pull"))
	assert_eq(Session.career.money, 3920)


func test_service_checks_money_and_hours_in_career():
	Session.career.use_hours(10.0)
	assert_string_contains(garage.run_test("compression")[0], "Not enough hours left today")
	assert_eq(Session.career.money, 4000)
	Session.career.end_day()
	Session.career.money = 10
	assert_string_contains(garage.run_test("compression")[0], "Not enough money")
	assert_string_contains(garage.replace_part("tyres"), "Not enough money")
	Session.career.money = 1000
	assert_eq(garage.run_test("compression").size(), 1)
	assert_eq(Session.career.money, 960)
	assert_eq(Session.career.hours_left, 9.0)


func test_sandbox_shop_says_career_only():
	Session.enter_sandbox()
	assert_eq(garage.buy_new("drag_radial"), "Career only")
