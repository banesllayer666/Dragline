extends GutTest
## The art that ships with the game loads from res:// and drives the race car.


func before_each():
	ArtLibrary.override_dir = ""
	ArtLibrary.clear_cache()


func after_each():
	ArtLibrary.clear_cache()


func test_stinger_gt_art_has_all_layers():
	var layers := ArtLibrary.car_layers("vortek_stinger_gt")
	for name in ["detail", "body", "stripe", "roof"]:
		assert_true(layers.has(name), "missing layer " + name)
	var tex: Texture2D = layers.get("detail")
	assert_not_null(tex)
	if tex != null:
		assert_between(tex.get_width(), 90, 130)
		assert_between(tex.get_height(), 24, 48)


func test_every_car_model_has_art_the_style_options_fit_on():
	for m in CarCatalog.all():
		var layers := ArtLibrary.car_layers(m.id)
		assert_eq(layers.size(), 4, m.id)
		var a := ArtLibrary.car_anchors(m.id)
		var wheels: Array = a.get("wheels", [])
		assert_eq(wheels.size(), 2, m.id + " wheels")
		if wheels.size() == 2:
			var h: int = (layers.detail as Texture2D).get_height()
			assert_between(wheels[0].y + wheels[0].z, h - 1.5, h + 0.5, m.id + " stands on the ground")
			assert_gt(wheels[1].x - wheels[0].x, 45.0, m.id)
		var glass: Image = a.get("glass")
		if m.id not in ["ashdown_bluebird", "vortek_rail", "brennwald_duene"]:  # open cars
			assert_gt(glass.get_used_rect().size.x, 15, m.id + " glass")


func test_every_venue_has_a_backdrop():
	var n := 0
	for r in WorldData.regions():
		for v in WorldData.venues_in(r.id):
			n += 1
			assert_not_null(ArtLibrary.backdrop(v.id), v.id)
	assert_eq(n, 29)


func test_race_car_draws_the_stinger_art_by_default():
	var v: CarView = add_child_autofree(CarView.new())
	v.queue_redraw()
	await wait_process_frames(2)
	assert_true(v.using_sprites)
	assert_true(v.sprite_rect().size.x > 0)
