extends RefCounted
## The screens tools/preview.ps1 all draws: the places and windows of a career with something everywhere, then the
## sandbox and the title.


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
	c.money = 23456
	c.loan = 1500
	c.reputation = 64
	c.day = 12
	c.conditions = Conditions.standard()
	c.tools.assign(["lift", "dyno", "bay_3"])
	for id in ["race_cam", "nos_triple", "ladder_bar", "drag_radial"]:
		c.inventory.append(Career.make_item(id, 22.0, "", "apex"))
	for slot in s.build.parts:
		s.build.wear[slot] = float(absi(hash(slot)) % 80)
	s.build.km = 92000
	s.build.add_fault(FaultCatalog.for_slot("ignition")[0].id, 100.0)
	s.build.faults[0].diagnosed = true
	c.cars.append(CarSave.to_dict(CarBuild.brand_new(CarCatalog.get_model("kanzai_shiro")), Livery.random_for(4)))
	c.contracts.append({"id": AiProfile.for_region("harlan")[0].id, "loyalty": 70})
	c.staff.assign(["apprentice"])
	c.sign_sponsor("Night Owl Energy")
	c.accept_job(c.jobs[0].id)
	for i in 30:
		var won := i % 3 != 0
		c.records.add_race({"day": 1 + i / 3, "venue": "harlan_dragway" if i % 2 else "mill_road", "kind": "heads_up", "rival": ["rookie", "regular", "sharp"][i % 3], "won": won,
			"place": 1 if won else 2, "of": 2, "et": 13.4 - i * 0.03, "rt": 0.46, "mph": 101.0 + i * 0.4, "finish": 402.336 if i % 2 else 201.168, "car": "vortek_stinger_gt", "pay": 250 if won else 0})
		c.records.day_over(1 + i / 3, 4000 + i * 500 + (i % 4) * 300)
		c.records.money("Prize money (heads-up, P1)", 250 if won else 0)
	for i in 5:
		c.earn(120 * (i + 1), "Prize money (heads-up, P1)")
	c.spend(350, "Rent")
	c.spend(900, "Bought a lift")
	WorkOrders.accept(c, int(c.work[0].id))
	var dice := RandomNumberGenerator.new()
	c.work.append(WorkOrders.make("restore", c, dice))
	c.orders.append({"part": "race_heads", "line": "standard", "day": 13})
	Challenges.enabled = true
	Challenges.morning(c)
	var log := DataLog.new()
	for i in 240:
		log.t_s.append(i / 20.0); log.rpm.append(3500 + (i * 60) % 3200); log.speed_mph.append(minf(118, i * 0.6)); log.boost_psi.append(0.0); log.afr.append(12.8)
		log.distance_m.append(i * 1.7); log.gear.append(1 + i / 60); log.wheelspin.append(i < 20); log.nos.append(i > 120 and i < 170); log.wheelie.append(i > 24 and i < 32)
	s.last_log = log
	s.place = "garage"
	var g: Control = load("res://src/garage/garage.tscn").instantiate()
	root.add_child(g)
	for place in Places.ALL:
		g.go_to(place)
		await p._shot(g, "%s/place_%s.png" % [dir, place])
	g.rival_id = "sharp"
	g._offer_index = 0
	for t in g.TABS:
		for sec in (g.sections(t) if not g.sections(t).is_empty() else [""]):
			g.close_window()
			g.open_window(t, sec)
			await p._shot(g, "%s/%s%s.png" % [dir, t, "_" + sec if sec != "" else ""])
	g.go_to("meet")
	g.select_venue("mill_road")
	await p._shot(g, dir + "/place_meet_street.png")
	g.rival_id = "sharp"
	g.set_stake("bet:500")
	g.open_window("rival")
	await p._shot(g, dir + "/rival_street.png")
	g.go_to("garage")
	c.event = DayEvents.make("break_in", c)
	g._refresh()
	await p._shot(g, dir + "/event.png")
	g.queue_free()
	s.enter_sandbox()
	g = load("res://src/garage/garage.tscn").instantiate()
	root.add_child(g)
	await p._shot(g, dir + "/sandbox_garage.png")
	g.open_window("car", "pick")
	await p._shot(g, dir + "/sandbox_pick.png")
	g.queue_free()
	var t2: Control = load("res://src/menu/title.tscn").instantiate()
	root.add_child(t2)
	await p._shot(t2, dir + "/title.png")
	var set: SettingsScreen = t2.show_controls()
	await p._shot(t2, dir + "/controls.png")
	for page in ["sound", "picture", "races", "language"]:
		set.show_page(page)
		await p._shot(t2, dir + "/settings_%s.png" % page)
	set.show_page("keys")
	await p._shot(t2, dir + "/keys.png")
	t2.queue_free()
	var book := Glossary.new()
	root.add_child(book)
	for i in [1, 22]:
		book.show_page(i)
		await p._shot(book, dir + "/glossary_%d.png" % i)
	book._scroll.scroll_vertical = 400
	await p._shot(book, dir + "/glossary_22_end.png")
