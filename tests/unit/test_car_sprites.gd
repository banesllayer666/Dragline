extends GutTest

const DIR := "user://test_sprites"


func before_each():
	DirAccess.make_dir_recursive_absolute(DIR)
	for name in ["detail", "body", "stripe", "roof"]:
		var img := Image.create(110, 40, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		img.set_pixel(10, 30, Color.WHITE if name != "detail" else Color.BLACK)
		img.save_png(DIR.path_join(name + ".png"))
	ArtLibrary.clear_cache()


func after_each():
	ArtLibrary.override_dir = ""
	ArtLibrary.clear_cache()
	for name in ["detail", "body", "stripe", "roof"]:
		var p := DIR.path_join(name + ".png")
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func test_layers_found_in_a_folder():
	ArtLibrary.override_dir = DIR
	var layers := ArtLibrary.car_layers("vortek_stinger_gt")
	assert_eq(layers.size(), 4)
	assert_true(layers.detail is Texture2D)


func test_no_art_means_no_layers():
	assert_true(ArtLibrary.car_layers("no_such_model").is_empty())


func test_car_view_uses_sprites_when_there_is_art():
	ArtLibrary.override_dir = DIR
	var v: CarView = add_child_autofree(CarView.new())
	v.livery = Livery.random_for(2)
	v.queue_redraw()
	await wait_process_frames(2)
	assert_true(v.using_sprites)
	assert_gt(v.draw_count, 0)


func test_car_view_placeholder_without_art():
	var v: CarView = add_child_autofree(CarView.new())
	v.model_id = "no_such_model"
	v.queue_redraw()
	await wait_process_frames(2)
	assert_false(v.using_sprites)
	assert_gt(v.draw_count, 0)
