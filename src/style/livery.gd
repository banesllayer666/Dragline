class_name Livery
extends RefCounted
## How a car looks: paint zones, stripe, number, sponsor decals, wheels, aero and body kit, ride
## height, window tint, exhaust. Visual only — performance is the parts' job.

## Master paint palette (hex, no "#").
const PALETTE: PackedStringArray = ["c8282d", "e0702a", "e0b020", "f0e060", "2da84a", "1f6e3a", "30b8c0", "2d6ac8",
	"1c2f6e", "9a3cc8", "d04c9a", "f0f0f0", "b8b8c0", "6a6a74", "2a2a30", "141018", "8a6a4a", "c8a060",
	"5a3020", "ff9a3c", "7aff8a", "4ad0ff", "ffe08a", "a01818"]
const SPONSORS: PackedStringArray = ["Vortex Oil", "Kanzai Tyres", "Brennwald Bearings", "Redline Garage",
	"Stinger Fuel", "Night Owl Energy"]
const OPTIONS := {
	"stripe": ["none", "racing", "side", "flames"],
	"wheel_style": ["five_spoke", "dish", "mesh", "drag_star", "steel", "wire", "slot_mag", "off_road", "turbine", "ten_spoke", "twin_five", "aero", "six_spoke", "deep_dish", "blade", "y_spoke"],
	"wing": ["none", "lip", "gt", "drag"],
	"scoop": ["none", "small", "cowl"],
	"kit": ["stock", "widebody", "drag_lite"],
	"tint": ["clear", "light", "dark"],
	"exhaust": ["stock", "side", "zoomies"],
}
## The inside (Cabin3D): "own" is what the car came with.
const CABIN := {
	"cab_wheel": ["own", "classic", "sport", "deep", "race", "wood", "four"],
	"cab_gauges": ["own", "white", "black", "cream", "display", "race"],
	"cab_knob": ["own", "ball", "eight", "skull", "pistol"],
	"cab_charm": ["own", "none", "dice", "tree", "disc", "spanner"],
	"cab_cage": ["own", "none", "cage"],
}
## Its colours; "" is the car's own.
const CABIN_COLOURS: PackedStringArray = ["cab_dash", "cab_trim", "cab_glow"]
const COLOUR_FIELDS: PackedStringArray = ["body", "stripe_color", "roof", "number_color", "rim_color"]
const MAX_SPONSORS := 3
## The marks that count the car's wins (WinMarks): what they are, which picture, and where on the car. Free, like decals.
const MARKS := {"mark": WinMarks.KINDS, "mark_logo": WinMarks.LOGO_CHOICES, "mark_spot": WinMarks.SPOTS}

var body := "c8282d"
var stripe_color := "f0f0f0"
var roof := "c8282d"
var stripe := "none"
## 0..99, or -1 for no number.
var number := 11
var number_color := "f0f0f0"
var sponsors: Array[String] = []
var wheel_style := "five_spoke"
var rim_color := "8a6a4a"
var wing := "lip"
var scoop := "none"
var kit := "stock"
## −2 (slammed) .. +2 (raised), in pixels.
var ride := 0
var tint := "clear"
var exhaust := "stock"
var cab_wheel := "own"
var cab_gauges := "own"
var cab_knob := "own"
var cab_charm := "own"
var cab_cage := "own"
var cab_dash := ""
var cab_trim := ""
var cab_glow := ""
## Win marks show from the first win ("3 WINS" on the door); "none" takes them off.
var mark := "count"
var mark_logo := "star"
var mark_spot := "door"
## The player's own picture for the marks: a small PNG in base64 (WinMarks.clean_image), "" = none.
var mark_image := ""
## How many races the car has won, as its marks show it (a copy of CarBuild.wins, which CarSave keeps in step).
var wins := 0


func colour(field: String) -> Color:
	return Color(str(get(field)))


func to_dict() -> Dictionary:
	var d := {"number": number, "ride": ride, "sponsors": sponsors.duplicate()}
	for f in COLOUR_FIELDS:
		d[f] = get(f)
	for f in OPTIONS:
		d[f] = get(f)
	for f in CABIN:
		d[f] = get(f)
	for f in CABIN_COLOURS:
		d[f] = get(f)
	for f in MARKS:
		d[f] = get(f)
	if mark_image != "":
		d["mark_image"] = mark_image
	if wins > 0:
		d["wins"] = wins
	return d


