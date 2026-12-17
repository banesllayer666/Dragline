class_name WheelArt
extends RefCounted
## Wheels as they are drawn on a car: a tyre with a brake disc behind it (stands still), and on it the painted rim of a
## style (art/wheels) with the writing on the tyre (turns). Every model leaves the factory on wheels of its own.

const SIZE := 96
## Tyres: how much of the wheel is rim, and what is on the side wall.
const TYRES := {
	"street": {"rim": 0.7, "mark": "line"},
	"low": {"rim": 0.78, "mark": "line"},
	"muscle": {"rim": 0.64, "mark": "letters"},
	"whitewall": {"rim": 0.6, "mark": "band"},
	"truck": {"rim": 0.58, "mark": "blocks"},
	"slick": {"rim": 0.55, "mark": "yellow"},
	"vintage": {"rim": 0.8, "mark": ""},
}
const SLICKS: PackedStringArray = ["et_slick", "pro_slick", "bm_tyres"]
## model -> [rim style, tyre, rim colour]
const FACTORY := {
	"vortek_stinger_gt": ["five_spoke", "muscle", "b8b8c0"], "vortek_hauler": ["slot_mag", "muscle", "b8b8c0"], "brennwald_kurz": ["mesh", "street", "b8b8c0"], "kanzai_shiro": ["six_spoke", "street", "b8b8c0"],
	"vortek_regent": ["wire", "whitewall", "f0f0f0"], "delorme_puce": ["steel", "street", "b8b8c0"], "brennwald_perle": ["steel", "whitewall", "f0f0f0"], "kanzai_pixel": ["steel", "street", "6a6a74"],
	"kanzai_kite": ["six_spoke", "street", "b8b8c0"], "vortek_bullnose": ["steel", "whitewall", "ffe08a"], "vortek_hopper": ["slot_mag", "muscle", "b8b8c0"], "brennwald_stark": ["mesh", "street", "b8b8c0"],
	"ashdown_falconer": ["wire", "vintage", "f0f0f0"], "vortek_rattler": ["steel", "whitewall", "a01818"], "kanzai_gale": ["ten_spoke", "street", "f0f0f0"], "vortek_kestrel": ["turbine", "muscle", "b8b8c0"],
	"ashdown_wisp": ["six_spoke", "low", "6a6a74"], "vortek_warden": ["five_spoke", "street", "6a6a74"], "brennwald_kolibri": ["twin_five", "low", "b8b8c0"], "kanzai_raijin": ["twin_five", "low", "b8b8c0"],
	"brennwald_heck": ["five_spoke", "low", "b8b8c0"], "vortek_mauler": ["off_road", "truck", "6a6a74"], "brennwald_sturm": ["ten_spoke", "low", "6a6a74"], "vortek_stinger_r": ["twin_five", "low", "2a2a30"],
	"kanzai_kaminari": ["six_spoke", "low", "8a6a4a"], "kanzai_oni": ["ten_spoke", "low", "6a6a74"], "corvara_fulmine": ["five_spoke", "low", "e0b020"], "brennwald_blitz": ["y_spoke", "low", "2a2a30"],
	"brennwald_rakete": ["y_spoke", "low", "6a6a74"], "corvara_tempesta": ["y_spoke", "low", "2a2a30"], "vortek_spectre": ["twin_five", "low", "2a2a30"], "vortek_reaper": ["drag_star", "slick", "b8b8c0"],
	"ashdown_paragon": ["turbine", "low", "b8b8c0"], "nordvik_skoll": ["blade", "low", "6a6a74"], "corvara_zenit": ["y_spoke", "low", "8a6a4a"], "brennwald_kasten": ["steel", "whitewall", "f0f0f0"],
	"kanzai_mame": ["six_spoke", "street", "b8b8c0"], "vortek_starliner": ["dish", "whitewall", "f0f0f0"], "ashdown_drover": ["off_road", "truck", "f0f0f0"], "kanzai_tabi": ["mesh", "street", "b8b8c0"],
	"vortek_marshal": ["five_spoke", "muscle", "b8b8c0"], "corvara_lancetta": ["deep_dish", "street", "f0f0f0"], "vortek_deuce": ["steel", "whitewall", "c8282d"], "kanzai_arashi": ["six_spoke", "street", "e0b020"],
	"corvara_cuneo": ["slot_mag", "low", "e0b020"], "nordvik_volt": ["aero", "low", "6a6a74"], "ashdown_meteor": ["aero", "slick", "2a2a30"], "corvara_pulce": ["steel", "whitewall", "f0f0f0"],
	"corvara_gelato": ["steel", "whitewall", "f0f0f0"], "ashdown_requiem": ["dish", "whitewall", "b8b8c0"], "vortek_interceptor": ["steel", "street", "2a2a30"], "nordvik_elk": ["ten_spoke", "street", "b8b8c0"],
	"kanzai_rotor": ["deep_dish", "street", "b8b8c0"], "vortek_ox": ["off_road", "truck", "b8b8c0"], "nordvik_lyn": ["aero", "street", "b8b8c0"], "kanzai_shogun": ["turbine", "street", "b8b8c0"],
	"ashdown_bluebird": ["wire", "vintage", "6a6a74"], "vortek_rail": ["drag_star", "slick", "b8b8c0"], "vortek_outlaw": ["drag_star", "slick", "b8b8c0"], "nocturne": ["turbine", "low", "2a2a30"],
	"brennwald_droschke": ["steel", "street", "b8b8c0"],
	"kanzai_bongo": ["steel", "street", "f0f0f0"],
	"nordvik_kloss": ["steel", "street", "b8b8c0"],
	"vortek_caravan": ["slot_mag", "street", "b8b8c0"],
	"brennwald_duene": ["slot_mag", "truck", "f0f0f0"],
	"vortek_vandal": ["ten_spoke", "street", "b8b8c0"],
	"nordvik_mus": ["aero", "street", "f0f0f0"],
	"vortek_drifter": ["five_spoke", "muscle", "b8b8c0"],
	"brennwald_winter": ["mesh", "street", "b8b8c0"],
	"kanzai_suzume": ["five_spoke", "street", "b8b8c0"],
	"vortek_bellaire": ["wire", "whitewall", "f0f0f0"],
	"brennwald_konsul": ["turbine", "street", "b8b8c0"],
	"kanzai_tombo": ["slot_mag", "vintage", "b8b8c0"],
	"delorme_mistral": ["six_spoke", "vintage", "b8b8c0"],
	"vortek_shade": ["five_spoke", "street", "6a6a74"],
	"ashdown_rogue": ["drag_star", "muscle", "b8b8c0"],
	"brennwald_baron": ["twin_five", "low", "b8b8c0"],
	"vortek_behemoth": ["y_spoke", "low", "2a2a30"],
	"kanzai_kamakiri": ["drag_star", "slick", "b8b8c0"],
	"vortek_longnose": ["drag_star", "slick", "b8b8c0"],
	"delorme_tonnerre": ["deep_dish", "low", "f0f0f0"],
	"nordvik_storm": ["blade", "low", "6a6a74"],
}
## Wheels turning faster than this (radians a second) are a blur.
const BLUR_FROM := 34.0

