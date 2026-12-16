class_name CockpitData
extends RefCounted
## What each car looks like from the driver's seat. tools/draw_cockpits.gd draws the interiors from it into
## art/cockpits/<model>/, and CockpitView puts the working dials where it says.

## Where the driver sits across the 480-pixel view.
const SEATS := {"left": 168.0, "right": 312.0, "middle": 240.0}
const DIAL_Y := 190.0
const WHEEL_Y := 240.0

## The kinds of dashboard, with what they have unless a car says otherwise.
## shape: the dashboard's outline. face: what it is faced with ("paint" = the car's own colour). dash: the padded top.
## hood: what you see of the bonnet. eye: metres above the road. pillar / rake: thickness and lean of the screen pillars.
const KINDS := {
	"fifties": {"shape": "flat", "face": "paint", "face_c": "808080", "dash": "2a2622", "wheel": "banjo", "wheel_c": "e8dcc0", "r": 80, "dials": "wide", "ring": "chrome",
		"dial_c": "e8e0c8", "ink": "201c18", "needle": "c8282d", "hood": "round", "eye": 1.3, "pillar": 7, "rake": 14, "accent": "d8d8e0", "with": ["radio", "chrome_strip"]},
	"slab": {"shape": "slab", "face": "wood", "face_c": "6a4426", "dash": "3a2a24", "wheel": "two_spoke", "wheel_c": "2a2422", "r": 78, "dials": "wide", "ring": "chrome",
		"dial_c": "141414", "ink": "d8d0b8", "needle": "e0702a", "hood": "long", "eye": 1.25, "pillar": 8, "rake": 20, "accent": "c8b48a", "with": ["radio", "vents"]},
	"muscle": {"shape": "humps", "face": "brushed", "face_c": "8a8c94", "dash": "1c1c20", "wheel": "wood3", "wheel_c": "7a4a24", "r": 76, "dials": "twin", "ring": "chrome",
		"dial_c": "101014", "ink": "e8e8e8", "needle": "e0702a", "hood": "bulge", "eye": 1.15, "pillar": 8, "rake": 26, "accent": "c8ccd8", "with": ["vents", "radio", "shifter"]},
	"sixties": {"shape": "crown", "face": "brushed", "face_c": "9a9ca4", "dash": "201c1a", "wheel": "wood3", "wheel_c": "8a5428", "r": 74, "dials": "twin_row", "ring": "chrome",
		"dial_c": "0e0e12", "ink": "f0f0f0", "needle": "f0f0f0", "hood": "long_bulge", "eye": 1.05, "pillar": 6, "rake": 24, "accent": "d8d8e0", "with": ["toggles", "shifter"]},
	"eighties": {"shape": "box", "face": "plastic", "face_c": "34343a", "dash": "26262a", "wheel": "sport3", "wheel_c": "1a1a1e", "r": 72, "dials": "twin", "ring": "flat",
		"dial_c": "121216", "ink": "e8e8e8", "needle": "ff7a2a", "hood": "flat", "eye": 1.15, "pillar": 8, "rake": 28, "accent": "8a8f9e", "with": ["vents", "radio", "shifter"]},
	"nineties": {"shape": "wrap", "face": "plastic", "face_c": "3a3c44", "dash": "24262c", "wheel": "airbag3", "wheel_c": "1a1a1e", "r": 72, "dials": "twin", "ring": "flat",
		"dial_c": "0e0e14", "ink": "e8f0e8", "needle": "ff5a3a", "hood": "flat", "eye": 1.1, "pillar": 8, "rake": 34, "accent": "6a7080", "with": ["vents", "radio", "shifter"]},
	"modern": {"shape": "smooth", "face": "plastic", "face_c": "2a2c34", "dash": "1c1e24", "wheel": "flat3", "wheel_c": "18181c", "r": 70, "dials": "digital", "ring": "none",
		"dial_c": "05070c", "ink": "e8f0ff", "needle": "ff4a3a", "hood": "smooth", "eye": 1.12, "pillar": 10, "rake": 40, "accent": "4ad0ff", "with": ["screen", "slim_vents", "glow"]},
	"super": {"shape": "low", "face": "leather", "face_c": "5a2420", "dash": "1c1a1c", "wheel": "flat3", "wheel_c": "141416", "r": 68, "dials": "digital", "ring": "none",
		"dial_c": "05060a", "ink": "f0f0f0", "needle": "ff3a2a", "hood": "none", "eye": 0.95, "pillar": 9, "rake": 52, "accent": "e0b020", "with": ["round_vents", "tunnel", "glow"]},
	"race": {"shape": "panel", "face": "carbon", "face_c": "2a2c32", "dash": "18181a", "wheel": "suede", "wheel_c": "26262a", "r": 64, "dials": "race", "ring": "none",
		"dial_c": "0a100a", "ink": "c8ffb0", "needle": "ff3a2a", "hood": "vents", "eye": 1.0, "pillar": 7, "rake": 34, "accent": "e0702a", "with": ["cage", "switches", "leds"]},
	"utility": {"shape": "shelf", "face": "plastic", "face_c": "40444a", "dash": "2c2e32", "wheel": "two_spoke", "wheel_c": "1e1e22", "r": 78, "dials": "twin", "ring": "flat",
		"dial_c": "101216", "ink": "e8e8e8", "needle": "ff7a2a", "hood": "square", "eye": 1.65, "pillar": 9, "rake": 12, "accent": "8a8f9e", "with": ["grab", "vents", "radio"]},
}

