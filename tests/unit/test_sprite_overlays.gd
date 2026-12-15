extends GutTest
## STYLE options drawn over imported car art: wheels (style, rim colour, spin), wing, scoop,
## kit, tint and exhaust, placed from anchors found in the art itself.

const OUTLINE := Color("141018")
const TYRE := Color("1e1e22")
const HUB := Color("b8b8c0")
const GLASS := Color("9cd3f0")
const PAINT := Color("c8c8c8")


## 110×36 synthetic car facing right: deck top y=14 at the rear, cabin top y=4, hood top y=12,
## body bottom y=24, glass at (40..59, 6..11), wheels r=8 centred (25,27) and (85,27).
func _car() -> Image:
	var img := Image.create(110, 36, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(0, 14, 110, 11), PAINT)
	img.fill_rect(Rect2i(0, 14, 34, 1), OUTLINE)
	img.fill_rect(Rect2i(34, 4, 40, 10), PAINT)
	img.fill_rect(Rect2i(34, 4, 40, 1), OUTLINE)
	img.fill_rect(Rect2i(74, 12, 36, 2), PAINT)
	img.fill_rect(Rect2i(74, 12, 36, 1), OUTLINE)
	img.fill_rect(Rect2i(40, 6, 20, 6), GLASS)
	img.fill_rect(Rect2i(0, 24, 110, 1), OUTLINE)
	for cx in [25, 85]:
		for y in 36:
			for x in 110:
				var d := Vector2(x - cx, y - 27).length()
				if d <= 8.5:
					img.set_pixel(x, y, HUB if d <= 3.0 else TYRE)
	return img


func test_finds_two_wheels_rear_first():
	var a := CarAnchors.find(_car())
	var wheels: Array = a.wheels
	assert_eq(wheels.size(), 2)
	if wheels.size() == 2:
		assert_almost_eq(wheels[0].x, 25.0, 1.5)
		assert_almost_eq(wheels[1].x, 85.0, 1.5)
		assert_almost_eq(wheels[0].y, 27.0, 1.5)
		assert_between(wheels[0].z, 7.0, 10.0)


func test_finds_the_glass():
	var a := CarAnchors.find(_car())
	var glass: Image = a.glass
	assert_eq(glass.get_used_rect(), Rect2i(40, 6, 20, 6))


func test_finds_deck_hood_and_rocker():
	var a := CarAnchors.find(_car())
	assert_almost_eq(a.deck.y, 14.0, 1.0)
	assert_lt(a.deck.x, 20.0)
	assert_almost_eq(a.hood.y, 12.0, 1.0)
	assert_gt(a.hood.x, 74.0)
	assert_almost_eq(a.rocker_y, 24.0, 1.0)


func test_blank_art_has_no_wheels():
	var img := Image.create(40, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var a := CarAnchors.find(img)
	assert_eq((a.wheels as Array).size(), 0)


func test_stinger_art_anchors():
	ArtLibrary.override_dir = ""
	ArtLibrary.clear_cache()
	var a := ArtLibrary.car_anchors("vortek_stinger_gt")
	var wheels: Array = a.get("wheels", [])
	assert_eq(wheels.size(), 2)
	if wheels.size() == 2:
		assert_lt(wheels[0].x, 40.0)
		assert_gt(wheels[1].x, 70.0)
	assert_gt((a.glass as Image).get_used_rect().size.x, 10)


func _view(l: Livery) -> CarView:
	ArtLibrary.override_dir = ""
	ArtLibrary.clear_cache()
	var v: CarView = add_child_autofree(CarView.new())
	v.livery = l
	return v


func test_bare_car_draws_only_its_wheels_over_the_art():
	var l := Livery.new()
	l.wing = "none"
	var v := _view(l)
	v.queue_redraw()
	await wait_process_frames(2)
	assert_true(v.using_sprites)
	assert_eq(v.drew_parts, PackedStringArray(["wheels"]))


func test_every_style_option_shows_on_the_art():
	var l := Livery.new()
	l.wing = "gt"
	l.scoop = "cowl"
	l.kit = "widebody"
	l.tint = "dark"
	l.exhaust = "zoomies"
	var v := _view(l)
	v.queue_redraw()
	await wait_process_frames(2)
	for part in ["wheels", "wing:gt", "scoop:cowl", "kit:widebody", "tint:dark", "exhaust:zoomies"]:
		assert_has(v.drew_parts, part)


func after_each():
	ArtLibrary.override_dir = ""
	ArtLibrary.clear_cache()
