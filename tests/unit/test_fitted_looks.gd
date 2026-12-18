extends GutTest
## The tyres and wheels a car has on, and the marks for its wins, show the same everywhere (0.20.1, after the EGM review
## of 0.20.0): a fitted tyre smaller than the one in the art leaves nothing of the old one round it, online opponents and
## ghosts show their fitted wheels, and the win marks read right on cars that face left and in list pictures.

const STOCK := "res://data/cars/vortek_stinger_gt.tres"
## A tyre smaller than the drag tyres about 50 models come on, and one bigger than any.
const SIZES := ["street_radial", "pro_slick"]


func _ids() -> Array:
	var out: Array = []
	for m in CarCatalog.all():
		out.append(m.id)
	return out


func _hole(c: Color) -> bool:
	return c.a < 0.02 or c.is_equal_approx(ArtLibrary.WELL)


func _pixels(t: Texture2D) -> Image:
	var img: Image = t.get_image().duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


# --- the art's own tyre goes ------------------------------------------------------------------

func test_every_model_has_its_own_wheels_cut_out_of_the_art():
	for id in _ids():
		var open := _pixels(ArtLibrary.car_layers_open(id).detail)
		var art := _pixels(ArtLibrary.car_layers(id).detail)
		var left := 0
		var was := 0
		for w in ArtLibrary.car_anchors(id).wheels:
			for y in open.get_height():
				for x in open.get_width():
					if Vector2(x + 0.5, y + 0.5).distance_to(Vector2(w.x, w.y)) <= w.z + 1.0:
						left += int(not _hole(open.get_pixel(x, y)))
						was += int(art.get_pixel(x, y).a > 0.5 and not art.get_pixel(x, y).is_equal_approx(ArtLibrary.WELL))
		assert_eq(left, 0, "%s: pixels of the art's own wheels left" % id)
		assert_gt(was, 20, "%s: the art itself still has its wheels (the cut works on a copy)" % id)


func test_every_model_with_a_small_and_a_big_tyre_shows_no_old_tyre_round_it():
	for id in _ids():
		var anchors: Array = ArtLibrary.car_anchors(id).wheels
		for tyre in SIZES:
			var l := CarThumb.factory_paint(id)
			var img := CarThumb.image(id, l, true, tyre, "")
			var at := WheelArt.fitted(anchors, WheelArt.look(id, tyre, "", l.wheel_style, l.colour("rim_color")))
			var bad := 0
			for i in anchors.size():
				var old: Vector3 = anchors[i]
				var now: Vector3 = at[i]
				for y in img.get_height():
					for x in img.get_width():
						var p := Vector2(x + 0.5, y + 0.5)
						# Where the old tyre was and the fitted one isn't (past its outline and the pixels it shares).
						if p.distance_to(Vector2(old.x, old.y)) <= old.z + 1.0 and p.distance_to(Vector2(now.x, now.y)) > now.z + 1.5:
							bad += int(not _hole(img.get_pixel(x, y)))
			assert_eq(bad, 0, "%s with %s: pixels of the art's own tyre round the fitted one" % [id, tyre])


func test_a_smaller_tyre_sits_in_a_dark_wheel_well_not_a_see_through_hole():
	var id := "vortek_reaper"  # et_slick from the factory: street radials are 13 % smaller
	var l := CarThumb.factory_paint(id)
	var img := CarThumb.image(id, l, true, "street_radial", "")
	var rear: Vector3 = ArtLibrary.car_anchors(id).wheels[0]
	var now: Vector3 = WheelArt.fitted([rear], WheelArt.look(id, "street_radial", "", l.wheel_style, Color.WHITE))[0]
	assert_lt(now.z, rear.z - 0.5, "it is smaller")
	var above := Vector2i(int(rear.x), int(now.y - now.z - 1.5))
	assert_true(img.get_pixelv(above).is_equal_approx(ArtLibrary.WELL), "over the smaller tyre: the dark of the arch")


func test_tools_can_still_draw_the_art_with_its_own_wheels():
	var v := CarView.new()
	v.keep_art_wheels = true
	v.model_id = "vortek_reaper"
	assert_true(v.sprite_rect().size.x > 0.0)
	v.free()


# --- fitted wheels travel with the car --------------------------------------------------------