## model -> its kind of dashboard, and what is its own. Japanese and British cars sit you on the right.
const CARS := {
	# Classics
	"vortek_regent": ["slab", {"dash": "5a1e22", "wheel_c": "5a1e22", "face_c": "7a5030", "hood": "ornament", "with": ["radio", "vents", "clock", "column_shift"]}],
	"brennwald_perle": ["fifties", {"dash": "5c5044", "wheel": "thin2", "wheel_c": "efe6d0", "r": 76, "dials": "single", "hood": "short_round", "eye": 1.2, "with": ["grab", "vase", "radio"]}],
	"vortek_hopper": ["fifties", {"dash": "1c1c20", "wheel": "deep3", "wheel_c": "1a1a1e", "r": 68, "hood": "scoop", "eye": 1.5, "accent": "e0e0e8", "with": ["chrome_strip", "big_tach", "dice", "switches"]}],
	"ashdown_falconer": ["sixties", {"seat": "right", "dash": "1a1614"}],
	"vortek_rattler": ["fifties", {"shape": "narrow", "dash": "3a2218", "wheel": "thin3", "wheel_c": "2a2018", "r": 74, "dials": "oval", "hood": "narrow", "rake": 6, "pillar": 10, "with": ["chrome_strip", "shifter"]}],
	"vortek_kestrel": ["muscle", {"dash": "6a1a1c", "face": "leather", "face_c": "7a2022", "wheel": "thin3", "wheel_c": "201a1a", "hood": "peaks", "eye": 1.0, "rake": 36, "dials": "twin_row"}],
	"vortek_starliner": ["fifties", {"dash": "e8dcc0", "wheel_c": "f0f0f0", "hood": "spears", "accent": "f0f0f8", "with": ["radio", "chrome_strip", "dice", "hula"]}],
	"vortek_deuce": ["fifties", {"shape": "narrow", "face": "turned", "face_c": "a8a8b0", "dash": "1a1412", "wheel": "thin3", "wheel_c": "c8282d", "r": 68, "dials": "oval", "hood": "engine", "rake": 4, "pillar": 8, "with": ["switches", "shifter"]}],
	# Muscle
	"vortek_stinger_gt": ["muscle", {"face": "wood", "face_c": "6a4020"}],
	"vortek_warden": ["modern", {"shape": "humps", "dials": "twin", "ring": "flat", "dial_c": "101014", "wheel": "airbag3", "r": 76, "hood": "twin_scoop", "eye": 1.2, "accent": "e0702a", "rake": 30, "with": ["screen", "slim_vents", "shifter"]}],
	"vortek_marshal": ["muscle", {"face": "crackle", "face_c": "26262a", "wheel": "thin3", "wheel_c": "161618", "dials": "pods", "hood": "shaker", "with": ["pistol", "radio", "vents"]}],
	"vortek_stinger_r": ["modern", {"shape": "humps", "face": "brushed", "face_c": "5a5c64", "dials": "twin", "ring": "chrome", "dial_c": "0c0c12", "wheel": "suede", "wheel_c": "202024", "r": 72, "hood": "vents", "rake": 30, "accent": "c8282d", "with": ["screen", "slim_vents", "shifter"]}],
	# Trucks
	"vortek_bullnose": ["fifties", {"wheel_c": "1e1a18", "dials": "single", "r": 84, "hood": "nose", "eye": 1.7, "rake": 8, "with": ["split", "radio", "grab"]}],
	"brennwald_kasten": ["fifties", {"dash": "4a4438", "wheel": "thin2", "wheel_c": "f0e8d4", "r": 86, "dials": "single", "hood": "none", "eye": 1.8, "rake": 8, "with": ["split", "vase", "curtains"]}],
	"vortek_hauler": ["slab", {"face": "brushed", "face_c": "7a7468", "dash": "3a3026", "dials": "pods", "hood": "square", "eye": 1.65, "rake": 14, "with": ["radio", "cb", "column_shift"]}],
	"ashdown_drover": ["utility", {"seat": "right", "dash": "3a3c34", "face_c": "4a4c40", "with": ["grab", "vents", "compass", "shifter"]}],
	"vortek_mauler": ["utility", {"dash": "1e2024", "face_c": "2c2e34", "wheel": "airbag4", "wheel_c": "18181c", "dials": "twin", "dial_c": "0a0c12", "hood": "twin_scoop", "eye": 1.75, "rake": 20, "accent": "e0702a", "with": ["screen", "vents", "switches", "glow"]}],
	# Hot hatches
	"delorme_puce": ["eighties", {"dash": "5c5448", "face_c": "6a6254", "wheel": "one_spoke", "wheel_c": "3a342c", "dials": "square", "hood": "short", "with": ["radio", "vents"]}],
	"kanzai_pixel": ["eighties", {"seat": "right", "dash": "2c3440", "face_c": "3c4656", "wheel": "deep3", "dials": "square", "hood": "scoop_small", "accent": "ff6ab0", "with": ["charm", "pod", "vents"]}],
	"brennwald_kurz": ["eighties", {"dash": "222226", "accent": "c8282d", "wheel": "sport4", "hood": "short", "with": ["vents", "radio", "golfball", "red_line"]}],
	"corvara_lancetta": ["eighties", {"dash": "202022", "dial_c": "101012", "ink": "f0c030", "needle": "f0c030", "dials": "many", "wheel": "suede", "wheel_c": "26262a", "hood": "scoop_small", "accent": "e0b020", "with": ["vents", "shifter", "switches"]}],
	"brennwald_kolibri": ["modern", {"accent": "30d8c0", "hood": "short", "with": ["screen", "round_vents", "glow"]}],
	# Sports
	"kanzai_kite": ["eighties", {"seat": "right", "dash": "2c241e", "face_c": "3c322a", "wheel": "deep3", "accent": "c86428", "needle": "ff9a3c", "with": ["vents", "charm", "shifter", "red_line"]}],
	"kanzai_mame": ["nineties", {"seat": "right", "ring": "chrome", "wheel": "airbag3", "r": 68, "hood": "soft_peaks", "eye": 1.0, "dash": "1e1e22", "with": ["round_vents", "radio", "shifter"]}],
	"brennwald_stark": ["eighties", {"dash": "2a2a2e", "wheel_c": "18181c", "accent": "3a6ad8", "dials": "twin", "with": ["vents", "radio", "shifter", "tilt"]}],
	"kanzai_shiro": ["nineties", {"seat": "right", "dash": "34363e", "face_c": "484c56", "wheel": "deep3", "with": ["vents", "pod", "radio", "shifter"]}],
	"kanzai_raijin": ["nineties", {"seat": "right", "dials": "centre", "dash": "18181c", "face_c": "26262c", "hood": "long", "with": ["vents", "three_pods", "shifter"]}],
	"brennwald_heck": ["sixties", {"shape": "upright", "face": "leather", "face_c": "3a2e28", "dash": "221e1c", "dials": "five", "ring": "flat", "wheel": "deep3", "wheel_c": "1c1a18", "hood": "fenders", "needle": "ff7a2a", "with": ["vents", "shifter"]}],
	# Modern
	"kanzai_gale": ["nineties", {"seat": "right", "dash": "1c1c20", "face_c": "2a2a30", "dial_c": "e8e8ec", "ink": "202028", "hood": "vents", "accent": "c8282d", "with": ["vents", "pod", "navi", "shifter", "red_line"]}],
	"kanzai_tabi": ["nineties", {"seat": "right", "dash": "4c463e", "face": "wood", "face_c": "7a5a38", "wheel": "airbag4", "wheel_c": "3a342e", "hood": "scoop_small", "with": ["vents", "navi"]}],
	"kanzai_arashi": ["nineties", {"seat": "right", "dash": "222a34", "face_c": "303a48", "dials": "centre", "wheel": "suede", "wheel_c": "20242c", "hood": "scoop", "accent": "e0b020", "with": ["vents", "rally", "shifter", "switches"]}],
	"brennwald_sturm": ["modern", {"accent": "3a7aff", "face": "carbon", "face_c": "2c2e36", "hood": "bulge", "wheel": "flat3"}],
	"kanzai_oni": ["modern", {"seat": "right", "shape": "wrap", "dials": "centre", "ring": "flat", "dial_c": "0c0c10", "accent": "ff5a3a", "hood": "vents", "with": ["screen", "vents", "shifter"]}],
	"nordvik_volt": ["modern", {"dash": "d0d4da", "face": "plastic", "face_c": "b8bec8", "wheel_c": "2a2e36", "accent": "58e0ff", "hood": "soft_peaks", "with": ["wide_screen", "glow"]}],
	# Track
	"ashdown_wisp": ["race", {"seat": "right", "face": "brushed", "face_c": "9498a0", "wheel": "suede", "r": 60, "hood": "louvres", "eye": 0.85, "dials": "mini", "with": ["open", "switches", "harness"]}],
	"kanzai_kaminari": ["race", {"seat": "right", "accent": "7aff8a", "with": ["cage", "switches", "leds", "harness"]}],
	"brennwald_blitz": ["race", {"face_c": "34343a", "dash": "222226", "wheel_c": "2c2a2e", "hood": "fenders", "accent": "f0d030", "with": ["cage", "leds", "switches"]}],
	"vortek_reaper": ["race", {"shape": "panel", "face": "brushed", "face_c": "70747c", "wheel": "butterfly", "wheel_c": "1a1a1c", "dials": "giant", "dial_c": "101014", "ink": "f0f0f0", "hood": "blower", "accent": "c8282d", "with": ["cage", "levers", "harness"]}],
	"ashdown_meteor": ["race", {"seat": "middle", "wheel": "yoke", "r": 62, "hood": "arches", "eye": 0.8, "rake": 64, "pillar": 12, "accent": "43d46c", "with": ["leds", "canopy", "switches"]}],
	# Supercars
	"corvara_fulmine": ["super", {"face_c": "8a4a26", "dash": "2a1c16", "dials": "twin", "ring": "flat", "dial_c": "101012", "wheel": "airbag3", "r": 70, "accent": "f0d030", "with": ["round_vents", "gate", "tunnel"]}],
	"corvara_cuneo": ["super", {"shape": "box", "face_c": "c8b48a", "dash": "b8a478", "dials": "many", "ring": "flat", "dial_c": "101012", "ink": "f0c030", "wheel": "thin3", "wheel_c": "1e1a18", "r": 68, "rake": 62, "with": ["gate", "tunnel", "vents"]}],
	"brennwald_rakete": ["super", {"face": "carbon", "face_c": "2e3038", "accent": "7aff8a", "with": ["wide_tunnel", "round_vents", "glow"]}],
	"corvara_tempesta": ["super", {"face": "leather", "face_c": "26262a", "accent": "f0c020", "with": ["hex_vents", "tunnel", "flap", "glow"]}],
	"vortek_spectre": ["super", {"face": "leather", "face_c": "1e3056", "dash": "14161c", "dials": "twin_row", "ring": "flat", "dial_c": "0c0c10", "wheel": "suede", "hood": "low_vents", "accent": "c8ccd8", "with": ["toggles", "tunnel"]}],
	# Hypercars
	"ashdown_paragon": ["super", {"seat": "middle", "face": "carbon", "face_c": "303238", "accent": "ff7a1a", "wheel": "flat3", "with": ["glow", "canopy", "slim_vents"]}],
	"nordvik_skoll": ["super", {"dash": "d8d4cc", "face": "leather", "face_c": "c8c2b6", "wheel_c": "3a3a40", "accent": "48e0d8", "with": ["screen", "round_vents", "glow", "tunnel"]}],
	"corvara_zenit": ["super", {"face": "turned", "face_c": "a89468", "dash": "3a2418", "dials": "twin", "ring": "brass", "dial_c": "141210", "ink": "f0dca8", "needle": "f0dca8", "wheel": "wood3", "wheel_c": "6a3a1c", "r": 68, "accent": "d8a850", "with": ["toggles", "gate", "round_vents"]}],
}