static var _cache := {}


static func clear_cache() -> void:
	_cache.clear()


static func factory(model_id: String) -> Array:
	return FACTORY.get(model_id, ["five_spoke", "street", "b8b8c0"])


## The tyre a car stands on: slicks when some are fitted, else what suits it.
static func tyre_for(model_id: String, part_id := "") -> String:
	if SLICKS.has(part_id):
		return "slick"
	var own: String = factory(model_id)[1]
	return "street" if own == "slick" and part_id != "" else own


## Tyre, brake disc and the dark behind the spokes.
static func back(tyre: String) -> Texture2D:
	var key := "back " + tyre
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(_back(tyre))
	return _cache[key]


## The rim in its colour with the tyre's writing; "blur" when it turns too fast to see.
static func front(style: String, tyre: String, colour: Color, blur := false) -> Texture2D:
	var key := "%s %s %s %s" % [style, tyre, colour.to_html(false), blur]
	if not _cache.has(key):
		var img := _front(style, tyre, colour)
		_cache[key] = ImageTexture.create_from_image(_blurred(img) if blur else img)
	return _cache[key]


## The shadow of the wheel arch over the top of the wheel.
static func shade() -> Texture2D:
	if not _cache.has("shade"):
		var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		for y in SIZE:
			for x in SIZE:
				var p := _at(x, y)
				if p.length() <= 1.0:
					img.set_pixel(x, y, Color(0, 0, 0, clampf((-p.y - 0.3) * 0.95, 0.0, 0.6)))
		_cache["shade"] = ImageTexture.create_from_image(img)
	return _cache["shade"]


static func _at(x: int, y: int) -> Vector2:
	return (Vector2(x + 0.5, y + 0.5) / SIZE) * 2.0 - Vector2.ONE


