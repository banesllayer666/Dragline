class_name RoadAnimal
extends RefCounted
## A dog, a cat, a fox or a deer that runs across the road, drawn here pixel by pixel: four frames of a gallop, facing right.
## It always gets away.

const FRAMES := 4
const FPS := 11.0
## As big as they are beside the cars: so many pixels (24 to a metre), then the body: from (x, y) the length and height of the trunk,
## how long the legs are, how far the neck reaches up and forward, the head, the tail (dx, dy from the rump) and the colours
## (back, belly, legs).
const LOOKS := {
	"dog": {"size": Vector2i(30, 20), "trunk": Rect2i(8, 6, 12, 5), "legs": 7, "neck": Vector2i(3, -2), "head": Vector2i(5, 4), "snout": 3, "ear": -2, "tail": Vector2i(-5, -4), "tail_w": 1,
		"c": ["8a5a34", "b98a58", "6e4628"]},
	"cat": {"size": Vector2i(22, 15), "trunk": Rect2i(7, 6, 8, 3), "legs": 4, "neck": Vector2i(1, -1), "head": Vector2i(4, 3), "snout": 0, "ear": 2, "tail": Vector2i(-5, -5), "tail_w": 1,
		"c": ["5a5e6c", "8a90a0", "484c58"]},
	"fox": {"size": Vector2i(32, 18), "trunk": Rect2i(10, 6, 11, 4), "legs": 6, "neck": Vector2i(3, -1), "head": Vector2i(4, 4), "snout": 3, "ear": 2, "tail": Vector2i(-9, 1), "tail_w": 3,
		"c": ["d0682c", "f0e4d4", "3c2a28"]},
	"deer": {"size": Vector2i(46, 45), "trunk": Rect2i(10, 19, 19, 8), "legs": 16, "neck": Vector2i(6, -9), "head": Vector2i(6, 4), "snout": 2, "ear": 3, "tail": Vector2i(-2, -3), "tail_w": 2,
		"c": ["a06c3c", "d8b890", "7c5230"], "antlers": true},
}
## Where a foot is under the hip in every frame, as a share of the leg's length: hind pair, front pair.
const GAIT := [[[-0.9, -0.6], [0.8, 0.95]], [[-0.3, 0.1], [0.3, 0.0]], [[0.7, 0.5], [-0.6, -0.4]], [[0.1, -0.3], [0.1, 0.5]]]
const EDGE := Color("12131a")

static var _made := {}


static func picture(id: String, frame: int) -> Texture2D:
	var key := "%s %d" % [id, frame % FRAMES]
	if not _made.has(key):
		_made[key] = ImageTexture.create_from_image(draw(id, frame % FRAMES))
	return _made[key]


## The same as a flat shape, for the sign that warns of it.
static func shadow(id: String, colour: Color) -> Texture2D:
	var key := "%s %s" % [id, colour.to_html()]
	if not _made.has(key):
		var img := draw(id, 0)
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.0:
					img.set_pixel(x, y, colour)
		_made[key] = ImageTexture.create_from_image(img)
	return _made[key]


static func draw(id: String, frame: int) -> Image:
	var l: Dictionary = LOOKS.get(id, LOOKS.dog)
	var img := Image.create_empty(l.size.x, l.size.y, false, Image.FORMAT_RGBA8)
	var back := Color(l.c[0])
	var belly := Color(l.c[1])
	var dark := Color(l.c[2])
	var t: Rect2i = l.trunk
	t.position.y += [0, -1, -1, 0][frame]  # it bounces
	var ground: int = l.size.y - 2
	for far in [true, false]:
		var c := dark.darkened(0.25) if far else dark
		for pair in 2:
			var hip := Vector2(t.position.x + (2 if pair == 0 else t.size.x - 2), t.end.y - 1)
			var reach: float = GAIT[frame][pair][0 if far else 1]
			var foot := Vector2(hip.x + reach * l.legs, ground - absf(reach) * l.legs * 0.25)
			var knee: Vector2 = (hip + foot) * 0.5 + Vector2(1.0 if pair == 0 else -1.0, 0.0) * l.legs * 0.12
			var w := 2 if l.legs > 5 else 1
			_line(img, hip, knee, c, w)
			_line(img, knee, foot, c, 1)
	var rump := Vector2(t.position.x, t.position.y + 1)
	var tip := rump + Vector2(l.tail) + Vector2(0, [0, 1, 2, 1][frame])
	_line(img, rump, tip, back, l.tail_w)
	if id == "fox":
		_box(img, Rect2i(int(tip.x), int(tip.y), 2, 3), belly)
	if id == "deer":
		_box(img, Rect2i(int(tip.x), int(tip.y), 2, 3), belly)
	for y in range(t.position.y, t.end.y):
		for x in range(t.position.x, t.end.x):
			if (x == t.position.x or x == t.end.x - 1) and (y == t.position.y or y == t.end.y - 1):
				continue  # round corners
			_dot(img, x, y, belly if y == t.end.y - 1 else (back.lightened(0.12) if y == t.position.y else back))
	var chest := Vector2(t.end.x - 2, t.position.y + 1)
	var head := chest + Vector2(l.neck)
	_line(img, chest, head, back, 3 if l.legs > 5 else 2)
	var h := Rect2i(int(head.x) - 1, int(head.y) - l.head.y + 2, l.head.x, l.head.y)
	_box(img, h, back)
	if l.snout > 0:
		_box(img, Rect2i(h.end.x, h.end.y - 2, l.snout, 2), belly if id == "fox" else back.darkened(0.1))
		_dot(img, h.end.x + l.snout - 1, h.end.y - 2, EDGE)
	_dot(img, h.end.x - 2, h.position.y + 1, EDGE)
	if l.ear > 0:
		_box(img, Rect2i(h.position.x, h.position.y - l.ear, 1, l.ear), dark)
		_box(img, Rect2i(h.position.x + 2, h.position.y - l.ear + 1, 1, l.ear - 1), back)
	else:  # ears that hang
		_box(img, Rect2i(h.position.x, h.position.y, 2, -l.ear + 1), dark)
	if l.get("antlers", false):
		var horn := Color("e0d4b8")
		var at := Vector2(h.position.x + 2, h.position.y)
		_line(img, at, at + Vector2(-3, -7), horn, 1)
		_line(img, at + Vector2(-2, -4), at + Vector2(2, -7), horn, 1)
		_line(img, at + Vector2(-1, -2), at + Vector2(3, -4), horn, 1)
	return _outlined(img)


static func _dot(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _box(img: Image, r: Rect2i, c: Color) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			_dot(img, x, y, c)


static func _line(img: Image, a: Vector2, b: Vector2, c: Color, w: int) -> void:
	var n := maxi(1, int(maxf(absf(b.x - a.x), absf(b.y - a.y))))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		_box(img, Rect2i(roundi(p.x) - w / 2, roundi(p.y) - w / 2, w, w), c)


## A dark edge all round, so it shows on any road.
static func _outlined(img: Image) -> Image:
	var out: Image = img.duplicate()
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var p: Vector2i = Vector2i(x, y) + d
				if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height() and img.get_pixelv(p).a > 0.0:
					out.set_pixel(x, y, EDGE)
					break
	return out