func test_fit_is_cleaned_from_the_network():
	assert_eq(WheelArt.clean_fit(["et_slick", "beadlock_wheels"]), ["et_slick", "beadlock_wheels"])
	assert_eq(WheelArt.clean_fit(["rocket_tyres", 5]), ["", ""], "only parts that are drawn")
	assert_eq(WheelArt.clean_fit("et_slick"), ["", ""])
	assert_eq(WheelArt.clean_fit(null), ["", ""])
	assert_eq(WheelArt.clean_fit(["", "skinnies", "extra"]), ["", ""], "two, no more")
	assert_eq(WheelArt.fit_of(null), ["", ""])


func test_online_car_round_trip_carries_its_wheels():
	var lb := Loopback.new(2)
	lb.join(1, "Ana")
	lb.join(2, "Bo")
	var car := NetProtocol.spec_to_dict(load(STOCK))
	lb.send(1, {"t": "set_car", "car": car, "look": Livery.random_for(5).to_dict(), "fit": ["et_slick", "beadlock_wheels"]})
	lb.send(2, {"t": "set_car", "car": car, "look": Livery.random_for(6).to_dict(), "fit": ["nitro_tyres", {"x": 1}]})
	lb.send(1, {"t": "create_room", "format": "wide", "size": 3})
	lb.send(2, {"t": "join_room", "room": lb.room().id})
	lb.send(1, {"t": "start_room"})
	lb.tick()
	var nr: NetRace = lb.clients[2].race
	assert_eq(nr.fits[0], ["et_slick", "beadlock_wheels"], "Ana's wheels reach Bo")
	assert_eq(nr.fits[1], ["", ""], "rubbish from the network: its own wheels")
	assert_eq(nr.fits.size(), nr.looks.size(), "every lane, the computer's too")


func test_net_send_car_includes_the_fitted_wheels():
	var sent: Array[Dictionary] = []
	Net.transport = func(m): sent.append(m)
	var was := Session.build
	Session.build = CarBuild.brand_new(CarCatalog.get_model("vortek_reaper"))
	Net.send_car()
	assert_eq(sent[0].fit, WheelArt.fit_of(Session.build))
	assert_eq(sent[0].fit[0], "et_slick", "the slicks it came on")
	Net.transport = Callable()
	Session.build = was


func test_online_lane_and_ghost_lane_show_fitted_wheels():
	Net.disconnect_from_server()
	Net.transport = func(_m): pass
	Net.receive({"t": "welcome", "id": 5.0})
	var car := NetProtocol.spec_to_dict(load(STOCK))
	Net.receive({"t": "race", "race_id": 1.0, "label": "x", "seed": 1.0, "lanes": [
		{"name": "Me", "peer": 5.0, "profile": "", "car": car, "look": Session.livery.to_dict()},
		{"name": "Bo", "peer": 9.0, "profile": "", "car": car, "look": Livery.random_for(12).to_dict(), "fit": ["drag_radial", "forged_wheels"]}]})
	var scene = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.scene_changer = func(_p): pass
	assert_eq([scene.lane_views[1].tyre_part, scene.lane_views[1].wheel_part], ["drag_radial", "forged_wheels"])
	Net.disconnect_from_server()
	Net.transport = Callable()


func test_a_ghost_keeps_its_wheels_over_the_wire():
	var run := DragRun.new(load(STOCK), ChristmasTree.TreeType.PRO, 1)
	var d := AiDriver.new(AiProfile.get_profile("veteran"), 1)
	var guard := 0
	while run.phase != DragRun.Phase.FINISHED and guard < 6000:
		run.step(d.input_for(run), 1.0 / 120.0)
		guard += 1
	var g := Ghost.from_run(run, Livery.random_for(3), ["semi_slick", "skinnies"])
	assert_eq(g.fit, ["semi_slick", "skinnies"])
	var back := Ghost.clean(JSON.parse_string(JSON.stringify(g)))
	assert_eq(back.fit, ["semi_slick", "skinnies"])
	g.fit = ["semi_slick; drop table", "skinnies"]
	assert_eq(Ghost.clean(JSON.parse_string(JSON.stringify(g))).fit, ["", "skinnies"])


func test_cars_for_sale_stand_on_their_wheels():
	Session.start_career("normal", 4)
	var c := Session.career
	var b := CarBuild.brand_new(CarCatalog.get_model("vortek_reaper"))
	c.car_offers = [{"kind": "classified", "car": CarSave.to_dict(b, Livery.new()), "price": 9000}]
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	await wait_process_frames(2)
	g.go_to("car_lot")
	await wait_process_frames(2)
	var shown: Array = g.place_view.cars.filter(func(v): return v.model_id == "vortek_reaper")
	assert_eq(shown.size(), 1)
	if not shown.is_empty():
		assert_eq(shown[0].tyre_part, "et_slick")


