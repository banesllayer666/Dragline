extends GutTest
## The driver's seat: an interior of its own for every car, that fits the car, works, and leaves the race alone.


func after_each():
	Session.event = null
	Session.reset_to_stock()
	Settings.driver_view = false
	if FileAccess.file_exists(Settings.PATH):
		DirAccess.remove_absolute(Settings.PATH)


func test_every_car_has_its_own():
	var looks := {}
	var pictures := {}
	var painted := 0
	for m in CarCatalog.all():
		assert_true(CockpitData.CARS.has(m.id), m.id)
		assert_true(CockpitView.has_art(m.id), m.id)
		var c := CockpitData.of(m.id)
		looks[JSON.stringify(c)] = m.id
		assert_eq(CockpitData.picture_of(m.id), m.id, "every car is painted")
		var img: Image = load("res://art/cockpits/%s/shell.png" % m.id).get_image()
		assert_eq(img.get_size(), Vector2i(480, 270), m.id)
		painted += 1
		var paint: Image = load("res://art/cockpits/%s/paint.png" % m.id).get_image()
		pictures[hash(img.get_data()) ^ hash(paint.get_data())] = m.id
	assert_eq(looks.size(), CarCatalog.all().size(), "no two cars share an interior")
	assert_eq(pictures.size(), painted, "and no two pictures are the same")
	for id in CockpitData.CARS:
		assert_not_null(CarCatalog.get_model(id), id)


func test_the_interior_fits_the_car():
	for m in CarCatalog.all():
		var c := CockpitData.of(m.id)
		var right := m.id.begins_with("kanzai_") or m.id in ["ashdown_falconer", "ashdown_drover", "ashdown_wisp", "ashdown_bluebird"]
		assert_eq(c.get("seat", "left") == "right", right, "%s: Japanese and British cars have the wheel on the right" % m.id)
		match m.category:
			"Track":
				assert_eq(c.kind, "race", m.id)
			"Supercar", "Hypercar":
				assert_eq(c.kind, "super", m.id)
			"Truck":
				assert_gte(float(c.eye), 1.6, m.id + ": you sit high")
			"Classic":
				assert_true(c.kind in ["fifties", "sixties", "slab", "muscle"], m.id)
		if m.category in ["Supercar", "Hypercar"]:
			assert_lt(float(c.eye), 1.0, m.id + ": you sit low")


func test_you_can_see_out_and_the_dials():
	for m in CarCatalog.all():
		var shell: Image = load("res://art/cockpits/%s/shell.png" % CockpitData.picture_of(m.id)).get_image()
		var open := 0
		for x in range(120, 360, 8):
			for y in range(30, 112, 6):
				open += int(shell.get_pixel(x, y).a < 0.5)
		assert_gt(open, 250, m.id + ": the road is in view")
		for d in CockpitData.dials(CockpitData.of(m.id)):
			assert_true(Rect2(0, 80, 480, 180).has_point(d.at), "%s: %s" % [m.id, d])
			if d.has("r") and d.face == "round":
				for k in 8:
					var p: Vector2 = d.at + Vector2.from_angle(k * TAU / 8.0) * d.r * 0.7
					var c := shell.get_pixel(int(p.x), int(p.y))
					assert_true(c.a > 0.5 and c.get_luminance() < 0.2, "%s: the painted gauge is where the dial is drawn (%s)" % [m.id, d])


func test_every_car_shows_its_revs():
	for m in CarCatalog.all():
		var list := CockpitData.dials(CockpitData.of(m.id))
		assert_true(list.any(func(d): return d.of == "rpm" or d.face == "screen"), m.id)
		var seen := {}
		for d in list:
			if d.of in ["rpm", "mph", "boost", "nos"]:
				assert_false(seen.has(d.of), "%s shows %s once" % [m.id, d.of])
				seen[d.of] = true


func test_every_car_has_a_back():
	for m in CarCatalog.all():
		for part in ["shell", "paint"]:
			var t: Texture2D = load("res://art/rears/%s/%s.png" % [m.id, part])
			assert_not_null(t, m.id)
			assert_between(t.get_height() / float(t.get_width()), 0.4, 1.3, m.id)
		var body: Image = load("res://art/rears/%s/paint.png" % m.id).get_image()
		var n := 0
		for y in body.get_height():
			for x in body.get_width():
				n += int(body.get_pixel(x, y).a > 0.5)
		assert_gt(n, body.get_width() * body.get_height() / 35, m.id + ": their paint shows")


func _race(id: String) -> Node:
	Session.build = CarBuild.brand_new(CarCatalog.get_model(id))
	Session.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 1)
	var r: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	r.scene_changer = func(_p): pass
	r.set_physics_process(false)
	r.start_new_run(5)
	return r


func test_the_key_changes_the_view_and_keeps_it():
	var r := _race("kanzai_shiro")
	assert_false(r.cockpit.visible)
	r.toggle_view()
	assert_true(r.cockpit.visible)
	assert_true(r.hud.from_seat)
	assert_eq(r.cockpit.model_id, "kanzai_shiro")
	assert_eq(r.cockpit.others.size(), 1)
	Settings.driver_view = false
	Settings.load_from()
	assert_true(Settings.driver_view, "kept for the next race")
	r.toggle_view()
	assert_false(r.cockpit.visible)


func test_dials_follow_the_car():
	var r := _race("vortek_stinger_gt")
	r.toggle_view()
	r.run.car.engine_rpm = 4500.0
	for i in 120:
		r.cockpit.advance(1.0 / 60.0)
	assert_almost_eq(float(r.cockpit._needles.rpm), 0.5, 0.02)


func test_a_race_is_the_same_from_the_seat():
	var times := []
	for seat in [true, false]:
		Settings.driver_view = seat
		var r := _race("vortek_stinger_gt")
		var ai := AiDriver.new(AiProfile.get_profile("champ"), 3)
		r.human_input_override = func(run): return ai.input_for(run)
		for i in 120 * 60:
			r._step_event()
			r._update_views()
			if i % 40 == 0:
				await wait_process_frames(1)
			if r._results_shown:
				break
		if seat:
			assert_gt(r.cockpit.draw_count, 5, "it really was drawn")
		times.append(r.run.timeslip.et_s())
		r.free()
	assert_gt(times[0], 5.0)
	assert_eq(times[0], times[1])


func test_eight_cars_have_a_place_each():
	Session.build = CarBuild.brand_new(CarCatalog.get_model("vortek_hauler"))
	var list := [RaceEvent.human_entrant("You", Session.build)]
	for p in AiProfile.for_region("harlan").slice(0, 7):
		list.append(RaceEvent.ai_entrant(p))
	Session.event = RaceEvent.wide(list, 1)
	var r: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	r.scene_changer = func(_p): pass
	r.set_physics_process(false)
	r.toggle_view()
	var sides := {}
	for o in r.cockpit.others:
		sides[o.side] = true
	assert_eq(sides.size(), 7)
	assert_false(sides.has(0.0), "nobody in your lane")
	await wait_process_frames(2)
	assert_gt(r.cockpit.draw_count, 0)
