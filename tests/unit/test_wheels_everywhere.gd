extends GutTest
## Every car stands on the same painted wheels wherever it is shown: on the strip and in the garage (CarView), and in
## every list, card and button (CarThumb). Until 0.18.1 the lists showed the picture's own wheels, and the 22 cars
## that came in then were drawn with grey tyres and blank grey hubs: tyres and rims looked bad again there.


func _ids() -> Array:
	var out: Array = []
	for m in CarCatalog.all():
		out.append(m.id)
	return out


func _dark_share(img: Image, c: Vector2, r: float) -> float:
	var hits := 0
	for i in 32:
		var p: Vector2 = c + Vector2.from_angle(TAU * i / 32.0) * r
		var col := img.get_pixel(clampi(floori(p.x), 0, img.get_width() - 1), clampi(floori(p.y), 0, img.get_height() - 1))
		hits += int(col.a > 0.5 and col.v < 0.36)
	return hits / 32.0


func test_every_cars_wheels_sit_on_its_tyres_at_a_sane_size():
	for id in _ids():
		var layers := ArtLibrary.car_layers(id)
		var t: Texture2D = layers.detail
		var wheels: Array = ArtLibrary.car_anchors(id).get("wheels", [])
		assert_eq(wheels.size(), 2, id + ": two wheels")
		if wheels.size() != 2:
			continue
		assert_lt(wheels[0].x, wheels[1].x, id + ": rear first")
		assert_gt(wheels[1].x - wheels[0].x, wheels[0].z + wheels[1].z, id + ": the wheels don't overlap")
		for w in wheels:
			assert_between(w.z, 6.0, 15.0, "%s: wheel radius %.1f px" % [id, w.z])
			assert_between(w.z / t.get_width(), 0.055, 0.15, id + ": wheel against the car's length")
			var gap: float = t.get_height() - (w.y + w.z)
			assert_between(gap, -0.6, 1.6, "%s: wheel %.1f px off the ground" % [id, gap])
			assert_between(w.x, w.z - 2.0, t.get_width() - w.z + 2.0, id + ": inside the picture")


func test_every_list_picture_stands_on_black_tyres_with_a_rim():
	for id in _ids():
		var l := CarThumb.factory_paint(id)
		l.rim_color = "f0f0f0"
		var img := CarThumb.image(id, l)
		var bare := CarThumb.image(id, l, false)
		for w in ArtLibrary.car_anchors(id).get("wheels", []):
			var c := Vector2(w.x, w.y)
			var tyre: float = WheelArt.TYRES[WheelArt.tyre_for(id)].rim
			# The shoulder of the tread, outside any writing or white wall: black all the way round, not the sheet's grey.
			assert_gt(_dark_share(img, c, w.z * 0.92), 0.8, "%s: black tyre at %s" % [id, c])
			# A light rim inside it, where the factory picture may have a blank hub.
			var light := 0
			var changed := 0
			for i in 24:
				var p: Vector2 = c + Vector2.from_angle(TAU * i / 24.0) * w.z * tyre * 0.8
				var q := Vector2i(clampi(floori(p.x), 0, img.get_width() - 1), clampi(floori(p.y), 0, img.get_height() - 1))
				light += int(img.get_pixelv(q).v > 0.4)
				changed += int(not img.get_pixelv(q).is_equal_approx(bare.get_pixelv(q)))
			assert_gt(light, 4, "%s: a rim shows at %s" % [id, c])
			assert_gt(changed, 12, "%s: the painted wheel covers the picture's own at %s" % [id, c])


func test_list_pictures_follow_the_rim_and_its_colour():
	var a := Livery.factory(3, "nordvik_mus")
	var b := Livery.factory(3, "nordvik_mus")
	b.wheel_style = "deep_dish"
	b.rim_color = "e0b020"
	assert_ne(CarThumb.texture("nordvik_mus", a), CarThumb.texture("nordvik_mus", b), "another rim is another picture")
	var img := CarThumb.texture("nordvik_mus", b).get_image()
	var w: Vector3 = ArtLibrary.car_anchors("nordvik_mus").wheels[0]
	var gold := 0
	for y in range(int(w.y - w.z * 0.5), int(w.y + w.z * 0.5)):
		for x in range(int(w.x - w.z * 0.5), int(w.x + w.z * 0.5)):
			var c := img.get_pixel(x, y)
			gold += int(c.r > 0.45 and c.g > 0.3 and c.b < c.r * 0.6)
	assert_gt(gold, 5, "the gold rim shows in the list")


