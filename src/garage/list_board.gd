class_name ListBoard
extends RefCounted
## The pictures of the List (TheList), drawn here: the board that hangs between the posts of the lift in the garage, the cross over
## a face, the lamp over the next one, the crown of the one on top, and the cloth over those you haven't got to.

const AT := Rect2(239, 66, 40, 47)
const CORK := Color("8a6238")
const WOOD := Color("4a3222")
const RED := Color("c8352c")
const LIT := Color("ffd25a")

static var _made := {}


## Hangs the picture of the board up as it is now; without a career it comes off the wall.
static func put_up(view: PlaceView, c: Career) -> void:
	for n in view.get_children():
		if n.has_meta("the_list"):
			view.remove_child(n)
			n.queue_free()
	if c == null:
		return
	var r := c.world.region
	var all := TheList.people(c, r)
	var t := TextureRect.new()
	t.texture = _board(all)
	t.position = AT.position
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_meta("the_list", true)
	view.add_child(t)
	view.move_child(t, view.life.get_index())


## What the tag on it says: who is next, and how far you are (the thing itself is in Places).
static func hint(c: Career) -> String:
	var all := TheList.people(c, c.world.region)
	var count := "%d of %d crossed out" % [all.filter(func(p): return p.beaten).size(), all.size()]
	var next := TheList.next(c, c.world.region)
	return count if next == "" else "%s is next. %s" % [AiProfile.get_profile(next).display_name, count]


## Their faces on cork: the strongest on top, the others in two rows under them.
static func _board(all: Array[Dictionary]) -> Texture2D:
	var key := str(all)
	if _made.has(key):
		return _made[key]
	var img := Image.create(int(AT.size.x), int(AT.size.y), false, Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	img.fill(WOOD)
	img.fill_rect(Rect2i(0, 0, w, 1), WOOD.lightened(0.25))
	img.fill_rect(Rect2i(2, 2, w - 4, h - 4), CORK)
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	for i in 130:
		img.set_pixel(dice.randi_range(2, w - 3), dice.randi_range(2, h - 3), CORK.darkened(0.22) if i % 2 else CORK.lightened(0.14))
	for i in all.size():
		_pin(img, all[i], Rect2i(14, 3, 12, 14) if i == 0 else Rect2i(3 + ((i - 1) % 4) * 9, 19 + ((i - 1) / 4) * 13, 8, 11))
	_made.clear()  # only the latest is ever needed
	_made[key] = ImageTexture.create_from_image(img)
	return _made[key]


static func _pin(img: Image, p: Dictionary, r: Rect2i) -> void:
	img.fill_rect(Rect2i(r.position + Vector2i(1, 1), r.size), CORK.darkened(0.5))
	img.fill_rect(r, LIT if p.next else Color("e8e2d2"))
	var face := _small(p.id, r.size - Vector2i(2, 2))
	if face != null:
		for y in face.get_height():
			for x in face.get_width():
				var c := face.get_pixel(x, y)
				var under := Color("8b93a0")
				under = under.lerp(Color(c.r, c.g, c.b), c.a)
				if p.beaten:
					under = Color.from_hsv(under.h, under.s * 0.3, under.v * 0.7)
				img.set_pixel(r.position.x + 1 + x, r.position.y + 1 + y, under)
	if p.beaten:
		for k in r.size.y:
			var x := roundi(k * (r.size.x - 1) / float(r.size.y - 1))
			img.set_pixel(r.position.x + x, r.position.y + k, RED)
			img.set_pixel(r.end.x - 1 - x, r.position.y + k, RED)
	img.set_pixel(r.position.x + r.size.x / 2, r.position.y, Color("ff5a48"))  # the pin


## A face a few pixels wide, from the middle of the portrait.
static func _small(id: String, size: Vector2i) -> Image:
	var tex := ArtLibrary.portrait(id)
	if tex == null:
		return null
	var img: Image = tex.get_image().duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := roundi(img.get_width() * 0.7)
	var cut := img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, mini(img.get_height(), roundi(w * size.y / float(size.x)))))
	cut.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	return cut


# --- for the photos (ListPage) --------------------------------------------------------------------------------

## Two strokes of a thick red pen.
static func cross(w: int, h: int) -> Texture2D:
	var key := "x %d %d" % [w, h]
	if not _pens.has(key):
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for k in h:
			for way in 2:
				var x := (k + sin(k * 0.31 + way) * 1.2) * (w - 4) / float(h - 1)
				var at := roundi(x if way == 0 else w - 4 - x)
				for d in 3:
					if at + d >= 0 and at + d < w:
						img.set_pixel(at + d, k, RED if d < 2 else RED.darkened(0.25))
		_pens[key] = ImageTexture.create_from_image(img)
	return _pens[key]


static var _pens := {}


## A lamp in a hood, lit: it throws its light down.
static func lamp() -> Texture2D:
	return _drawn("lamp", ["......hhh......", ".....hhhhh.....", "....hhhhhhh....", "...hhhhhhhhh...", "..hhhhhhhhhhh..", "..hhhhhhhhhhh..", ".....owwwo.....", "....oowwwoo....", "l....ooooo....l", ".l...........l.", "...l...l...l...", "..l....l....l..", ".......l......."],
		{"h": Color("3a4056"), "o": Color("ffb020"), "w": Color("fff6d8"), "l": Color("e08a10")})


static func crown() -> Texture2D:
	return _drawn("crown", ["g....g....g", "gg..ggg..gg", "ggg.ggg.ggg", "ggggggggggg", ".gdgdgdgdg.", ".ggggggggg."], {"g": Color("c8901c"), "d": RED})


static func _drawn(id: String, rows: Array, ink: Dictionary) -> Texture2D:
	if not _pens.has(id):
		var img := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				if ink.has(rows[y][x]):
					img.set_pixel(x, y, ink[rows[y][x]])
		_pens[id] = ImageTexture.create_from_image(img)
	return _pens[id]


## A grey cloth with its folds, hung over a photo of this size; two pins hold it.
static func cloth(w: int, h: int) -> Texture2D:
	var key := "cloth %d %d" % [w, h]
	if not _pens.has(key):
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for x in w:
			var fold := sin(x * 0.42) * 0.5 + sin(x * 0.17 + 1.0) * 0.5
			var long := h - 3 + roundi(fold * 2.0)
			for y in mini(long, h):
				var sag := fold * minf(1.0, y / (h * 0.3))  # flat where it hangs, in folds further down
				var c := Color("59606e").lightened(maxf(0.0, sag) * 0.16).darkened(maxf(0.0, -sag) * 0.28)
				if y > long - 3:
					c = c.darkened(0.25)
				img.set_pixel(x, y, c)
		for x in [3, w - 5]:
			img.fill_rect(Rect2i(x, 1, 2, 2), Color("ff5a48"))
		_pens[key] = ImageTexture.create_from_image(img)
	return _pens[key]
