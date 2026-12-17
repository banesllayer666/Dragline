class_name People
extends RefCounted
## Standing people (art/people, about 118 pixels tall): every driver, sixteen who come to look, the ones of the Undermarket
## and the player, whose green suit and blue helmet are painted in their own colours.

## How tall somebody stands at scale 1 (CarSize.PX_PER_M).
const TALL := 1.78 * CarSize.PX_PER_M
const CROWD := 16
## The one with the flag (crowd_12) starts races and doesn't just stand about.
const FLAG := 11
const FACES := 8

static var _cache := {}


static func clear_cache() -> void:
	_cache.clear()


## Somebody by name, or null without a picture.
static func body(id: String) -> Texture2D:
	return ArtLibrary._cached("res://art/people/%s.png" % id)


static func onlooker(i: int) -> Texture2D:
	return body("crowd_%d" % (posmod(i, CROWD) + 1))


## The player from head to shoes, and their portrait.
static func you(look: DriverLook) -> Texture2D:
	return _painted("res://art/people/you_%d.png" % look.face, look)


static func your_face(look: DriverLook) -> Texture2D:
	return _painted("res://art/drivers/you_%d.png" % look.face, look)


static func _painted(path: String, look: DriverLook) -> Texture2D:
	var key := "%s %s %s" % [path, look.suit, look.helmet]
	if not _cache.has(key):
		var img := ArtLibrary._image(path)
		_cache[key] = null
		if img != null:
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			_cache[key] = ImageTexture.create_from_image(_repaint(img, Color(look.suit), Color(look.helmet)))
	return _cache[key]


static func _repaint(img: Image, suit: Color, helmet: Color) -> Image:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5 or c.s < 0.45:
				continue
			var to := Color(0, 0, 0, 0)
			if c.h > 0.22 and c.h < 0.46:
				to = suit
			elif c.h > 0.55 and c.h < 0.74:
				to = helmet
			if to.a > 0.0:
				var v := pow(c.v, 0.8)
				img.set_pixel(x, y, Color(to.r * v, to.g * v, to.b * v) if v < 0.82 else to.lerp(Color.WHITE, (v - 0.82) * 1.1))
	return img
