extends GutTest
## Regression tests for the stage-9a final review: realistic Gemini-like pictures.

const PAL := ["c8282d", "2d6ac8", "141018", "9cd3f0", "e0b020", "2da84a"]


## A 40×14 art sprite (with transparent margin rows/cols).
func _sprite() -> Image:
	var img := Image.create(40, 14, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(3, 13):
		for x in range(2, 38):
			img.set_pixel(x, y, Color(PAL[(x / 5 + y / 4) % PAL.size()]))
	return img


## Blow up by a (possibly fractional) scale onto a canvas with a big margin; optional noise and
## an off-white gradient background.
func _picture(src: Image, scale: float, noise: float, gradient: bool) -> Image:
	var w := int(src.get_width() * scale) + 120
	var h := int(src.get_height() * scale) + 120
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for y in h:
		for x in w:
			var sx := int((x - 60) / scale)
			var sy := int((y - 60) / scale)
			var c := Color(0.97, 0.97, 0.96) if not gradient else Color(0.97, 0.97, 0.96).lerp(Color(0.87, 0.87, 0.85), float(y) / h)
			if x >= 60 and y >= 60 and sx < src.get_width() and sy < src.get_height() and src.get_pixel(sx, sy).a > 0.5:
				c = src.get_pixel(sx, sy)
			if noise > 0.0:
				var n := rng.randf_range(-noise, noise)
				c = Color(clampf(c.r + n, 0, 1), clampf(c.g + n, 0, 1), clampf(c.b - n, 0, 1))
			img.set_pixel(x, y, c)
	return img


func _layers(img: Image) -> Dictionary:
	return PixelPipeline.import_car(img)


func test_cropped_to_the_car():
	var layers := _layers(_picture(_sprite(), 6.0, 0.0, false))
	var d: Image = layers.detail
	assert_eq(d.get_size(), Vector2i(36, 10), "margins cropped away")
	assert_eq(d.get_used_rect(), Rect2i(0, 0, 36, 10))


func test_fractional_scale_found():
	var d: Image = _layers(_picture(_sprite(), 9.3, 0.0, false)).detail
	assert_between(d.get_width(), 35, 37)
	assert_between(d.get_height(), 9, 11)


func test_noise_and_gradient_background():
	var d: Image = _layers(_picture(_sprite(), 8.0, 12.0 / 255.0, true)).detail
	assert_eq(d.get_size(), Vector2i(36, 10))
	var light := 0
	for y in d.get_height():
		for x in d.get_width():
			var c := d.get_pixel(x, y)
			if c.a > 0.5 and c.v > 0.85 and c.s < 0.15:
				light += 1
	assert_eq(light, 0, "no white fringe or background left")


func test_unreadable_grid_is_refused():
	var flat := Image.create(600, 400, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for y in 400:
		for x in 600:
			flat.set_pixel(x, y, Color(rng.randf(), rng.randf(), rng.randf()))
	assert_true(PixelPipeline.import_car(flat).is_empty(), "no pixel grid: refuse rather than import junk")
	assert_false(PixelPipeline.import_car(flat, 8.0).is_empty(), "a given scale overrides detection")


func test_shaded_keys_stay_in_their_zone_with_shading():
	var small := Image.create(10, 4, false, Image.FORMAT_RGBA8)
	small.fill(Color(0, 0, 0, 0))
	for x in 10:
		small.set_pixel(x, 0, Color("ff66ff"))  # highlight
		small.set_pixel(x, 1, Color("ff00ff"))  # base
		small.set_pixel(x, 2, Color("c000c0"))  # shadow
		small.set_pixel(x, 3, Color("141018"))  # outline
	var layers := PixelPipeline.slice_layers(small)
	for y in 3:
		assert_gt(layers.body.get_pixel(5, y).a, 0.5, "row %d is body" % y)
		assert_eq(layers.detail.get_pixel(5, y).a, 0.0)
	assert_lt(layers.body.get_pixel(5, 2).r, layers.body.get_pixel(5, 1).r, "shadow kept as a darker mask")
	assert_gt(layers.detail.get_pixel(5, 3).a, 0.5)


func test_sprite_anchored_on_the_ground_with_number():
	var dir := "user://test_sprite_anchor"
	DirAccess.make_dir_recursive_absolute(dir)
	var img := Image.create(100, 30, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	img.save_png(dir.path_join("detail.png"))
	ArtLibrary.override_dir = dir
	ArtLibrary.clear_cache()
	var v: CarView = add_child_autofree(CarView.new())
	v.livery = Livery.new()
	assert_eq(v.sprite_rect(), Rect2(-100, -30, 100, 30), "bottom-right corner on the origin")
	v.queue_redraw()
	await wait_process_frames(2)
	assert_true(v.using_sprites)
	assert_true(v.drew_number)
	ArtLibrary.override_dir = ""
	ArtLibrary.clear_cache()
	DirAccess.remove_absolute(dir.path_join("detail.png"))
