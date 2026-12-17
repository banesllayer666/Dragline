class_name RoadStrip
extends RefCounted
## The legal strips by daylight, as only Road Week sees them (every other race is at night). Drawn here like the airfield road
## (TestGround): the sky, what stands on the horizon of that region, and the stands.

const SIZE := TestGround.SIZE
const GROUND := TestGround.GROUND
## region -> sky (top, low), far, near, ground, stands, and what is on the horizon.
const LOOKS := {
	"harlan": ["4a94dc", "b8dcf0", "86a4b4", "3f6a44", "679048", "b8483c", "hills"],
	"sundown": ["4a9ad8", "f4d8b0", "b8785a", "9a6248", "c09468", "c87838", "mesas"],
	"minato": ["6a9cc4", "d0dce0", "8498ac", "5a6c80", "76828c", "3c6cac", "city"],
	"alpenfeld": ["3c84d0", "c4e0f4", "7c90ac", "2f5444", "5c8450", "c03c3c", "peaks"],
	"puerto": ["2c8cdc", "a4e0ec", "4c7c88", "2f7448", "b09c64", "e0a030", "volcano"],
	"karsk": ["86a8c8", "e4ecf4", "a8b8cc", "5c7080", "dce4ee", "d06828", "taiga"],
	"finals": ["3c70c0", "b4ccec", "6c7ca0", "40506c", "607058", "c8a840", "city"],
}

static var _made := {}


## Whether this place is being raced on by daylight now: today's strip of a Road Week.
static func by_day(venue_id: String) -> bool:
	var c := Session.career
	return c != null and c.on_road() and c.clock_h() < Career.PHASE_FROM.evening and RoadWeek.venue(c).id == venue_id


static func picture(venue_id: String) -> Texture2D:
	var v := WorldData.venue(venue_id)
	var region := v.region if v != null and LOOKS.has(v.region) else "harlan"
	var grey := Session.career != null and Session.career.on_road() and RoadWeek.rained(RoadWeek.weather(Session.career))
	var key := region + (" grey" if grey else "")
	if not _made.has(key):
		_made[key] = ImageTexture.create_from_image(_draw(LOOKS[region], grey, region.hash()))
	return _made[key]


static func _draw(look: Array, grey: bool, seed: int) -> Image:
	var img := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	var dice := RandomNumberGenerator.new()
	dice.seed = seed
	var top := Color(look[0])
	var low := Color(look[1])
	if grey:
		top = top.lerp(Color("68707c"), 0.75)
		low = low.lerp(Color("b4b8bc"), 0.7)
	const STEPS := 14.0
	for y in SIZE.y:
		for x in SIZE.x:
			var at := clampf(float(y) / GROUND, 0.0, 1.0) * STEPS + (0.5 if (x + y) % 2 == 0 else 0.0)
			img.set_pixel(x, y, top.lerp(low, clampf(floorf(at) / STEPS, 0.0, 1.0)))
	if not grey:
		TestGround._disc(img, Vector2(dice.randi_range(40, 280), 28), 10.0, Color("fff0c0"))
	for i in 7 if grey else 4:
		var white := low.lerp(Color.WHITE, 0.7) if not grey else Color("98a0a8")
		TestGround._cloud(img, 24 + i * (44 if grey else 78) + dice.randi_range(-8, 8), dice.randi_range(18, 56), dice.randi_range(34, 64), white, low.lerp(top, 0.3), dice)
	var far := Color(look[2])
	var near := Color(look[3])
	if grey:
		far = far.lerp(low, 0.4)
	_horizon(img, look[6], far, near, dice)
	for x in SIZE.x:  # bushes and trees behind the fence
		var t := 6.0 + 2.5 * absf(sin(x * 0.19 + seed % 7)) + 2.0 * absf(sin(x * 0.53))
		TestGround._column(img, x, GROUND - int(t), GROUND, near)
		if x % 3 == 0:
			img.set_pixel(x, GROUND - int(t), near.lightened(0.16))
	var paint := Color(look[5])
	_stand(img, 16, 92, paint, dice)
	_stand(img, 196, 70, paint, dice)
	_tower(img, 138, paint)
	for x in [8, 116, 180, 276, 312]:  # the lamps, off at this hour
		TestGround._box(img, Rect2i(x, GROUND - 58, 1, 58), Color("6a707c"))
		TestGround._box(img, Rect2i(x - 4, GROUND - 60, 9, 3), Color("d8dce0"))
	for i in 12:  # flags along the fence
		var x := 4 + i * 27
		TestGround._box(img, Rect2i(x, GROUND - 17, 1, 17), Color("8a8f9a"))
		TestGround._box(img, Rect2i(x + 1, GROUND - 17, 6, 4), [paint, Color("f0f0f0"), paint.darkened(0.3)][i % 3])
	var grass := Color(look[4])
	for y in range(GROUND, SIZE.y):
		for x in SIZE.x:
			img.set_pixel(x, y, grass.darkened(dice.randf() * 0.13))
	return img