static func _back(tyre: String) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rim: float = TYRES[tyre].rim
	for y in SIZE:
		for x in SIZE:
			var p := _at(x, y)
			var r := p.length()
			if r > 1.0:
				continue
			var light := clampf(0.5 - p.dot(Vector2(0.45, 0.75)) * 0.5, 0.0, 1.0)  # from the upper left
			var c: Color
			if r > rim:
				var t := (r - rim) / (1.0 - rim)  # 0 at the rim, 1 at the tread
				var bulge := sin(clampf(t, 0.0, 1.0) * PI)
				c = Color("17171b").lerp(Color("4a4a52"), bulge * (0.25 + 0.6 * light))
				if t < 0.1:
					c = Color("0c0c0f")
				elif t > 0.86:  # the shoulder, with grooves
					var groove := fposmod(p.angle() / TAU * (22.0 if tyre == "truck" else 44.0), 1.0) < 0.35 and not tyre in ["slick", "vintage"]
					c = Color("0d0d10") if groove else Color("26262b").lerp(Color("3c3c44"), light)
				if r > 0.97:
					c = Color("0b0b0e")
			else:
				var q := r / rim
				c = Color("0e0f13")
				if q > 0.3 and q < 0.74:  # brake disc, shiny across
					c = Color("5a5d66").lerp(Color("a4a8b2"), pow(absf(cos(p.angle() - 0.8)), 6.0))
					if fposmod(p.angle() / TAU * 18.0 + q * 2.0, 1.0) < 0.2 and q > 0.45:
						c = c.darkened(0.45)
				var a := p.angle()
				if q > 0.42 and q < 0.82 and a > -0.55 and a < 0.55:  # caliper at the back
					c = Color("8a1c1c").lerp(Color("c83a30"), light)
			img.set_pixel(x, y, c)
	return img


static func _rim(style: String) -> Image:
	var key := "rim " + style
	if not _cache.has(key):
		var img := ArtLibrary._image("res://art/wheels/%s.png" % style)
		if img != null:
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
		_cache[key] = img
	return _cache[key]


static func _front(style: String, tyre: String, colour: Color) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rim: float = TYRES[tyre].rim
	var src := _rim(style)
	for y in SIZE:
		for x in SIZE:
			var p := _at(x, y)
			var r := p.length()
			if r <= rim and src != null:
				var s := (p / rim + Vector2.ONE) / 2.0 * Vector2(src.get_size())
				var c := src.get_pixelv(Vector2i(s.clamp(Vector2.ZERO, Vector2(src.get_size()) - Vector2.ONE)))
				var lip := smoothstep(0.84, 0.92, r / rim)
				var paint := Color.WHITE.lerp(colour, lerpf(0.94, 0.3, lip))
				var v := pow(c.r, 0.85) * 1.28 + (0.05 if colour.get_luminance() < 0.25 else 0.0)
				img.set_pixel(x, y, Color(minf(1.0, v * paint.r), minf(1.0, v * paint.g), minf(1.0, v * paint.b), c.a))
			elif r > rim and r < 0.97:
				var m := _mark(TYRES[tyre].mark, p, (r - rim) / (1.0 - rim))
				if m.a > 0.0:
					img.set_pixel(x, y, m)
	return img


## What is on the side wall "t" of the way from rim to tread.
static func _mark(kind: String, p: Vector2, t: float) -> Color:
	var turn := fposmod(p.angle() / TAU, 1.0)
	match kind:
		"line":
			return Color(1, 1, 1, 0.12) if t > 0.36 and t < 0.44 else Color(0, 0, 0, 0)
		"band":
			return Color("ece8dc") if t > 0.2 and t < 0.56 else Color(0, 0, 0, 0)
		"letters", "yellow":
			var ink := Color("e8e6e0") if kind == "letters" else Color("f0c030")
			var at := fposmod(turn * 2.0, 1.0)  # a word, twice round
			if at < 0.42 and t > 0.34 and t < 0.66 and fposmod(at * 17.0, 1.0) < 0.68:
				return ink
			return Color(0, 0, 0, 0)
		"blocks":
			return Color(1, 1, 1, 0.16) if fposmod(turn * 22.0, 1.0) < 0.5 and t > 0.62 and t < 0.84 else Color(0, 0, 0, 0)
	return Color(0, 0, 0, 0)


## Every ring averaged all the way round, with a hint of the spokes left.
static func _blurred(img: Image) -> Image:
	var rings := SIZE / 2 + 1
	var sum: Array[Color] = []
	var n := PackedInt32Array()
	sum.resize(rings)
	n.resize(rings)
	for y in SIZE:
		for x in SIZE:
			var k := int(_at(x, y).length() * SIZE / 2.0)
			if k < rings:
				var c := img.get_pixel(x, y)
				sum[k] += Color(c.r * c.a, c.g * c.a, c.b * c.a, c.a)
				n[k] += 1
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var k := int(_at(x, y).length() * SIZE / 2.0)
			if k < rings and sum[k].a > 0.0:
				var a := sum[k].a
				out.set_pixel(x, y, Color(sum[k].r / a, sum[k].g / a, sum[k].b / a, a / n[k]).lerp(img.get_pixel(x, y), 0.16))
	return out
