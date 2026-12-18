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
	"semi": {"rim": 0.68, "mark": "line"},
	"radial": {"rim": 0.6, "mark": "letters"},
	"pro": {"rim": 0.5, "mark": "letters"},
	"ghost": {"rim": 0.5, "mark": "ghost"},
	"skinny": {"rim": 0.74, "mark": "line"},
}
## Grooves round the shoulder (0 = smooth).
const GROOVES := {"truck": 22, "slick": 0, "vintage": 0, "pro": 0, "ghost": 0, "semi": 14, "skinny": 30}
## Tyre parts as they look on the driven wheels: [tyre, radius against the model's own, width in the round].
## Drag tyres stand taller and fatter; a car keeps its own tyres in front, as drag cars do.
const TYRE_PARTS := {
	"street_radial": ["street", 1.0, 1.0], "sport_radial": ["low", 1.0, 1.08], "semi_slick": ["semi", 1.02, 1.18],
	"drag_radial": ["radial", 1.06, 1.3], "et_slick": ["slick", 1.15, 1.5], "pro_slick": ["pro", 1.17, 1.55],
	"bm_tyres": ["ghost", 1.17, 1.55],
}
## The tyre parts only the driven wheels get; the others go on all four.
const DRIVEN_ONLY: PackedStringArray = ["drag_radial", "et_slick", "pro_slick", "bm_tyres"]
## Wheel parts are rims you can hold: they bring their own spokes (the STYLE page's rim style is for the wheels a car
## came with), keep the STYLE page's rim colour unless they are carbon, and the drag sets change the tyres too.
## "bolts": a ring of beadlock bolts on the driven rims; "front": the tyre on the wheels that aren't driven (skinny
## front runners: none on a car driven by all four).
const WHEEL_PARTS := {
	"alloy_wheels": {"style": "six_spoke"},
	"forged_wheels": {"style": "ten_spoke"},
	"carbon_wheels": {"style": "aero", "colour": "2a2a30"},
	"beadlock_wheels": {"style": "drag_star", "bolts": true},
	"skinnies": {"style": "drag_star", "front": ["skinny", 1.06, 0.45]},
}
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


## The parts in a car's tyre and wheel slots as they travel with it (online, on a ghost): [tyre, wheel], "" where none.
static func fit_of(b: CarBuild) -> Array:
	if b == null:
		return ["", ""]
	return [b.parts.tyres.id if b.parts.has("tyres") else "", b.parts.wheels.id if b.parts.has("wheels") else ""]


## [tyre, wheel] from the network or a file, kept only where it names a part that is drawn (TYRE_PARTS, WHEEL_PARTS).
static func clean_fit(v) -> Array:
	var out := ["", ""]
	if v is Array and v.size() == 2:
		if v[0] is String and TYRE_PARTS.has(v[0]):
			out[0] = v[0]
		if v[1] is String and WHEEL_PARTS.has(v[1]):
			out[1] = v[1]
	return out


## How the rear (0) and front (1) wheels look with these parts on (drag tyres and beadlocks on the driven ones): [{tyre, scale, width, style, colour, bolts, driven}].
## "scale" is the radius against the picture's own wheel (which is the model's own tyre), "width" the tyre's
## width in the round against the model's own. With the model's own tyres and no wheel part: as it left the factory,
## in the STYLE page's rim.
static func look(model_id: String, tyre_part: String, wheel_part: String, style: String, colour: Color) -> Array:
	var own: String = factory(model_id)[1]
	var m := CarCatalog.get_model(model_id)
	var stock: String = m.stock_parts.get("tyres", "") if m != null else ""
	var drive := int(m.base_spec.drive) if m != null and m.base_spec != null else 0
	var driven := [0] if drive == 0 else ([1] if drive == 1 else [0, 1])
	var out: Array = []
	for i in 2:
		var w := {"tyre": own, "scale": 1.0, "width": 1.0, "style": style, "colour": colour, "bolts": false, "driven": driven.has(i)}
		if tyre_part != "" and tyre_part != stock and TYRE_PARTS.has(tyre_part) and (driven.has(i) or not DRIVEN_ONLY.has(tyre_part)):
			var t: Array = TYRE_PARTS[tyre_part]
			var was: Array = TYRE_PARTS.get(stock, [own, 1.0, 1.0])
			w.tyre = t[0]
			w.scale = float(t[1]) / float(was[1]) if driven.has(i) or not DRIVEN_ONLY.has(stock) else float(t[1])
			w.width = float(t[2]) / float(was[2]) if driven.has(i) or not DRIVEN_ONLY.has(stock) else float(t[2])
		var p: Dictionary = WHEEL_PARTS.get(wheel_part, {})
		if not p.is_empty():
			w.style = p.style
			if p.has("colour"):
				w.colour = Color(p.colour)
			w.bolts = p.get("bolts", false) and driven.has(i)
			if not driven.has(i) and p.has("front"):
				w.tyre = p.front[0]
				w.scale = p.front[1]
				w.width = p.front[2]
		out.append(w)
	return out


