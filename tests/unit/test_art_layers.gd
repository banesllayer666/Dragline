extends GutTest

const OUT := "user://test_art_out"
const IN := "user://test_art_in.png"


## 12×6 car-ish sprite: outline (black), body (magenta key), stripe (cyan key), roof (yellow key),
## a window (light blue), blown up ×3 on white.
func _gemini() -> Image:
	var small := Image.create(12, 6, false, Image.FORMAT_RGBA8)
	small.fill(Color.WHITE)
	for x in range(1, 11):
		small.set_pixel(x, 5, Color.BLACK)
		for y in range(3, 5):
			small.set_pixel(x, y, PixelPipeline.KEYS.body)
		small.set_pixel(x, 3, PixelPipeline.KEYS.stripe)
	for x in range(3, 8):
		small.set_pixel(x, 2, PixelPipeline.KEYS.roof)
	small.set_pixel(4, 2, Color("9cd3f0"))
	var big := Image.create(36, 18, false, Image.FORMAT_RGBA8)
	for y in 18:
		for x in 36:
			big.set_pixel(x, y, small.get_pixel(x / 3, y / 3))
	return big


func after_each():
	if FileAccess.file_exists(IN):
		DirAccess.remove_absolute(IN)
	for f in ["detail", "body", "stripe", "roof"]:
		var p := OUT.path_join(f + ".png")
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func test_slice_into_masks_and_detail():
	var layers := PixelPipeline.import_car(_gemini())
	assert_eq(layers.keys(), ["detail", "body", "stripe", "roof"])
	var body: Image = layers.body
	assert_eq(body.get_size(), Vector2i(10, 4), "cropped to the car")
	assert_eq(body.get_pixel(4, 2), Color.WHITE, "body mask")
	assert_eq(body.get_pixel(4, 1).a, 0.0, "stripe pixel isn't body")
	assert_eq(layers.stripe.get_pixel(4, 1), Color.WHITE)
	assert_eq(layers.roof.get_pixel(5, 0), Color.WHITE)
	var detail: Image = layers.detail
	assert_eq(detail.get_pixel(4, 3), Color.BLACK, "outline kept in the detail layer")
	assert_eq(detail.get_pixel(3, 0), Color("9cd3f0"), "window kept")
	assert_eq(detail.get_pixel(4, 2).a, 0.0, "no key colours in the detail layer")
	assert_eq(detail.get_pixel(0, 0).a, 0.0, "background gone")


func test_import_tool_writes_pngs():
	_gemini().save_png(IN)
	assert_eq(PixelPipeline.import_to_dir(IN, OUT), OK)
	for f in ["detail", "body", "stripe", "roof"]:
		assert_true(FileAccess.file_exists(OUT.path_join(f + ".png")), f)
	assert_ne(PixelPipeline.import_to_dir("user://nope.png", OUT), OK)