# --- win marks ----------------------------------------------------------------------------------

func test_a_new_careers_car_counts_its_wins():
	Session.start_career("normal", 4)
	assert_eq(Session.livery.mark, "count")
	Session.livery.wins = 3
	assert_eq(WinMarks.shapes(Session.livery, Rect2(-107, -36, 107, 36))[0].text, "3 WINS")


## Where each pixel of `shapes` shows on screen, `mirror` -1 for a car turned round: Vector2i -> colour, from the
## block's left edge.
func _screen(shapes: Array, mirror: int) -> Dictionary:
	var out := {}
	var px: Array = shapes.filter(func(m): return m.has("rect"))
	var xs: Array = px.map(func(m): return m.rect.position.x if mirror > 0 else -m.rect.end.x)
	var lo: float = xs.min()
	for i in px.size():
		out[Vector2i(int(xs[i] - lo), int(px[i].rect.position.y))] = px[i].color.to_html()
	return out


func test_marks_are_not_mirrored_on_a_car_facing_left():
	var rect := Rect2(-107, -36, 107, 36)
	var l := Livery.new()
	l.wins = 13
	for kind in ["logo", "tally"]:
		l.mark = kind
		for logo in ["skull", "flag", "bolt"]:
			l.mark_logo = logo
			var s := WinMarks.shapes(l, rect)
			assert_eq(_screen(WinMarks.mirrored(s), -1), _screen(s, 1), "%s %s reads the same on a car turned round" % [kind, logo])
	l.mark = "logo"
	l.mark_logo = "star"
	var s := WinMarks.shapes(l, rect)
	var m := WinMarks.mirrored(s)
	var text: Dictionary = s.filter(func(x): return x.has("text"))[0]
	var moved: Dictionary = m.filter(func(x): return x.has("text"))[0]
	var icons_end: float = m.filter(func(x): return x.has("rect")).map(func(x): return -x.rect.end.x).max()
	assert_gt(-(moved.at.x + moved.w), icons_end, "on screen the number still comes after the pictures")
	assert_eq(text.text, moved.text)
	l.mark = "count"
	s = WinMarks.shapes(l, rect)
	assert_eq(WinMarks.mirrored(s)[0].at, s[0].at, "the count alone stays put; CarView turns its letters back")


func test_own_picture_is_flipped_back_on_a_car_facing_left():
	var l := Livery.new()
	l.mark = "logo"
	l.mark_logo = "custom"
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color.RED)
	l.mark_image = Marshalls.raw_to_base64(img.save_png_to_buffer())
	l.wins = 2
	var m := WinMarks.mirrored(WinMarks.shapes(l, Rect2(-107, -36, 107, 36)))
	assert_eq(m.filter(func(x): return x.get("flip", false)).size(), 2)


func test_a_car_facing_left_draws_its_marks():
	var l := Livery.new()
	l.mark = "logo"
	l.wins = 4
	var v: CarView = add_child_autofree(CarView.new())
	v.livery = l
	v.mirrored = true
	v.scale = Vector2(-1, 1)
	v.queue_redraw()
	await wait_process_frames(2)
	assert_gt(v.drew_marks, 0)


func test_list_pictures_show_the_win_marks():
	var id := "vortek_stinger_gt"
	var l := CarThumb.factory_paint(id)
	l.number = -1
	var plain := CarThumb.image(id, l)
	l.wins = 3
	for kind in ["count", "tally", "logo"]:
		l.mark = kind
		var marked := CarThumb.image(id, l)
		var changed := 0
		for y in plain.get_height():
			for x in plain.get_width():
				changed += int(not plain.get_pixel(x, y).is_equal_approx(marked.get_pixel(x, y)))
		assert_gt(changed, 8, kind + " shows in the list picture")
	l.mark = "none"
	assert_eq(CarThumb.image(id, l).get_data(), plain.get_data(), "no marks chosen: none drawn")
	l.mark = "count"
	assert_ne(CarThumb.texture(id, l), CarThumb.texture(id, CarThumb.factory_paint(id)), "the cache tells them apart")


func test_glyphs_cover_the_count_in_both_languages():
	for word in ["%d WINS", "1 WIN", "%d VITÓRIAS", "1 VITÓRIA", "x25"]:
		var text: String = word.replace("%d", "12")
		var dots := WinMarks.text_pixels(text, Vector2.ZERO)
		var letters := text.replace(" ", "").length()
		assert_gt(dots.size(), letters * 4, text + ": every letter drawn")