## Everything about a car's interior, the kind's and its own; an unknown car sits in a nineties one.
static func of(model_id: String) -> Dictionary:
	var row: Array = CARS.get(model_id, ["nineties", {}])
	var out: Dictionary = KINDS[row[0]].duplicate(true)
	out.merge(row[1], true)
	out["kind"] = row[0]
	out["x"] = SEATS[out.get("seat", "left")]
	return out


## The working dials: {"of": "rpm"|"mph"|"boost"|"nos"|"plain", "at": Vector2, "r": radius, "face": "round"|"half"|"strip"|...}.
static func dials(c: Dictionary) -> Array:
	var x: float = c.x
	var y := DIAL_Y
	var away := 1.0 if x <= 240.0 else -1.0  # towards the middle of the car
	match c.dials:
		"twin":
			return [_d("rpm", x - 23, y, 18), _d("mph", x + 23, y, 18), _d("nos", x - 50, y + 5, 7), _d("boost", x + 50, y + 5, 7)]
		"twin_row":
			return [_d("rpm", x - 22, y, 17), _d("mph", x + 22, y, 17), _d("boost", x + away * 56, y - 6, 8), _d("nos", x + away * 76, y - 6, 8), _d("plain", x + away * 96, y - 6, 8)]
		"pods":
			return [_d("plain", x - 56, y + 1, 10), _d("rpm", x - 22, y, 16), _d("mph", x + 22, y, 16), _d("nos", x + 56, y + 1, 10)]
		"centre":
			return [_d("rpm", x, y - 2, 20), _d("mph", x + 38, y + 3, 14), _d("boost", x - 34, y - 3, 9), _d("nos", x - 37, y + 15, 7)]
		"five":
			return [_d("rpm", x, y - 2, 19), _d("plain", x - 36, y + 1, 13), _d("mph", x + 36, y + 1, 13), _d("nos", x - 63, y + 5, 10), _d("boost", x + 63, y + 5, 10)]
		"many":
			return [_d("rpm", x - 20, y, 15), _d("mph", x + 16, y, 15), _d("boost", x + 41, y - 8, 7), _d("nos", x + 41, y + 9, 7), _d("plain", x - 44, y - 8, 7), _d("plain", x - 44, y + 9, 7)]
		"single":
			return [_d("mph", x, y, 21), _d("rpm", x + away * 52, y - 42, 10)]
		"wide":
			return [_d("mph", x, y - 4, 40, "half"), _d("rpm", x + away * 58, y - 44, 11), _d("nos", x - 50, y + 12, 6), _d("plain", x + 50, y + 12, 6)]
		"oval":
			return [_d("mph", 240 - 26, 178, 14), _d("rpm", 240 + 26, 178, 14), _d("nos", 240 - 54, 180, 8), _d("plain", 240 + 54, 180, 8)]
		"square":
			return [_d("rpm", x - 24, y, 18, "square"), _d("mph", x + 24, y, 18, "square"), _d("nos", x, y + 8, 5)]
		"mini":
			return [_d("rpm", x, y - 4, 17), _d("mph", x + 32, y, 10, "number"), _d("nos", x - 30, y, 7)]
		"giant":
			return [_d("rpm", x, y - 26, 26), _d("nos", x - 42, y - 6, 9), _d("plain", x + 42, y - 6, 9), _d("mph", x, y + 14, 10, "number")]
		"race":
			return [_d("rpm", x, y - 6, 40, "bar"), _d("mph", x - 18, y + 8, 14, "number"), _d("nos", x + 24, y + 8, 14, "level")]
	return [_d("rpm", x, y - 7, 44, "arc"), _d("mph", x, y + 8, 18, "number"), _d("nos", x + 42, y + 8, 12, "level"), _d("boost", x - 42, y + 8, 12, "level")]


static func _d(what: String, x: float, y: float, r: float, face := "round") -> Dictionary:
	return {"of": what, "at": Vector2(x, y), "r": r, "face": face}
