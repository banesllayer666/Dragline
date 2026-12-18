class_name Plugs
extends RefCounted
## What the spark plugs tell after a run, for who can read them: how the mixture was (the colour), when the spark came (the mark on
## the strap) and whether it knocked (specks). As rough as a real one, true as far as it goes, and only about the last run.

## Mixture: -2 far too rich .. 0 right .. 2 far too lean. Spark: -1 late, 0 right, 1 early. Specks: 0 none, 1 a shine, 2 black, 3 metal.
const KEYS := {"mix": [-2, 2], "spark": [-1, 1], "specks": [0, 3]}
const MIX_A_BIT := 0.4
const MIX_A_LOT := 1.1
const LATE_DEG := -3.5
const EARLY_DEG := 2.0
## An engine that doesn't get enough fuel is that much leaner than the setting says.
const STARVED_AFR := 1.2

const MIX_WORDS := {-2: "Black and dry: far too much fuel.", -1: "Dark brown: a little too much fuel.", 0: "Light brown: the mixture is right.",
	1: "Pale: not quite enough fuel.", 2: "White: far too little fuel gets there."}
const SPARK_WORDS := {-1: "The mark is at the end of the strap: the spark comes late.", 0: "The mark is half way along the strap: the spark is right.",
	1: "The mark is down by the thread: the spark comes too early."}
const SPECK_WORDS := {0: "", 1: "The white shines like glass: it is close to knocking.", 2: "Black specks: it knocks.", 3: "Specks of metal: a piston is breaking up."}

const W := 34
const H := 46


## What the plugs look like after a run of `b` in the car as it ran (`s`: with the night's weather and its temperature).
static func after(b: CarBuild, s: CarSpec) -> Dictionary:
	if b.model.is_electric():
		return {}
	var lean := s.afr - b.best_afr() + (STARVED_AFR if Fuel.starved(b) else 0.0)
	var mix := 0
	if absf(lean) > MIX_A_BIT:
		mix = int(signf(lean)) * (2 if absf(lean) > MIX_A_LOT else 1)
	if b.has_fault(Mishap.PLUG_FAULT):
		mix = -2
	var early := b.clamped_tune().ignition_adv_deg - b.best_adv()
	var specks := 0
	if b.has_fault(Knock.PISTON):
		specks = 3
	elif Knock.over(s.knock_room) > 0.0:
		specks = 2
	elif s.knock_room < Knock.CLOSE:
		specks = 1
	return {"mix": mix, "spark": -1 if early < LATE_DEG else (1 if early > EARLY_DEG else 0), "specks": specks}


## A reading from a save, or {}.
static func clean(d) -> Dictionary:
	if not (d is Dictionary):
		return {}
	var out := {}
	for k in KEYS:
		var v = d.get(k)
		if not (v is float or v is int) or not is_finite(float(v)):
			return {}
		out[k] = clampi(int(v), KEYS[k][0], KEYS[k][1])
	return out


static func words(p: Dictionary) -> String:
	if p.is_empty():
		return "New plugs. Make a run, then look at them."
	var out: Array[String] = [MIX_WORDS[p.mix], SPARK_WORDS[p.spark]]
	if p.specks > 0:
		out.append(SPECK_WORDS[p.specks])
	return " ".join(out.map(func(x): return Lang.t(x)))


# --- the picture ------------------------------------------------------------------------

const C_EDGE := Color("12131a")
const C_STEEL := Color("8a90a4")
const C_STEEL_LIGHT := Color("c4c9d8")
const C_STEEL_DARK := Color("525869")
const C_NEW := Color("ece8dc")
const C_MARK := Color("3d5a9c")
const MIX_COLOURS := {-2: Color("24211f"), -1: Color("6b4a30"), 0: Color("c39a68"), 1: Color("dccfb4"), 2: Color("f8f8f4")}