## The picture's wheels (Vector3(x, y, r), rear first) with tyres of other sizes on: each still stands where its own
## did on the ground, bigger or smaller round it.
static func fitted(wheels: Array, looks: Array) -> Array:
	var out: Array = []
	for i in wheels.size():
		var w: Vector3 = wheels[i]
		var r: float = w.z * (float(looks[i].scale) if i < looks.size() else 1.0)
		out.append(Vector3(w.x, w.y + w.z - r, r))
	return out


## The tyre on the driven wheels with tyre part `part_id` fitted ("" = its own).
static func tyre_for(model_id: String, part_id := "") -> String:
	for w in look(model_id, part_id, "", "", Color.WHITE):
		if w.driven:
			return w.tyre
	return factory(model_id)[1]


## Tyre, brake disc and the dark behind the spokes.
static func back(tyre: String) -> Texture2D:
	var key := "back " + tyre
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(_back(tyre))
	return _cache[key]


## The rim in its colour with the tyre's writing; "blur" when it turns too fast to see.
static func front(style: String, tyre: String, colour: Color, blur := false, bolts := false) -> Texture2D:
	var key := "%s %s %s %s %s" % [style, tyre, colour.to_html(false), blur, bolts]
	if not _cache.has(key):
		var img := _front(style, tyre, colour)
		if bolts:
			_bolt_ring(img, TYRES[tyre].rim)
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
					var grooves: float = GROOVES.get(tyre, 44)
					var groove := grooves > 0.0 and fposmod(p.angle() / TAU * grooves, 1.0) < 0.35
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


## A beadlock: a polished ring clamped over the rim's edge, held by a ring of bolts.
static func _bolt_ring(img: Image, rim: float) -> void:
	for y in SIZE:
		for x in SIZE:
			var p := _at(x, y)
			var q := p.length() / rim
			if q < 0.78 or q > 1.0:
				continue
			var light := clampf(0.5 - p.normalized().dot(Vector2(0.45, 0.75)) * 0.5, 0.0, 1.0)
			var c := Color("5c6068").lerp(Color("c4c8d0"), light)
			if q < 0.81 or q > 0.97:
				c = Color("1c1d22")  # the ring's edges
			var turn := absf(fposmod(p.angle() / TAU * 10.0, 1.0) - 0.5)
			var mid := absf(q - 0.89)
			if turn < 0.2 and mid < 0.06:
				c = Color("f4f6fa") if turn < 0.1 and mid < 0.03 else Color("141518")  # a bolt head, dark round it
			img.set_pixel(x, y, c)


## What is on the side wall "t" of the way from rim to tread.
static func _mark(kind: String, p: Vector2, t: float) -> Color:
	var turn := fposmod(p.angle() / TAU, 1.0)
	match kind:
		"line":
			return Color(1, 1, 1, 0.12) if t > 0.36 and t < 0.44 else Color(0, 0, 0, 0)
		"band":
			return Color("ece8dc") if t > 0.2 and t < 0.56 else Color(0, 0, 0, 0)
		"letters", "yellow", "ghost":
			var ink := Color("e8e6e0") if kind == "letters" else (Color("f0c030") if kind == "yellow" else Color("b070ff"))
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
