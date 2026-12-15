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


func test_race_car_draws_the_stinger_art_by_default():
	var v: CarView = add_child_autofree(CarView.new())
	v.queue_redraw()
	await wait_process_frames(2)
	assert_true(v.using_sprites)
	assert_true(v.sprite_rect().size.x > 0)
