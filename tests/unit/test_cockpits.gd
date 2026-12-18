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
	for m in CarCatalog.all():
		assert_true(CockpitData.CARS.has(m.id), m.id)
		looks[JSON.stringify(CockpitData.of(m.id))] = m.id
	assert_eq(looks.size(), CarCatalog.all().size(), "no two cars share an interior")
	for id in CockpitData.CARS:
		if not CarCatalog.WAITING_FOR_ART.has(id):  # (their interiors are ready, the cars come with their pictures)
			assert_not_null(CarCatalog.get_model(id), id)


func test_the_interior_fits_the_car():
	for m in CarCatalog.all():
		var c := CockpitData.of(m.id)
		var right := m.id.begins_with("kanzai_") or m.id in ["ashdown_falconer", "ashdown_drover", "ashdown_wisp", "ashdown_bluebird", "ashdown_rogue"]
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


## Built for every car: you sit inside it, see over the dashboard, and have your hands on the wheel.
func test_every_inside_can_be_sat_in():
	for m in CarCatalog.all():
		var k := Cabin3D.make(m.id, null, null, null)
		var s := k.shape
		assert_between(k.eye.x, s.cabin_from, s.cabin_to, m.id + ": between the windows")
		assert_between(k.eye.y, 0.6, s.height + 0.45, m.id)
		assert_lt(absf(k.eye.z), s.body_width / 2.0, m.id)
		k.advance(null, 0.0, 0.0, 0.0, 0.0, 0.1)
		for h in k._hands:
			assert_lt(h.position.distance_to(k.eye), 0.75, m.id + ": within reach")
		k.free()


func test_what_the_player_chooses_shows():
	var l := Livery.factory(3, "brennwald_kurz")
	for f in Livery.CABIN:
		for o in Livery.CABIN[f]:
			l.set(f, o)
			var k := Cabin3D.make("brennwald_kurz", l, DriverLook.new(), null)
			if f == "cab_charm":
				assert_eq(k.charm != null, o not in ["own", "none"], o)
			if f == "cab_gauges" and GaugeFace.STYLES.has(o):
				assert_eq(k.gauges.face, Color(GaugeFace.STYLES[o][1]), o)
			k.free()
	l.cab_glow = "d04c9a"
	var k := Cabin3D.make("brennwald_kurz", l, DriverLook.new(), null)
	assert_eq(k.gauges.accent, Color("d04c9a"))
	k.free()
	var back := Livery.from_dict(l.to_dict())
	assert_eq(back.cab_glow, "d04c9a")
	assert_eq(back.cab_wheel, l.cab_wheel)
	assert_eq(Livery.from_dict({"cab_wheel": "nonsense", "cab_dash": "xx"}).cab_wheel, "own")


func test_every_car_shows_its_revs():
	for m in CarCatalog.all():
		var g := GaugeFace.new()
		g.set_up(CockpitData.of(m.id), null)
		assert_true(g.layout in ["screen", "race"] or GaugeFace.LAYOUTS[g.layout].any(func(d): return d[0] == "rpm"), m.id)
		g.free()


## The whole car: closed, with every side, and the size it has on the strip.
func test_every_car_is_whole():
	for m in CarCatalog.all():
		var s := CarShape.of(m.id)
		assert_eq(s.mesh.get_surface_count(), CarShape.SKINS.size(), m.id)
		for i in CarShape.SKINS.size():
			assert_gt(s.mesh.surface_get_array_len(i), 11, "%s: %s" % [m.id, CarShape.SKINS[i]])
		var b := s.mesh.get_aabb()
		assert_almost_eq(b.size.x, s.length, 0.1, m.id)
		assert_between(b.size.y, 0.5, 4.0, m.id)
		assert_almost_eq(b.position.z, -b.end.z, 0.02, m.id + ": the same on both sides")
		assert_between(s.width, 1.3, 2.4, "%s is %.2f m wide" % [m.id, s.width])


func test_style_pieces_are_on_the_whole_car():
	var l := Livery.new()
	for f in ["wing", "scoop", "kit", "exhaust"]:
		for o in Livery.OPTIONS[f].slice(1):
			l.set(f, o)
			var c := Car3D.make("vortek_stinger_gt", l)
			assert_true(c.pieces.has("%s:%s" % [f, o]), "%s %s: %s" % [f, o, c.pieces])
			assert_eq(c.wheel_nodes.size(), 4)
			c.free()


func test_every_car_has_a_front_and_a_back():
	for m in CarCatalog.all():
		for side in ["fronts", "rears"]:
			for part in ["shell", "paint"]:
				var t: Texture2D = load("res://art/%s/%s/%s.png" % [side, m.id, part])
				assert_not_null(t, m.id)
				assert_between(t.get_height() / float(t.get_width()), 0.4, 1.4, m.id)
			var body: Image = load("res://art/%s/%s/paint.png" % [side, m.id]).get_image()
			var n := 0
			for y in body.get_height():
				for x in body.get_width():
					n += int(body.get_pixel(x, y).a > 0.5)
			assert_gt(n, body.get_width() * body.get_height() / 35, "%s %s: their paint shows" % [m.id, side])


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
	r.cockpit.revs = 4500.0
	for i in 120:
		r.cockpit.advance(1.0 / 60.0)
	var g: GaugeFace = r.cockpit.cabin.gauges
	assert_almost_eq(float(g.needles.rpm) * g.rpm_top(), 4500.0, 60.0)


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
