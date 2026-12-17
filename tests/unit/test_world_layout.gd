extends GutTest
## What the player saw wrong on 2026-12-16: the row of buttons walking to the left, cars standing in each other's way,
## and cars of the wrong size.

var g: Node


func before_each():
	Session.start_career("normal", 5)
	Session.career.conditions = Conditions.standard()
	Session.place = "garage"
	g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass


func after_each():
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.place = "garage"
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _row() -> Array:
	return g.place_view._signs.get_children().filter(func(b): return not b.is_queued_for_deletion()).map(func(b): return [b.text, b.global_position.round()])


func test_the_buttons_below_stay_where_they_are():
	await wait_process_frames(3)
	var first := _row()
	assert_gt(first.size(), 2)
	var left: float = first[0][1].x
	var last: Button = g.place_view._signs.get_children()[-1]
	assert_almost_eq((left + last.global_position.x + last.size.x) / 2.0, 240.0, 1.5, "in the middle")
	for w in ["parts", "service", "tune", "style", "dyno", "shop"]:
		g.open_window(w)
		await wait_process_frames(2)
		g.close_window()
		await wait_process_frames(2)
		assert_eq(_row(), first, "after " + w)
	g.go_to("town")
	g.go_to("garage")
	await wait_process_frames(2)
	assert_eq(_row(), first, "after a walk")


func test_nobody_stands_in_the_way_at_a_meet():
	for r in WorldData.regions():
		Session.career.world.region = r.id
		for v in WorldData.venues_in(r.id).slice(0, 1):
			g.go_to("meet")
			g.select_venue(v.id)
			var cars: Array = g.place_view.things.filter(func(t): return t.get("car", false))
			assert_gte(cars.size(), 8, r.id)
			for i in cars.size():
				assert_true(Rect2(0, 42, 480, 220).encloses(cars[i].at), "%s: %s is all in the picture: %s" % [r.id, cars[i].name, cars[i].at])
				var button: Button = g.place_view.buttons[g.place_view.things.find(cars[i])]
				for j in i:  # nearer ones stand in front, but never hide anyone
					var hidden: Rect2 = cars[i].at.intersection(cars[j].at)
					assert_lt(hidden.get_area() / cars[i].at.get_area(), 0.5, "%s: %s behind %s" % [r.id, cars[i].name, cars[j].name])
					if hidden.get_area() > 1.0:
						assert_lt(button.get_index(), g.place_view.buttons[g.place_view.things.find(cars[j])].get_index(), "the one in front takes the click")
			var tags: Array[Rect2] = g.place_view._frame.layout()
			for i in tags.size():
				for j in i:
					assert_false(tags[i].intersects(tags[j]), "%s: names %d and %d" % [r.id, i, j])
				for s in g.place_view._signs.get_children():
					assert_false(s.get_global_rect().intersects(tags[i]) and not s.is_queued_for_deletion(), "a name under a button")


func test_cars_have_their_real_size():
	for m in CarCatalog.all():
		assert_true(CarSize.LENGTH_M.has(m.id), m.id)
		assert_between(CarSize.length_m(m.id), 2.8, 6.9, m.id)
	var view: PlaceView = g.place_view
	view.set_picture(null)
	for id in ["kanzai_mame", "vortek_bullnose"]:
		view.add_car(id, Livery.new(), Vector2(300, 200), 1.0, {"id": id, "name": id})
	assert_lt(view.things[0].at.size.x, view.things[1].at.size.x, "a roadster is shorter than a pickup")
	assert_almost_eq(view.things[1].at.size.x, 4.8 * CarSize.PX_PER_M, 0.5)


func test_your_car_fits_your_garage():
	# A waist-high bench is 0.9 m; the car must be in proportion with it.
	var bench := 41.0 / 0.9
	assert_almost_eq(CarSize.PX_PER_M * g.GARAGE_SCALE / bench, 1.0, 0.15)
	for m in CarCatalog.all():
		var w := CarSize.width(m.id, g.GARAGE_SCALE)
		assert_lt(w, 330.0, m.id)
