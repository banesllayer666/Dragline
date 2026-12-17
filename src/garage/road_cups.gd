class_name RoadCups
extends RefCounted
## What you bring home from Road Week: a cup for the first three, a plate with a road on it for everybody else who got there. They
## stand on a shelf between the posts of the lift.

const METAL := {1: ["ffe27a", "e0a82c", "8a5c14"], 2: ["f2f5f8", "b4bec8", "5e6874"], 3: ["f0b88a", "b8703c", "6a3a1c"]}
const PLATE := ["c4d0d8", "7c8c98", "3c4852"]
const SHELF := Rect2(213, 141, 66, 3)
const SHOWN := 5

static var _made := {}


## 12 × 18 pixels of it.
static func picture(place: int) -> Texture2D:
	var key := clampi(place, 1, 4)
	if not _made.has(key):
		_made[key] = ImageTexture.create_from_image(_cup(METAL[key]) if METAL.has(key) else _plate())
	return _made[key]


static func _cup(m: Array) -> Image:
	var img := Image.create(12, 18, false, Image.FORMAT_RGBA8)
	var light := Color(m[0])
	var mid := Color(m[1])
	var dark := Color(m[2])
	for y in 8:  # the bowl, narrower further down
		var half := 4 if y < 4 else 4 - (y - 3) / 2
		for x in range(6 - half, 6 + half):
			img.set_pixel(x, y, light if x < 6 - half + 2 else (dark if x == 5 + half else mid))
	for x in range(2, 10):
		img.set_pixel(x, 0, light)
	for p in [[0, 1], [0, 2], [0, 3], [1, 1], [1, 4], [11, 1], [11, 2], [11, 3], [10, 1], [10, 4]]:  # handles
		img.set_pixel(p[0], p[1], mid if p[0] < 6 else dark)
	for y in range(8, 11):
		img.set_pixel(5, y, light)
		img.set_pixel(6, y, dark)
	for x in range(3, 9):
		img.set_pixel(x, 11, mid)
	img.fill_rect(Rect2i(2, 12, 8, 6), Color("3a2a22"))
	img.fill_rect(Rect2i(2, 12, 8, 1), Color("5c4434"))
	img.fill_rect(Rect2i(4, 14, 4, 2), light)
	return img


static func _plate() -> Image:
	var img := Image.create(12, 18, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(1, 5, 10, 11), Color(PLATE[2]))
	img.fill_rect(Rect2i(2, 6, 8, 9), Color(PLATE[1]))
	img.fill_rect(Rect2i(2, 6, 8, 1), Color(PLATE[0]))
	for y in range(8, 15):  # a road going away
		var half := (y - 6) / 2
		for x in range(6 - half, 6 + half):
			img.set_pixel(x, y, Color("2c3038"))
		if y % 2 == 0:
			img.set_pixel(6, y, Color("f0e0a0"))
	img.fill_rect(Rect2i(0, 16, 12, 2), Color("3a2a22"))
	return img


## Puts them up in the garage, the latest on the right; an empty list takes the shelf down.
static func put_up(view: PlaceView, cups: Array) -> void:
	for n in view.get_children():
		if n.has_meta("road_cup"):
			view.remove_child(n)
			n.queue_free()
	if cups.is_empty():
		return
	var board := ColorRect.new()
	board.position = SHELF.position
	board.size = SHELF.size
	board.color = Color("6a4a30")
	var edge := ColorRect.new()
	edge.position = Vector2(0, 2)
	edge.size = Vector2(SHELF.size.x, 1)
	edge.color = Color("3a281a")
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(edge)
	var up: Array[Control] = [board]
	var last := cups.slice(maxi(0, cups.size() - SHOWN))
	for i in last.size():
		var t := TextureRect.new()
		t.texture = picture(int(last[i].place))
		t.position = Vector2(SHELF.position.x + 2 + i * 13, SHELF.position.y - 18)
		up.append(t)
	for n in up:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.set_meta("road_cup", true)
		view.add_child(n)
		view.move_child(n, view.life.get_index())
	var newest: Dictionary = cups[-1]
	view.add_thing({"id": "cups", "name": "Road Week", "hint": "%s in %s, day %d" % [RoadWeek.nth(int(newest.place)), newest["class"], int(newest.day)] if cups.size() == 1 else "%d weeks on the road" % cups.size(),
		"at": Rect2(SHELF.position.x, SHELF.position.y - 20, SHELF.size.x, 24), "open": "roadweek", "page": "table"})
