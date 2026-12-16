extends RefCounted
## The screens tools/preview.ps1 all draws: a career with something on every screen, then the sandbox and the title.


## Every screen, in one run.
func run(p: RefCounted, dir: String) -> void:
	var root: Window = p.root
	var s: Node = root.get_node("Session")
	DayEvents.enabled = false
	s.start_career("normal", 7)
	var c: Career = s.career
	c.money = 23456
	c.loan = 1500
	c.reputation = 64
	c.day = 12
	c.tools.assign(["lift", "welder", "dyno", "bay_3"])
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
	for i in 5:
		c.earn(120 * (i + 1), "Prize money (heads-up, P1)")
	c.spend(350, "Rent")
	var log := DataLog.new()
	for i in 240:
		log.t_s.append(i / 20.0); log.rpm.append(3500 + (i * 60) % 3200); log.speed_mph.append(minf(118, i * 0.6)); log.boost_psi.append(0.0); log.afr.append(12.8)
		log.distance_m.append(i * 1.7); log.gear.append(1 + i / 60); log.wheelspin.append(i < 20); log.nos.append(i > 120 and i < 170); log.wheelie.append(i > 24 and i < 32)
	s.last_log = log
	var g: Control = load("res://src/garage/garage.tscn").instantiate()
	root.add_child(g)
	for t in g.TABS:
		g.select_tab(t)
		for sec in (g.sections(t) if not g.sections(t).is_empty() else [""]):
			if sec != "":
				g.show_section(t, sec)
			await p._shot(g, "%s/%s%s.png" % [dir, t, "_" + sec if sec != "" else ""])
	g.select_venue("mill_road")
	g.set_stake("bet:500")
	g.select_tab("race")
	await p._shot(g, dir + "/race_street.png")
	c.event = DayEvents.make("break_in", c)
	g._refresh()
	await p._shot(g, dir + "/event.png")
	g.queue_free()
	s.enter_sandbox()
	g = load("res://src/garage/garage.tscn").instantiate()
	root.add_child(g)
	for sec in ["mine", "pick"]:
		g.show_section("car", sec)
		await p._shot(g, "%s/sandbox_%s.png" % [dir, sec])
	g.select_tab("parts")
	await p._shot(g, dir + "/sandbox_parts.png")
	g.queue_free()
	var t2: Control = load("res://src/menu/title.tscn").instantiate()
	root.add_child(t2)
	await p._shot(t2, dir + "/title.png")
	t2.show_controls()
	await p._shot(t2, dir + "/controls.png")
