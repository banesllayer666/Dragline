extends GutTest
## What the player is told before and after: work that runs into the next days asks first and says when the car is whole,
## "faults stay" is on the screen, the stand asks before what can't be undone and shows what the land costs in all, and the
## morning names what the stand and the shop sold.

var g: Node


func before_each():
	Session.start_career("normal", 3, "brennwald_stark")
	Session.career.money = 40000
	g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass


func after_each():
	Session.career = null
	Session.event = null
	Session.place = "garage"
	Session.night_open = false
	Session.reset_to_stock()


func _buttons(under: Node) -> Array:
	return under.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion() and b.is_visible_in_tree())


func _button(under: Node, starts: String) -> Button:
	for b in _buttons(under):
		if b.text.begins_with(starts):
			return b
	return null


func _texts(under: Node) -> String:
	return "\n".join(under.find_children("*", "Label", true, false).filter(func(l): return not l.is_queued_for_deletion()).map(func(l): return l.text))


func _service() -> Node:
	g.select_tab("service")
	g._refresh()
	return g._service_box


func test_work_into_tomorrow_asks_first_and_says_until_when():
	var c := Session.career
	var box := _service()
	var every := _button(box, "Repair all")
	assert_not_null(every)
	var all: Array = g.repair_all_cost()
	assert_gt(float(all[1]), c.hours_left, "a starter's worn parts take days")
	assert_true(every.get_meta("risky", false), "it asks first")
	var day := c.day
	every.pressed.emit()
	assert_eq(c.hours_left, c.day_hours(), "the first press only asks")
	assert_eq(every.text, "In pieces until day %d. Press again" % c.ready_day(float(all[1])))
	every.pressed.emit()
	assert_gt(c.carry_hours, 0.0)
	assert_true(Session.build.apart)
	var said: String = g._service_result.text
	assert_string_contains(said, "Car in pieces until day %d" % c.ready_day())
	assert_gt(c.ready_day(), day)


func test_short_work_does_not_ask():
	var c := Session.career
	for slot in Session.build.wear:
		Session.build.wear[slot] = 0.0
	Session.build.wear["ignition"] = 30.0
	var box := _service()
	var fix := _button(box, "Repair $")
	assert_not_null(fix)
	assert_lt(Repair.hours(Session.build.parts.ignition, 30.0, c), c.hours_left)
	assert_false(fix.get_meta("risky", false), "it fits in today: no question")


func test_faults_stay_is_said_plainly():
	var box := _service()
	assert_string_contains(_texts(box), "Repair: cheaper, keeps a little wear, faults stay. Replace: a new part, faults gone. Tyres can only be replaced.")


func test_a_known_fault_has_no_repair_button():
	var b := Session.build
	for slot in b.wear:
		b.wear[slot] = 0.0
	b.wear["ignition"] = 60.0
	b.add_fault("ignition_coil", 0.0)
	b.faults[-1].diagnosed = true
	var box := _service()
	assert_string_contains(_texts(box), "Faulty: only a new one mends it")
	assert_null(_button(box, "Repair $"), "no repair that would leave the fault")
	assert_not_null(_button(box, "Replace $"))


func test_a_car_in_pieces_says_when_it_is_ready():
	var c := Session.career
	c.carry_hours = 12.0
	c.hours_left = 0.0
	Session.build.apart = true
	assert_eq(c.ready_day(), c.day + 2)
	c.midnight = true
	assert_string_contains(c.start_night("heads_up", "mill_road", AiProfile.for_region("harlan")[0].id), "ready on day %d" % (c.day + 2))


func test_the_land_shows_everything_it_costs_before_buying():
	g.open_window("lot")
	var box: Node = g._pages.lot.boxes.land
	var text := _texts(box)
	var all := Land.PRICE + int(Land.BUILD.stand.price) + int(Land.BUILD.shop.price)
	var weekly := int(Land.UPKEEP.land) + int(Land.UPKEEP.stand) + int(Land.UPKEEP.shop)
	assert_string_contains(text, "Car stand, built later")
	assert_string_contains(text, "Parts shop, built later")
	assert_string_contains(text, "%s, then %s a week with the bills" % [Career.fmt_money(all), Career.fmt_money(weekly)])


func test_the_stand_asks_before_it_can_not_be_undone():
	var c := Session.career
	Land.buy(c)
	Land.build(c, "stand")
	c.land.stand = c.day
	c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new()))
	g.open_window("lot")
	g.show_section("lot", "stand")
	g._refresh()
	var box: Node = g._pages.lot.boxes.stand
	var put := _button(box, "Put up for")
	assert_true(put.get_meta("risky", false))
	put.pressed.emit()
	assert_eq(c.cars.size(), 1, "the first press only asks")
	put.pressed.emit()
	assert_eq(c.land.cars.size(), 1)
	assert_string_contains(_texts(box), "out of your garage. A buyer who pays your price takes it without asking")
	c.land.cars[0].offer = 4000
	g._refresh()
	var take := _button(box, "Take $4,000")
	assert_true(take.get_meta("risky", false))
	take.pressed.emit()
	assert_eq(c.land.cars.size(), 1, "asked first")
	assert_eq(take.text, "Sell it for $4,000? Press again")
	take.pressed.emit()
	assert_true(c.land.cars.is_empty())


func test_the_morning_names_what_was_sold():
	var c := Session.career
	c.news = [{"text": "Sold at your stand: Kanzai Shiro", "amount": 6350}, {"text": "Sold at your shop: Apex Open zoomies", "amount": 450},
		{"text": "Sold at your shop: Rusk race cam", "amount": 900}, {"text": "Rent", "amount": -350}] as Array[Dictionary]
	g.news.clear()
	g._tell_the_night()
	var said: Array = g.news.map(func(n): return n.text)
	assert_has(said, "Sold your Kanzai Shiro at the stand for $6,350.")
	assert_has(said, "Sold 2 parts at the shop for $1,350: Apex Open zoomies, Rusk race cam.")
	assert_has(said, "Overnight: -$350 in bills, wages and what people owed you.")


func test_one_part_sold():
	var c := Session.career
	c.news = [{"text": "Sold at your shop: Apex Open zoomies", "amount": 450}] as Array[Dictionary]
	g.news.clear()
	g._tell_the_night()
	assert_eq(g.news.map(func(n): return n.text), ["Sold your Apex Open zoomies at the shop for $450."])


func test_the_new_lines_are_in_portuguese():
	var before := Settings.language
	Settings.language = "pt_PT"
	Lang.apply()
	for en in ["One bracket a night. Come back tomorrow.", "Faulty: only a new one mends it", "All of it", "Out of your garage? Press again",
			"Your career was saved by a newer version of the game: update it to go on", "A race for a stake ends the night"]:
		assert_ne(Lang.t(en), en, en)
	assert_eq(Lang.t("Sold your Kanzai Shiro at the stand for $6,350."), "Vendeste o teu Kanzai Shiro no parque por $6,350.")
	assert_string_contains(Lang.t("In pieces until day 5. Press again"), "dia 5")
	assert_string_contains(Lang.t("Race over (heads-up): won $250 (40 %: second race tonight)"), "segunda corrida")
	assert_string_contains(Lang.t("Event 2 of 3 tonight: prizes 40 % (the crowd has seen you). The meet breaks up at 05:30. No more brackets tonight."), "Evento 2 de 3")
	Settings.language = before
	Lang.apply()
