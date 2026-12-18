extends RefCounted
## The land next door (tools/preview.ps1 land <folder> [pt]): the garage with the lot for sale, the land page before and after,
## the car stand with a buyer's offer, and the parts shop with its shelves, storage and the upgrades on your car.


func run(p: RefCounted, dir: String, pt := false) -> void:
	var root: Window = p.root
	var s: Node = root.get_node("Session")
	DayEvents.enabled = false
	Settings.hints = false
	if pt:
		Settings.language = "pt_PT"
		Lang.apply()
	s.start_career("normal", 7)
	var c: Career = s.career
	c.money = 14250
	c.day = 30
	c.reputation = 40
	c.tools.assign(["lift", "welder", "bay_3", "bay_4"])
	s.place = "garage"
	var g: Control = load("res://src/garage/garage.tscn").instantiate()
	root.add_child(g)
	await p._shot(g, dir + "/land_garage_for_sale.png")
	g.open_window("lot")
	await p._shot(g, dir + "/land_before.png")
	Land.buy(c)
	Land.build(c, "stand")
	Land.build(c, "shop")
	c.land.stand = c.day
	c.money = 23456
	g.close_window()
	g.go_to("garage")
	await p._shot(g, dir + "/land_garage_owned.png")
	for m in ["kanzai_shiro", "vortek_stinger_gt", "brennwald_kombi"]:
		var model := CarCatalog.get_model(m) if CarCatalog.get_model(m) != null else CarCatalog.all()[2]
		var b := CarBuild.stock(model)
		for slot in b.parts:
			b.wear[slot] = 25.0
		c.cars.append(CarSave.to_dict(b, Livery.random_for(model.price)))
	Land.list_car(c, 0, roundi(Land.car_fair(c.cars[0]) * 1.1 / 50.0) * 50)
	Land.list_car(c, 0, roundi(Land.car_fair(c.cars[0]) / 50.0) * 50)
	c.land.cars[0].offer = roundi(Land.car_fair(c.land.cars[0].car) * 0.95 / 50.0) * 50
	c.land.cars[1].since = 26
	c.land.sold.append({"day": 27, "what": "Vortek Stinger GT", "price": 5200})
	c.land.sold.append({"day": 29, "what": "Apex Open zoomies", "price": 1450})
	g.open_window("lot", "")
	g.show_section("lot", "land")
	await p._shot(g, dir + "/land_after.png")
	g.show_section("lot", "stand")
	await p._shot(g, dir + "/land_stand.png")
	c.land.shop = c.day
	for x in [["open_zoomies", 62.0, "apex"], ["race_cam", 80.0, "rusk"], ["drag_radial", 15.0, "standard"], ["nos_triple", 40.0, "kessler"]]:
		c.inventory.append(Career.make_item(x[0], x[1], "", x[2]))
	Land.list_part(c, 3, roundi(Land.part_fair(c.inventory[3]) * 1.05))
	Land.list_part(c, 2, roundi(Land.part_fair(c.inventory[2])))
	s.build.install(PartCatalog.get_part("open_zoomies"), "endura")
	s.build.wear["exhaust"] = 33.0
	g.show_section("lot", "shop")
	g._refresh()
	await p._shot(g, dir + "/land_shop.png")
	var sc: ScrollContainer = g._scroll_over(g._pages.lot.boxes.shop)
	sc.scroll_vertical = 2000
	await p._shot(g, dir + "/land_shop_end.png")
	g.close_window()
	g.go_to("garage")
	await p._shot(g, dir + "/land_garage_built.png")
	# Taking an offer asks first.
	g.open_window("lot", "")
	g.show_section("lot", "stand")
	g._refresh()
	for b in g._pages.lot.boxes.stand.find_children("*", "Button", true, false):
		if b.text.begins_with("Take $"):
			b.pressed.emit()
	await p._shot(g, dir + "/land_stand_ask.png")
	# The morning after a sale at the stand and two at the shop.
	g.close_window()
	g.go_to("garage")
	c.news = [{"text": "Sold at your stand: Kanzai Shiro", "amount": 6350}, {"text": "Sold at your shop: Apex Open zoomies", "amount": 450},
		{"text": "Sold at your shop: Rusk race cam", "amount": 900}, {"text": "Rent", "amount": -350}] as Array[Dictionary]
	g.news.clear()
	g._tell_the_night()
	g._refresh()
	await p._shot(g, dir + "/land_morning_news.png")
	g.queue_free()
	# Work that runs into the next days: Repair all asks, and says until when.
	s.start_career("normal", 7, "brennwald_stark")
	s.place = "garage"
	g = load("res://src/garage/garage.tscn").instantiate()
	root.add_child(g)
	g.open_window("service")
	g._refresh()
	await p._shot(g, dir + "/service_long_work.png")
	for b in g._service_box.find_children("*", "Button", true, false):
		if b.text.begins_with("Repair all"):
			b.pressed.emit()
	await p._shot(g, dir + "/service_ask.png")
	g.queue_free()