static func _horizon(img: Image, kind: String, far: Color, near: Color, dice: RandomNumberGenerator) -> void:
	for x in SIZE.x:
		var h := 22.0 + 9.0 * sin(x * 0.031 + 1.0) + 5.0 * sin(x * 0.083)
		match kind:
			"mesas":
				h = 12.0 + 3.0 * sin(x * 0.05) + (26.0 if sin(x * 0.033 + 0.6) > 0.25 else 0.0) + (14.0 if sin(x * 0.071) > 0.55 else 0.0)
			"peaks":
				h = 20.0 + 34.0 * absf(sin(x * 0.028 + 0.4)) + 12.0 * absf(sin(x * 0.11)) + 3.0 * absf(sin(x * 0.37))
			"volcano":
				h = maxf(10.0 + 3.0 * sin(x * 0.07), 62.0 - absf(x - 232.0) * 0.72 if absf(x - 232.0) > 7.0 else 54.0)
			"taiga":
				h = 18.0 + 5.0 * sin(x * 0.024)
			"city":
				h = 10.0
		for y in range(GROUND - int(h), GROUND):
			var c := far.darkened(0.05) if x % 2 == 0 else far
			if kind == "peaks" and y < GROUND - int(h) + 12 and h > 34.0:
				c = Color("f0f4fa") if dice.randf() < 0.85 else far.lightened(0.3)
			elif kind == "mesas" and (GROUND - y) % 9 < 2:
				c = c.lightened(0.12)
			img.set_pixel(x, y, c)
	if kind == "city":
		var x := 0
		while x < SIZE.x:  # houses, and a crane or two
			var w := dice.randi_range(8, 20)
			var h := dice.randi_range(16, 58)
			var wall := far.darkened(dice.randf_range(0.0, 0.18))
			TestGround._box(img, Rect2i(x, GROUND - h, mini(w, SIZE.x - x), h), wall)
			for wy in range(GROUND - h + 3, GROUND - 8, 4):
				for wx in range(x + 2, mini(x + w - 1, SIZE.x), 3):
					img.set_pixel(wx, wy, wall.lightened(0.28))
			x += w + dice.randi_range(0, 3)
	if kind == "volcano":  # the sea in front of it, and a little smoke on top
		TestGround._box(img, Rect2i(0, GROUND - 12, SIZE.x, 12), Color("2f8cb4"))
		for i in 40:
			img.set_pixel(dice.randi_range(0, SIZE.x - 1), GROUND - dice.randi_range(2, 11), Color("a4dcec"))
		for i in 6:
			TestGround._disc(img, Vector2(232 + i * 5, GROUND - 60 - i * 5), 3.0 + i, Color("d8dce0"))
		for at in [18, 124, 176, 296]:  # palms
			TestGround._box(img, Rect2i(at, GROUND - 34, 2, 34), Color("6a5038"))
			for k in 5:
				for i in 11:
					var a := PI + k * PI / 4.0
					var p := Vector2(at + 1, GROUND - 34) + Vector2(cos(a), sin(a) * 0.5 + i * 0.045) * i
					if p.x >= 0 and p.x < SIZE.x:
						img.set_pixel(int(p.x), int(p.y), near)
	if kind == "taiga":
		for i in 70:  # firs with snow on them
			var at := dice.randi_range(0, SIZE.x - 1)
			var h := dice.randi_range(14, 30)
			for y in h:
				for x in range(at - y / 5, at + y / 5 + 1):
					if x >= 0 and x < SIZE.x:
						img.set_pixel(x, GROUND - h + y, Color("e8eef6") if (y + x) % 6 == 0 else near)


## A grandstand with people in it.
static func _stand(img: Image, x: int, w: int, paint: Color, dice: RandomNumberGenerator) -> void:
	const ROWS := 6
	for i in ROWS:
		var y := GROUND - 8 - i * 4
		TestGround._box(img, Rect2i(x + i, y, w - i * 2, 4), Color("8a8f98").darkened(0.06 * (i % 2)))
		for k in range(x + i + 2, x + w - i - 2, 3):
			if dice.randf() < 0.75:
				img.set_pixel(k, y, Color("e8b890").darkened(dice.randf() * 0.5))
				TestGround._box(img, Rect2i(k, y + 1, 2, 2), Color.from_hsv(dice.randf(), 0.55, dice.randf_range(0.45, 0.95)))
	TestGround._box(img, Rect2i(x, GROUND - 8, w, 8), paint)
	TestGround._box(img, Rect2i(x, GROUND - 8, w, 1), paint.lightened(0.3))
	var roof := GROUND - 8 - ROWS * 4 - 7
	TestGround._box(img, Rect2i(x - 2, roof, w + 4, 3), paint.darkened(0.15))
	for p in [x + 3, x + w / 2, x + w - 4]:
		TestGround._box(img, Rect2i(p, roof + 3, 1, GROUND - 8 - roof - 3), Color("5a606c"))


## Where the times are taken.
static func _tower(img: Image, x: int, paint: Color) -> void:
	TestGround._box(img, Rect2i(x, GROUND - 46, 22, 46), Color("d0d4d8"))
	TestGround._box(img, Rect2i(x - 2, GROUND - 60, 26, 15), Color("e4e6e8"))
	TestGround._box(img, Rect2i(x, GROUND - 57, 22, 7), Color("486890"))
	TestGround._box(img, Rect2i(x - 3, GROUND - 62, 28, 2), paint)
	for i in 3:
		TestGround._box(img, Rect2i(x + 4, GROUND - 38 + i * 11, 5, 5), Color("486890"))
		TestGround._box(img, Rect2i(x + 13, GROUND - 38 + i * 11, 5, 5), Color("486890"))