## A livery from saved or network data; anything unknown keeps its default.
static func from_dict(d) -> Livery:
	var l := Livery.new()
	if not (d is Dictionary):
		return l
	for f in COLOUR_FIELDS:
		if d.get(f) is String and PALETTE.has(d[f]):
			l.set(f, d[f])
	for f in OPTIONS:
		if d.get(f) is String and OPTIONS[f].has(d[f]):
			l.set(f, d[f])
	for f in CABIN:
		if d.get(f) is String and CABIN[f].has(d[f]):
			l.set(f, d[f])
	for f in CABIN_COLOURS:
		if d.get(f) is String and (d[f] == "" or PALETTE.has(d[f])):
			l.set(f, d[f])
	for f in MARKS:
		if d.get(f) is String and MARKS[f].has(d[f]):
			l.set(f, d[f])
	l.mark_image = WinMarks.clean_image(d.get("mark_image"))
	var w = d.get("wins")
	if (w is float or w is int) and is_finite(float(w)):
		l.wins = clampi(int(w), 0, CarWins.MAX_WINS)
	var n = d.get("number")
	if n is float or n is int:
		l.number = int(n) if int(n) >= 0 and int(n) <= 99 else -1
	var r = d.get("ride")
	if r is float or r is int:
		l.ride = clampi(int(r), -2, 2)
	if d.get("sponsors") is Array:
		for s in d.sponsors:
			if s is String and SPONSORS.has(s) and not l.sponsors.has(s) and l.sponsors.size() < MAX_SPONSORS:
				l.sponsors.append(s)
	return l


## A signature look for a driver (deterministic from the seed).
## The colours cars leave a factory in.
const FACTORY: PackedStringArray = ["c8282d", "2d6ac8", "1c2f6e", "1f6e3a", "f0f0f0", "b8b8c0", "6a6a74", "2a2a30", "a01818", "c8a060", "e0b020", "30b8c0", "ffe08a", "e0702a"]


## As it left the factory: one sober colour, plain wheels, no number and nothing bolted on.
## "model_id" puts the model's own wheels on it.
static func factory(seed: int, model_id := "") -> Livery:
	var l := Livery.new()
	l.body = FACTORY[absi(hash([seed, "colour", seed / 7])) % FACTORY.size()]
	l.roof = "2a2a30" if absi(hash([seed, "roof"])) % 5 == 0 else l.body
	l.stripe_color = "b8b8c0" if l.body not in ["f0f0f0", "b8b8c0"] else "6a6a74"
	l.rim_color = "b8b8c0"
	l.wheel_style = ["five_spoke", "dish", "mesh"][absi(hash([seed, "wheels"])) % 3]
	if model_id != "":
		l.wheel_style = WheelArt.factory(model_id)[0]
		l.rim_color = WheelArt.factory(model_id)[2]
	l.wing = "none"
	l.number = -1
	return l


static func random_for(seed: int) -> Livery:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var l := Livery.new()
	for f in COLOUR_FIELDS:
		l.set(f, PALETTE[rng.randi_range(0, PALETTE.size() - 1)])
	for f in OPTIONS:
		var opts: Array = OPTIONS[f]
		l.set(f, opts[rng.randi_range(0, opts.size() - 1)])
	l.number = rng.randi_range(1, 99)
	l.ride = rng.randi_range(-2, 1)
	for i in rng.randi_range(0, MAX_SPONSORS):
		var s: String = SPONSORS[rng.randi_range(0, SPONSORS.size() - 1)]
		if not l.sponsors.has(s):
			l.sponsors.append(s)
	_tasteful(l, seed)
	return l


const RIMS: PackedStringArray = ["b8b8c0", "b8b8c0", "f0f0f0", "6a6a74", "2a2a30", "8a6a4a", "e0b020"]


## People who spend this much on a car don't paint it with their eyes shut: metal rims, a roof that goes with the body and a
## stripe you can tell from it.
static func _tasteful(l: Livery, seed: int) -> void:
	l.rim_color = RIMS[absi(hash([seed, "rims"])) % RIMS.size()]
	l.roof = [l.body, l.body, l.body, "2a2a30", "f0f0f0"][absi(hash([seed, "top"])) % 5]
	var dark := Color(l.body).get_luminance() < 0.45
	l.stripe_color = ["f0f0f0", "ffe08a", "b8b8c0"][absi(hash([seed, "line"])) % 3] if dark else ["141018", "1c2f6e", "a01818"][absi(hash([seed, "line"])) % 3]
	l.number_color = "f0f0f0" if dark else "141018"
