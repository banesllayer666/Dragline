class_name TestGround
extends RefCounted
## The old airfield road outside town where you try your car: nobody there, no prize, any hour. Its picture is drawn here, for
## the time of day, as no race ever sees it by daylight.

const ID := "test_road"
const NAME := "The airfield road"
## What you can try, in metres.
const DISTANCES := [Timeslip.QUARTER_M, Timeslip.HALF_M, Timeslip.MILE_M]
## Driving there and back, and lining up again for one more.
const TRIP_MIN := 30
const AGAIN_MIN := 10

const SIZE := Vector2i(320, 180)
const GROUND := 130
## phase -> sky (top, low), far hills, near trees, ground, hangar, light.
const LOOKS := {
	"morning": ["6f9fd0", "f2c9a0", "8fa0b4", "4c6a58", "5f7f4c", "b8b4ac", 0.95],
	"day": ["4a94dc", "b8dcf0", "88a4bc", "3f6a44", "679048", "c8c8c8", 1.0],
	"evening": ["3a3a78", "f08a50", "6a5878", "2c3a40", "4a5a3a", "8a7068", 0.75],
	"night": ["080c20", "24305c", "182038", "0c141c", "1c2a20", "30343e", 0.45],
}

static var _made := {}


## How light it is there now, for the road under the car: 0 (night) .. 1.
static func light(phase: String) -> float:
	return inverse_lerp(0.45, 1.0, float(LOOKS.get(phase, LOOKS.day)[6]))


static func picture(phase: String) -> Texture2D:
	if not _made.has(phase):
		_made[phase] = ImageTexture.create_from_image(_draw(LOOKS.get(phase, LOOKS.day), phase))
	return _made[phase]


static func _draw(look: Array, phase: String) -> Image:
	var img := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var top := Color(look[0])
	var low := Color(look[1])
	const STEPS := 14.0
	for y in SIZE.y:
		for x in SIZE.x:
			# Bands of colour with a checkered edge, as in the painted skies.
			var at := clampf(float(y) / GROUND, 0.0, 1.0) * STEPS + (0.5 if (x + y) % 2 == 0 else 0.0)
			img.set_pixel(x, y, top.lerp(low, clampf(floorf(at) / STEPS, 0.0, 1.0)))
	if phase == "night":
		for i in 90:
			img.set_pixel(dice.randi_range(0, SIZE.x - 1), dice.randi_range(0, 90), Color(1, 1, 1).lerp(top, dice.randf_range(0.1, 0.7)))
		_disc(img, Vector2(250, 30), 9.0, Color("e8ecf8"))
		_disc(img, Vector2(254, 28), 8.0, top.lerp(low, 0.2))
	else:
		var sun: Vector2 = {"morning": Vector2(70, 92), "day": Vector2(246, 26), "evening": Vector2(236, 104)}[phase]
		_disc(img, sun, 15.0 if phase == "evening" else 10.0, Color("fff0c0") if phase != "evening" else Color("ffd070"))
		for c in [[40, 34, 46], [128, 22, 60], [196, 52, 40], [288, 40, 34]]:
			_cloud(img, c[0], c[1], c[2], low.lerp(Color.WHITE, 0.7), low.lerp(top, 0.25), dice)
	var far := Color(look[2])
	var near := Color(look[3])
	for x in SIZE.x:
		var h := 22.0 + 9.0 * sin(x * 0.031 + 1.0) + 5.0 * sin(x * 0.083)
		_column(img, x, GROUND - int(h), GROUND, far.darkened(0.06) if x % 2 == 0 else far)
	for x in SIZE.x:
		var t := 7.0 + 3.0 * absf(sin(x * 0.21)) + 2.0 * absf(sin(x * 0.57 + 2.0))
		_column(img, x, GROUND - int(t), GROUND, near)
		if x % 3 == 0:
			img.set_pixel(x, GROUND - int(t), near.lightened(0.18))
	var wall := Color(look[5])
	for at in [[28, 58], [98, 44]]:  # two old hangars
		_hangar(img, at[0], at[1], wall, phase == "night")
	# The tower, the fence and the windsock.
	_box(img, Rect2i(196, GROUND - 34, 9, 34), wall.darkened(0.2))
	_box(img, Rect2i(191, GROUND - 46, 19, 12), wall.darkened(0.05))
	_box(img, Rect2i(193, GROUND - 43, 15, 6), Color("ffd880") if phase in ["night", "evening"] else Color("9cd3f0"))
	_box(img, Rect2i(190, GROUND - 48, 21, 2), wall.darkened(0.4))
	_box(img, Rect2i(262, GROUND - 30, 1, 30), wall.darkened(0.45))
	for i in 5:
		_box(img, Rect2i(263 + i * 3, GROUND - 30 + i / 2, 3, 5 - i / 2), Color("e05038").darkened(0.0 if phase != "night" else 0.5) if i % 2 == 0 else Color("e8e4dc").darkened(0.0 if phase != "night" else 0.5))
	for x in range(0, SIZE.x, 10):
		_box(img, Rect2i(x, GROUND - 6, 1, 6), wall.darkened(0.5))
	for x in SIZE.x:
		if x % 2 == 0:
			img.set_pixel(x, GROUND - 5, wall.darkened(0.45))
			img.set_pixel(x, GROUND - 2, wall.darkened(0.45))
	var grass := Color(look[4])
	for y in range(GROUND, SIZE.y):
		for x in SIZE.x:
			img.set_pixel(x, y, grass.darkened(dice.randf() * 0.14))
	return img


static func _box(img: Image, r: Rect2i, c: Color) -> void:
	img.fill_rect(r, c)


static func _column(img: Image, x: int, from: int, to: int, c: Color) -> void:
	for y in range(from, to):
		img.set_pixel(x, y, c)


static func _disc(img: Image, at: Vector2, r: float, c: Color) -> void:
	for y in range(int(at.y - r), int(at.y + r) + 1):
		for x in range(int(at.x - r), int(at.x + r) + 1):
			if Vector2(x, y).distance_to(at) <= r and x >= 0 and y >= 0 and x < SIZE.x and y < SIZE.y:
				img.set_pixel(x, y, c)


static func _cloud(img: Image, x: int, y: int, w: int, light_c: Color, shade: Color, dice: RandomNumberGenerator) -> void:
	for i in 7:
		var at := Vector2(x - w / 2.0 + w * i / 6.0, y + dice.randf_range(-2.0, 2.0))
		var r := (1.0 - absf(i - 3.0) / 4.5) * w * 0.17
		_disc(img, at + Vector2(0, 2), r, shade)
		_disc(img, at, r, light_c)


static func _hangar(img: Image, x: int, w: int, wall: Color, lit: bool) -> void:
	var h := w * 0.42
	for i in w:
		var k := (i - w / 2.0) / (w / 2.0)
		var top := int(h * sqrt(maxf(0.0, 1.0 - k * k * 0.72)))
		_column(img, x + i, GROUND - top, GROUND, wall.darkened(0.08 if i % 4 == 0 else 0.0))
		_column(img, x + i, GROUND - top, GROUND - top + 2, wall.darkened(0.35))
	var door := Rect2i(x + w / 5, GROUND - int(h * 0.6), w * 3 / 5, int(h * 0.6))
	_box(img, door, wall.darkened(0.55))
	for i in range(0, door.size.x, 6):
		_box(img, Rect2i(door.position.x + i, door.position.y, 1, door.size.y), wall.darkened(0.7))
	if lit:
		_box(img, Rect2i(x + w / 2 - 1, door.position.y - 4, 3, 2), Color("ffd880"))
