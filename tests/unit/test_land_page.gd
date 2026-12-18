extends GutTest
## The land next door on the screen: the thing in the garage, buying and building with buttons, putting a car on the stand and
## taking an offer, the shelves, the bench and taking a part off your car. Everything reachable from the keyboard.

var g: Node


func before_each():
	Session.start_career("normal", 5)
	Session.career.money = 40000
	g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass


func after_each():
	Session.career = null
	Session.event = null
	Session.reset_to_stock()


func _button(page: String, starts: String) -> Button:
	for b in g._pages.lot.boxes[page].find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion() and not g._going(b) and b.text.begins_with(starts):
			return b
	return null


func _press(b: Button) -> void:
	assert_not_null(b)
	if b != null:
		b.pressed.emit()
		if b.get_meta("risky", false) and b.get_meta("asked", false):
			b.pressed.emit()  # the second press of a question


func test_the_lot_is_in_the_garage_of_a_career_only():
	g.go_to("garage")
	assert_true(g.place_view.things.any(func(t): return t.id == "lot"))
	var lot: Dictionary = g.place_view.things.filter(func(t): return t.id == "lot")[0]
	assert_eq(lot.hint, Land.hint(Session.career))
	Session.career = null
	g._refresh()
	assert_false(g.place_view.things.any(func(t): return t.id == "lot"))


func test_buying_and_building_with_the_buttons():
	g.open_window("lot")
	assert_eq(g.tab, "lot")
	var buy := _button("land", "Buy the land")
	assert_true(g._stops().has(buy), "the keyboard gets there")
	_press(buy)
	assert_true(Land.owned(Session.career))
	assert_eq(Session.career.money, 40000 - Land.PRICE)
	_press(_button("land", "Build: %s" % Career.fmt_money(int(Land.BUILD.stand.price))))
	assert_true(Land.building(Session.career, "stand"))
	assert_null(_button("land", "Build: %s" % Career.fmt_money(int(Land.BUILD.stand.price))), "built once")


func test_a_car_on_the_stand_and_an_offer_taken():
	var c := Session.career
	Land.buy(c)
	Land.build(c, "stand")
	c.land.stand = c.day
	c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new()))
	g.open_window("lot")
	g.show_section("lot", "stand")
	g._refresh()
	_press(_button("stand", "Put up for"))
	assert_true(c.cars.is_empty())
	assert_eq(c.land.cars.size(), 1)
	var price := int(c.land.cars[0].price)
	_press(_button("stand", "+5%"))
	assert_gt(int(c.land.cars[0].price), price)
	c.land.cars[0].offer = 4000
	g._refresh()
	var money := c.money
	_press(_button("stand", "Take $4,000"))
	assert_eq(c.money, money + 4000)
	assert_true(c.land.cars.is_empty())
	assert_null(_button("stand", "Take $4,000"))


func test_the_shelves_the_bench_and_the_car():
	var c := Session.career
	Land.buy(c)
	Land.build(c, "shop")
	c.land.shop = c.day
	c.inventory.append(Career.make_item("open_zoomies", 60.0, "", "apex"))
	assert_eq(Session.build.install(PartCatalog.get_part("open_zoomies"), "endura"), "")
	Session.build.wear["exhaust"] = 20.0
	g.open_window("lot")
	g.show_section("lot", "shop")
	g._refresh()
	_press(_button("shop", "Rebuild:"))
	assert_eq(c.inventory[0].wear, Land.REBUILT_WEAR)
	_press(_button("shop", "On a shelf for"))
	assert_true(c.inventory.is_empty())
	assert_eq(c.land.parts.size(), 1)
	_press(_button("shop", "Take back"))
	assert_eq(c.inventory.size(), 1)
	_press(_button("shop", "Take off"))
	assert_false(Session.build.parts.has("exhaust"))
	assert_eq(c.inventory[-1].wear, 20.0)
	assert_eq(c.inventory[-1].line, "endura")


func test_the_computer_leads_there():
	g.open_window("computer")
	var go: Array = g._boxes.computer.find_children("*", "Button", true, false).filter(func(b): return not g._going(b))
	assert_true(Icons.get_icon("lot") != null)
	var texts := []
	for card in g._boxes.computer.find_children("*", "Label", true, false):
		texts.append(card.text)
	assert_true(texts.has("Your land"))
	assert_gt(go.size(), 3)
