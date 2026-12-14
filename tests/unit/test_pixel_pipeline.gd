extends GutTest
## A synthetic "Gemini" picture: a 24×10 pixel sprite in master-palette colours, blown up ×4 on a
## white background with a little colour noise — the pipeline must give the sprite back.

const W := 24
const H := 10


func _sprite() -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pal: PackedColorArray = PixelPipeline.MASTER_PALETTE
	for y in range(2, H):
		for x in range(1, W - 1):
			img.set_pixel(x, y, pal[(x / 4 + y / 3) % 6])
	return img


func _gemini(src: Image, scale: int) -> Image:
	var big := Image.create(W * scale + 8, H * scale + 8, false, Image.FORMAT_RGBA8)
	big.fill(Color.WHITE)
	for y in H:
		for x in W:
			var c := src.get_pixel(x, y)
			if c.a < 0.5:
				continue
			for dy in scale:
				for dx in scale:
					big.set_pixel(4 + x * scale + dx, 4 + y * scale + dy, c)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 25:
		var px := rng.randi_range(0, big.get_width() - 1)
		var py := rng.randi_range(0, big.get_height() - 1)
		var c := big.get_pixel(px, py)
		big.set_pixel(px, py, Color(clampf(c.r + 0.03, 0, 1), c.g, clampf(c.b - 0.02, 0, 1), c.a))
	return big


func test_detects_the_pixel_scale():
	assert_eq(PixelPipeline.detect_scale(_gemini(_sprite(), 4)), 4)
	assert_eq(PixelPipeline.detect_scale(_gemini(_sprite(), 3)), 3)
	assert_eq(PixelPipeline.detect_scale(_sprite()), 1)


func test_round_trip_gives_the_sprite_back():
	var src := _sprite()
	var out := PixelPipeline.clean(_gemini(src, 4))
	assert_eq(out.get_size(), Vector2i(W + 2, H + 2), "the white margin is one pixel each side")
	var diff := 0
	for y in H:
		for x in W:
			var a := src.get_pixel(x, y)
			var b := out.get_pixel(x + 1, y + 1)
			if (a.a < 0.5) != (b.a < 0.5) or (a.a >= 0.5 and not a.is_equal_approx(b)):
				diff += 1
	assert_eq(diff, 0)


func test_background_removed_and_palette_only():
	var out := PixelPipeline.clean(_gemini(_sprite(), 4))
	assert_eq(out.get_pixel(0, 0).a, 0.0)
	for y in out.get_height():
		for x in out.get_width():
			var c := out.get_pixel(x, y)
			if c.a > 0.0:
				assert_true(PixelPipeline.MASTER_PALETTE.has(Color(c.r, c.g, c.b, 1.0)), "%s at %d,%d" % [c, x, y])


func test_master_palette():
	assert_eq(PixelPipeline.MASTER_PALETTE.size(), 48)
	for hex in Livery.PALETTE:
		assert_true(PixelPipeline.MASTER_PALETTE.has(Color(hex)))