func test_the_body_is_measured_without_the_painted_wheels():
	var bare := CarThumb.image("vortek_stinger_gt", Livery.new(), false)
	var detail: Texture2D = ArtLibrary.car_layers("vortek_stinger_gt").detail
	assert_eq(bare.get_size(), Vector2i(detail.get_size()))
	var w: Vector3 = ArtLibrary.car_anchors("vortek_stinger_gt").wheels[0]
	var src := detail.get_image()
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	assert_eq(bare.get_pixel(int(w.x), int(w.y)), src.get_pixel(int(w.x), int(w.y)), "CarShape sees the picture as drawn")


func test_each_wheel_turns_by_its_own_size():
	var v := CarView.new()
	v.model_id = "kanzai_kamakiri"  # small wheels at the back, big slicks at the front
	add_child_autofree(v)
	v.animate(10.0, 0.0, {}, 0.02, 24.0)
	var wheels := v.sprite_wheels()
	var rolled := 10.0 * 24.0 * 0.02
	assert_almost_eq(v.wheel_angle, rolled / CarView.WHEEL_R, 0.0001)
	assert_ne(wheels[0].z, wheels[1].z)
	for w in wheels:  # the road it covered over its own radius, not over a stock wheel's
		assert_almost_eq(v.wheel_turn(w.z), rolled / w.z, 0.0001)


# --- the tyres and wheels you buy show on the car ------------------------------------------------------------

func _slot_parts(slot: String) -> Array:
	var out: Array = []
	for p in PartCatalog.all() + PartCatalog.black():
		if p.slot == slot:
			out.append(p.id)
	return out


func _stock_tyre(id: String) -> String:
	return CarCatalog.get_model(id).stock_parts.get("tyres", "")


func test_every_tyre_and_wheel_part_has_a_look():
	for id in _slot_parts("tyres"):
		assert_true(WheelArt.TYRE_PARTS.has(id), id + " has a look")
		assert_true(WheelArt.TYRES.has(WheelArt.TYRE_PARTS[id][0]) if WheelArt.TYRE_PARTS.has(id) else false, id + ": a tyre that is drawn")
	for id in _slot_parts("wheels"):
		assert_true(WheelArt.WHEEL_PARTS.has(id), id + " has a look")


func test_fitting_any_tyre_or_wheel_part_changes_the_drawn_wheels():
	var model := "vortek_stinger_gt"  # rear-wheel drive, on street radials from the factory
	var l := Livery.factory(3, model)
	var stock_look := WheelArt.look(model, _stock_tyre(model), "", l.wheel_style, l.colour("rim_color"))
	var stock_pic := CarThumb.image(model, l, true, _stock_tyre(model), "")
	for part in _slot_parts("tyres") + _slot_parts("wheels"):
		if part == _stock_tyre(model):
			continue
		var tyre: String = part if part in _slot_parts("tyres") else _stock_tyre(model)
		var wheel: String = part if part in _slot_parts("wheels") else ""
		var look := WheelArt.look(model, tyre, wheel, l.wheel_style, l.colour("rim_color"))
		assert_ne(str(look), str(stock_look), part + " changes the wheels")
		var v := CarView.new()
		v.model_id = model
		v.livery = l
		v.tyre_part = tyre
		v.wheel_part = wheel
		assert_eq(str(v.wheel_looks()), str(look), part + ": the strip and the garage draw it")
		v.free()
		var pic := CarThumb.image(model, l, true, tyre, wheel)
		var differ := 0
		for y in pic.get_height():
			for x in pic.get_width():
				differ += int(not pic.get_pixel(x, y).is_equal_approx(stock_pic.get_pixel(x, y)))
		assert_gt(differ, 10, part + " shows in the list picture")


