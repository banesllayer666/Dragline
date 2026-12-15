extends GutTest
## Venue backdrops: imported Gemini night scenes behind the strip, scrolled with parallax.

const DIR := "user://test_backdrop"
const SHIPPED := ["harlan_dragway", "mill_road", "truck_stop", "sundown_speedway", "dry_lake", "route9",
	"bayside", "wangan", "container_yard"]


func after_each():
	ArtLibrary.override_dir = ""
	ArtLibrary.clear_cache()
	Session.venue_id = ""


## A 1600×900 picture of 320×180 art pixels (5×5 blocks), every block a different colour.
func _picture() -> Image:
	var img := Image.create(1600, 900, false, Image.FORMAT_RGBA8)
	for j in 180:
		for i in 320:
			img.fill_rect(Rect2i(i * 5, j * 5, 5, 5), Color8(i % 256, j, (i * 7 + j) % 256))
	return img


func test_backdrop_resampled_to_320_art_pixels():
	var px := PixelPipeline.import_backdrop(_picture())
	assert_eq(px.get_size(), Vector2i(320, 180))
	assert_eq(px.get_pixel(7, 9), Color8(7, 9, 58))


func test_backdrop_with_given_scale():
	var px := PixelPipeline.import_backdrop(_picture(), 5.0)
	assert_eq(px.get_width(), 320)


func test_import_writes_backdrop_png():
	DirAccess.make_dir_recursive_absolute(DIR)
	var src := DIR.path_join("pic.png")
	_picture().save_png(src)
	assert_eq(PixelPipeline.import_backdrop_to_dir(src, DIR), OK)
	assert_true(FileAccess.file_exists(DIR.path_join("backdrop.png")))
	ArtLibrary.override_dir = DIR
	assert_not_null(ArtLibrary.backdrop("anything"))
	DirAccess.remove_absolute(src)
	DirAccess.remove_absolute(DIR.path_join("backdrop.png"))


func test_shipped_venues_have_backdrops():
	for id in SHIPPED:
		var t := ArtLibrary.backdrop(id)
		assert_not_null(t, id)
		if t != null:
			assert_between(t.get_width(), 300, 340, id)


func test_unknown_venue_has_no_backdrop():
	assert_null(ArtLibrary.backdrop("no_such_venue"))


func _view(id: String) -> BackdropView:
	var b: BackdropView = add_child_autofree(BackdropView.new())
	b.venue_id = id
	return b


## Godot flips a negative-width rect in place: it covers x .. x + |width|.
func test_tiles_cover_the_screen_without_gaps_at_any_scroll():
	var b := _view("harlan_dragway")
	assert_true(b.has_art())
	for s in [0.0, 2000.0, 4908.0, 9736.0, 13000.0]:
		b.scroll_x = s
		var edge := 0.0
		for t: Rect2 in b.tiles():
			assert_lte(t.position.x, edge + 0.01, "no gap at scroll %s" % s)
			assert_eq(t.position.x, roundf(t.position.x), "whole pixels")
			edge = t.position.x + absf(t.size.x)
		assert_gte(edge, 480.0, "covered to the right edge at scroll %s" % s)


func test_every_other_tile_is_mirrored():
	var b := _view("harlan_dragway")
	b.scroll_x = 2000.0
	var tiles := b.tiles()
	assert_gt((tiles[0] as Rect2).size.x, 0.0)
	assert_lt((tiles[1] as Rect2).size.x, 0.0)


## The picture's ground line meets the far edge of the track, however many lanes there are.
func test_ground_line_follows_the_track_edge():
	var b := _view("harlan_dragway")
	for edge in [174.0, 134.0, 51.0]:
		b.ground_y = edge
		var t: Rect2 = b.tiles()[0]
		assert_almost_eq(t.position.y + t.size.y * BackdropView.GROUND_AT, edge, 1.0)
		assert_lte(t.position.y, 0.0, "no gap above the picture")


func test_view_is_behind_the_track():
	assert_lt(_view("harlan_dragway").layer, 0)


func test_view_scrolls_slower_than_the_camera():
	var b: BackdropView = add_child_autofree(BackdropView.new())
	b.venue_id = "harlan_dragway"
	var x0: float = (b.tiles()[0] as Rect2).position.x
	b.scroll_x = 1000.0
	var x1: float = (b.tiles()[0] as Rect2).position.x
	assert_ne(x0, x1)
	assert_lt(absf(x1 - x0), 200.0)


func test_view_without_art_draws_a_night_sky():
	var b: BackdropView = add_child_autofree(BackdropView.new())
	b.venue_id = "no_such_venue"
	assert_false(b.has_art())
	await wait_process_frames(2)
	assert_gt(b.draw_count, 0)


func test_race_shows_the_venue_backdrop():
	Session.venue_id = "wangan"
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	await wait_physics_frames(5)
	assert_not_null(scene.backdrop)
	assert_eq(scene.backdrop.venue_id, "wangan")
	assert_eq(scene.backdrop.scroll_x, scene.camera.position.x)
	assert_almost_eq(scene.backdrop.ground_y, scene.track_view.top_y() - 40.0 - scene.camera.position.y + 135.0, 0.01)


func test_sandbox_race_defaults_to_harlan():
	Session.venue_id = ""
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	await wait_physics_frames(2)
	assert_eq(scene.backdrop.venue_id, "harlan_dragway")
