extends GutTest
## Everything shown with a picture has one, small enough for its place on the 480×270 screen.


func after_each():
	Session.career = null
	Session.event = null
	Session.reset_to_stock()


func _fits(tex: Texture2D, what: String, w: int, h: int) -> void:
	assert_not_null(tex, what)
	if tex != null:
		assert_between(tex.get_width(), 6, w, what)
		assert_between(tex.get_height(), 6, h, what)


func test_every_part_driver_tool_and_sponsor_has_a_picture():
	for p in PartCatalog.all():
		_fits(ArtLibrary.part(p.id), p.id, 64, 60)
	for rid in ["harlan", "sundown", "minato", "alpenfeld"]:
		for d in AiProfile.for_region(rid):
			_fits(ArtLibrary.portrait(d.id), d.id, 64, 64)
	for t in Career.TOOLS:
		_fits(ArtLibrary.ui("tools/" + t), t, 48, 48)
	for s in Livery.SPONSORS:
		_fits(ArtLibrary.sponsor(s), s, 56, 56)
	for n in ["title", "workshop"]:
		assert_eq(ArtLibrary.ui(n).get_size(), Vector2(480, 270), n)
	assert_null(ArtLibrary.part("nope"))


func test_every_tab_has_an_icon():
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	for t in g.TABS:
		assert_not_null(Icons.get_icon(t), t)
	assert_null(Icons.get_icon("nope"))


func test_the_parts_list_shows_the_pictures():
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.select_tab("parts")
	assert_gte(g._part_list.item_count, 5)
	for i in g._part_list.item_count:
		assert_not_null(g._part_list.get_item_icon(i))


func test_a_sheet_is_cut_into_its_pictures():
	var img := Image.create(400, 200, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	img.fill_rect(Rect2i(20, 20, 50, 60), Color("c8282d"))
	img.fill_rect(Rect2i(30, 30, 30, 40), Color.WHITE)  # a gap inside it
	img.fill_rect(Rect2i(320, 110, 40, 40), Color("2d6ac8"))
	var solid := PixelPipeline.import_sheet(img, 4, 2, 10.0)
	assert_eq(solid.size(), 8)
	assert_eq(solid[0].get_size(), Vector2i(5, 6))
	assert_gt(solid[0].get_pixel(2, 2).a, 0.5, "white inside a picture is paint")
	assert_eq(solid[7].get_size(), Vector2i(4, 4))
	assert_true(solid[1].is_empty())
	var holed := PixelPipeline.import_sheet(img, 4, 2, 10.0, true)
	assert_lt(holed[0].get_pixel(2, 2).a, 0.5, "unless gaps are asked for")