func test_drag_parts_look_like_drag_parts():
	var l := Livery.factory(3, "vortek_stinger_gt")
	var c := l.colour("rim_color")
	var slicks := WheelArt.look("vortek_stinger_gt", "et_slick", "", l.wheel_style, c)
	assert_gt(slicks[0].scale, 1.1, "slicks stand taller at the back")
	assert_gt(slicks[0].width, 1.3, "and fatter")
	assert_eq(slicks[1].scale, 1.0, "the fronts stay as they were")
	assert_eq(slicks[1].tyre, WheelArt.factory("vortek_stinger_gt")[1])
	var skinny := WheelArt.look("vortek_stinger_gt", "et_slick", "skinnies", l.wheel_style, c)
	assert_eq(skinny[1].tyre, "skinny")
	assert_lt(skinny[1].width, 0.6, "skinny front runners")
	assert_eq(skinny[0].style, "drag_star", "a drag wheel set brings its own rims")
	var bead := WheelArt.look("vortek_stinger_gt", "", "beadlock_wheels", l.wheel_style, c)
	assert_true(bead[0].bolts, "beadlocks on the driven wheels")
	assert_false(bead[1].bolts)
	assert_eq(bead[0].colour, c, "in the STYLE page's rim colour")
	assert_eq(WheelArt.look("vortek_stinger_gt", "", "carbon_wheels", l.wheel_style, c)[0].colour, Color("2a2a30"), "carbon is black")
	assert_eq(WheelArt.look("vortek_stinger_gt", "", "", "mesh", c)[0].style, "mesh", "without a wheel part the STYLE page's rim")
	# A front-wheel drive car puts its slicks in front and its skinnies behind.
	var fwd := WheelArt.look("kanzai_kamakiri", "pro_slick", "skinnies", "five_spoke", c)
	assert_true(fwd[1].driven and not fwd[0].driven)
	assert_eq(fwd[0].tyre, "skinny")
	var bolts := WheelArt.front("drag_star", "slick", Color.WHITE, false, true).get_image()
	var plain := WheelArt.front("drag_star", "slick", Color.WHITE).get_image()
	assert_ne(bolts.get_data(), plain.get_data(), "the beadlock ring is drawn")


func test_bigger_or_smaller_tyres_stay_on_the_ground():
	for id in _ids():
		var own: Array = ArtLibrary.car_anchors(id).get("wheels", [])
		for tyre in _slot_parts("tyres"):
			for wheel in [""] + _slot_parts("wheels"):
				var fitted := WheelArt.fitted(own, WheelArt.look(id, tyre, wheel, "five_spoke", Color.WHITE))
				for i in own.size():
					assert_almost_eq(fitted[i].y + fitted[i].z, own[i].y + own[i].z, 0.001, "%s %s %s" % [id, tyre, wheel])
					assert_almost_eq(fitted[i].x, own[i].x, 0.001)


func test_the_car_in_the_round_wears_them_too():
	var l := Livery.factory(3, "vortek_stinger_gt")
	var plain := Car3D.make("vortek_stinger_gt", l)
	var drag := Car3D.make("vortek_stinger_gt", l, "et_slick", false, "skinnies")
	add_child_autofree(plain)
	add_child_autofree(drag)
	var r_plain: float = plain.wheel_nodes[0].get_meta("r")
	var r_rear: float = drag.wheel_nodes[0].get_meta("r")
	var r_front: float = drag.wheel_nodes[2].get_meta("r")
	assert_gt(r_rear, r_plain * 1.1, "the slicks stand taller")
	for car in [plain, drag]:
		for w in car.wheel_nodes:  # every hub as high as its tyre: on the ground
			assert_almost_eq(w.get_parent().position.y, float(w.get_meta("r")), 0.001)
	assert_ne(r_front, r_rear)


func test_saved_cars_keep_their_tyres_and_wheels():
	var b := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))
	assert_eq(b.install(PartCatalog.get_part("et_slick")), "")
	assert_eq(b.install(PartCatalog.get_part("beadlock_wheels")), "")
	var d := CarSave.to_dict(b, Livery.new())
	var back := CarSave.parse(JSON.parse_string(JSON.stringify(d)))
	assert_eq(back.parts.tyres.id, "et_slick")
	assert_eq(back.parts.wheels.id, "beadlock_wheels")
	assert_eq(CarThumb.fit_of(d), ["et_slick", "beadlock_wheels"])