## The end of the plug that was in the fire, W × H pixels: the thread, the white (or not so white) nose, the pin and the strap over it.
static func draw(p: Dictionary) -> Image:
	var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	# Thread: rings of steel, narrower in the grooves.
	for y in range(0, 20):
		var groove := y % 3 == 2
		var x0 := 6 if groove else 4
		for x in range(x0, W - x0):
			var c := C_STEEL_DARK if groove else (C_STEEL_LIGHT if x < 11 and x > 5 else C_STEEL)
			if x > 24:
				c = c.darkened(0.3)
			img.set_pixel(x, y, C_EDGE if x == x0 or x == W - x0 - 1 else c)
	# The rim, sooty with too much fuel.
	var rim: Color = C_STEEL_DARK.lerp(MIX_COLOURS[-2], 0.75) if not p.is_empty() and p.mix < 0 else C_STEEL_DARK
	for y in range(20, 23):
		for x in range(5, W - 5):
			img.set_pixel(x, y, C_EDGE if x == 5 or x == W - 6 or y == 22 else rim)
	# The nose tapers towards the pin; its colour is the mixture.
	var nose: Color = C_NEW if p.is_empty() else MIX_COLOURS[p.mix]
	for y in range(23, 33):
		var half := 7 - (y - 23) / 3
		for x in range(17 - half - 1, 17 + half + 1):
			var edge := x == 17 - half - 1 or x == 17 + half
			img.set_pixel(x, y, C_EDGE if edge else (nose.lightened(0.18) if x < 15 else (nose.darkened(0.18) if x > 18 else nose)))
	for y in range(33, 37):
		for x in range(15, 19):
			img.set_pixel(x, y, C_EDGE if x == 15 or x == 18 else C_STEEL_LIGHT)
	# The strap comes down on the right and bends under the pin.
	for y in range(23, 43):
		for x in range(26, 30):
			_steel(img, x, y, x == 26 and y < 39 or x == 29)
	for x in range(11, 30):
		for y in range(39, 43):
			_steel(img, x, y, y == 39 and x < 27 or y == 42 or x == 11 or x == 29)
	if p.is_empty():
		return img
	# How far along the strap the heat got: at its end with a late spark, by the thread with an early one.
	var mark: Rect2i = {-1: Rect2i(12, 40, 4, 2), 0: Rect2i(26, 40, 3, 2), 1: Rect2i(27, 25, 2, 4)}[p.spark]
	for y in range(mark.position.y, mark.end.y):
		for x in range(mark.position.x, mark.end.x):
			img.set_pixel(x, y, C_MARK)
	if p.specks == 1:
		for at in [Vector2i(13, 25), Vector2i(13, 26), Vector2i(14, 24), Vector2i(14, 25)]:
			img.set_pixelv(at, Color.WHITE)
	elif p.specks > 1:
		var dots := [Vector2i(12, 24), Vector2i(16, 25), Vector2i(20, 24), Vector2i(14, 27), Vector2i(19, 28), Vector2i(16, 30), Vector2i(21, 26)]
		for i in dots.size():
			var metal: bool = p.specks == 3 and i % 2 == 0
			# Black doesn't show on soot: there they are grey.
			img.set_pixelv(dots[i], Color("a9c4e8") if metal else (C_EDGE if p.mix > -2 else C_STEEL))
	return img


static func _steel(img: Image, x: int, y: int, edge: bool) -> void:
	img.set_pixel(x, y, C_EDGE if edge else (C_STEEL_LIGHT if (x + y) % 5 == 0 else C_STEEL))


## The picture and the words side by side, for the pits and the service page.
static func show(parent: Control, p: Dictionary, size := PixelSkin.SMALL) -> void:
	var r := Kit.row(parent, 6)
	r.add_child(Kit.picture(ImageTexture.create_from_image(draw(p))))
	var l := Kit.wrapped(words(p), PixelSkin.C_TEXT, size)
	r.add_child(l)
