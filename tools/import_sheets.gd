extends SceneTree
## Cuts the picture sheets in art_src/sheets into art/parts, art/drivers, art/ui/tools and art/sponsors.
##   godot --headless --path . -s tools/import_sheets.gd
## A picture is "sheet:cell" (cells 0-7, row by row; parts9 has 16, 4 by 4), with an optional "*rrggbb" finish.

const BLUE := "*a8ccff"
const GOLD := "*ffd880"
const RED := "*ff9c84"
const GREY := "*9a9aa4"

const PARTS := {
	"stock_short_block": "parts1:0", "blueprint_50": "parts1:0" + BLUE, "forged_54": "parts1:4", "stroker_58": "parts1:1", "alloy_58": "parts1:4" + GOLD,
	"stock_cams": "parts6:7", "street_cam": "parts6:7" + BLUE, "torque_cam": "parts2:1", "race_cam": "parts6:7" + GOLD, "roller_cam": "parts2:1" + RED,
	"stock_heads": "parts1:2", "ported_heads": "parts1:2" + BLUE, "big_valve_heads": "parts1:2" + GOLD, "race_heads": "parts2:0", "cnc_heads": "parts2:0" + GOLD,
	"stock_intake": "parts2:4", "long_runner": "parts2:5", "dual_plane": "parts1:3" + BLUE, "single_plane": "parts1:3", "tunnel_ram": "parts2:5" + GOLD,
	"stock_fuel": "parts6:3" + GREY, "return_line_fuel": "parts6:3", "high_flow_fuel": "parts7:5", "twin_pump_fuel": "parts7:5" + BLUE,
	"race_fuel": "parts7:5" + GOLD, "methanol_fuel": "parts6:3*a0ff9a",
	"stock_ignition": "parts3:0", "perf_ignition": "parts3:4", "coil_on_plug": "parts3:6", "magneto": "parts3:3", "prog_ignition": "parts7:6",
	"t51_turbo": "parts2:2", "t61_turbo": "parts3:1", "t76_turbo": "parts3:1" + BLUE, "twin_t58": "parts2:2" + GOLD, "roots_blower": "parts6:2",
	"centrifugal": "parts6:2" + BLUE,
	"nos_dry": "parts6:0" + GREY, "nos_single": "parts6:0", "nos_dual": "parts6:1", "nos_port": "parts6:1*c8ffd8", "nos_triple": "parts6:1*ffb0c8",
	"stock_5spd": "parts4:0", "short_throw_5": "parts4:3", "close_ratio_5": "parts4:4", "six_speed": "parts4:2", "drag_4spd": "parts4:5", "sequential": "parts4:6",
	"stock_diff": "parts6:6", "limited_slip": "parts6:6" + BLUE, "locker": "parts5:5", "spool_diff": "parts6:6" + GOLD, "quick_change": "parts6:6" + RED,
	"stock_clutch": "parts6:4", "street_clutch": "parts6:4" + BLUE, "ceramic_clutch": "parts6:4" + GOLD, "twin_disc": "parts6:5", "triple_disc": "parts6:5" + RED,
	"stock_front": "parts5:0", "front_springs": "parts5:3", "front_coilovers": "parts2:7", "drag_struts": "parts5:4", "tubular_front": "parts5:2",
	"stock_rear": "parts5:1", "drag_shocks": "parts7:7", "traction_bars": "parts5:6", "ladder_bar": "parts7:4", "four_link": "parts7:4*8cc0ff",
	"rear_bushings": "parts5:3" + BLUE, "rear_arms": "parts5:2" + BLUE, "drag_irs": "parts5:5" + GOLD,
	"wheelie_short": "parts7:3" + GREY, "wheelie_bars": "parts7:3", "wheelie_adjust": "parts7:3" + BLUE, "wheelie_chromoly": "parts7:3" + GOLD,
	"wheelie_carbon": "parts7:3*707078",
	"street_radial": "parts7:0", "sport_radial": "parts7:1", "semi_slick": "parts7:1" + GOLD, "drag_radial": "parts7:1" + BLUE, "et_slick": "parts7:2",
	"pro_slick": "parts7:2" + GOLD,
	"stripped": "parts8:4", "light_panels": "parts8:5", "aero_kit": "parts8:6", "carbon_panels": "parts8:7", "slippery": "parts8:7" + BLUE,
	"big_radiator": "parts9:0", "race_cooling": "parts9:0" + GOLD, "electric_fans": "parts9:1", "front_intercooler": "parts9:2", "ice_box": "parts9:3",
	"steel_shaft": "parts9:4" + GREY, "chromoly_shaft": "parts9:4" + BLUE, "alloy_shaft": "parts9:4", "carbon_shaft": "parts9:4*707078", "race_axles": "parts9:5",
	"sport_chip": "parts9:6", "race_ecu": "parts9:7", "traction_box": "parts9:7" + BLUE, "timing_box": "parts9:7" + GOLD, "boost_controller": "parts9:8",
	"sport_exhaust": "parts9:9", "titanium_exhaust": "parts9:9*c8b0ff", "long_headers": "parts9:10", "side_pipes": "parts9:11", "open_zoomies": "parts9:12",
	"auto_2": "parts9:13" + GOLD, "auto_3": "parts9:13" + GREY, "auto_6": "parts9:13", "alloy_wheels": "parts9:14", "forged_wheels": "parts9:14" + GOLD,
	"carbon_wheels": "parts9:14*707078", "skinnies": "parts9:14" + GREY, "beadlock_wheels": "parts9:15",
	"bm_nos": "parts6:1*c070ff", "bm_tyres": "parts7:2*c070ff", "bm_turbo": "parts3:1*c070ff", "bm_ecu": "parts7:6*c070ff", "bm_fuel": "parts7:5*c070ff", "bm_gearbox": "parts4:6*c070ff", "bm_clutch": "parts6:5*c070ff", "bm_panels": "parts8:7*c070ff",
}
## The other engine families: five pictures a slot, in the family's own metal.
const FAMILY_CELLS := {"short_block": ["parts1:0", "parts1:5", "parts1:4", "parts1:6", "parts1:1"], "cams": ["parts6:7", "parts6:7", "parts2:1", "parts6:7", "parts2:1"],
	"heads": ["parts1:2", "parts1:2", "parts2:0", "parts2:0", "parts2:0"], "intake": ["parts2:4", "parts1:3", "parts2:5", "parts1:3", "parts2:5"]}
const FAMILY_TINTS := {"k6": ["b8c8e8", "a0c0ff", "90c8ff", "80e0ff", "c0b0ff"], "e6": ["c8d8c8", "b0e0b8", "c8f0a8", "f0f0a0", "a0f0d8"],
	"v12": ["f0d0c0", "ffc0a0", "ffa890", "ffd070", "ff90a8"]}

const DRIVERS := {
	"rookie": "faces_harlan:0", "regular": "faces_harlan:4", "wildcard": "faces_harlan:1", "sharp": "faces_harlan:3", "hothead": "faces_harlan:5",
	"veteran": "faces_harlan:6", "pro": "faces_harlan:7", "champ": "faces_harlan:2",
	"cal_ortega": "faces_sundown:2", "dusty_rhoades": "faces_sundown:4", "mina_kowalski": "faces_sundown:1", "sid_barlow": "faces_sundown:7",
	"hector_vail": "faces_sundown:6", "jolene_pratt": "faces_sundown:3", "rex_calder": "faces_sundown:0", "ivy_santos": "faces_sundown:5",
	"kenji_mori": "faces_minato:0", "aya_fujita": "faces_minato:4", "taro_ishida": "faces_minato:3", "yuki_nagano": "faces_minato:2",
	"daisuke_ota": "faces_minato:1", "rina_kato": "faces_minato:5", "sho_hayama": "faces_minato:7", "mei_tanabe": "faces_minato:6",
	"lukas_brenner": "faces_alpenfeld:0", "greta_vogt": "faces_alpenfeld:4", "matteo_ricci": "faces_alpenfeld:7", "sven_aalto": "faces_alpenfeld:5",
	"elise_moreau": "faces_alpenfeld:1", "jonas_keller": "faces_alpenfeld:2", "anke_weiss": "faces_alpenfeld:6", "viktor_hale": "faces_alpenfeld:3",
}
const TOOLS := {"lift": "tools:0", "engine_hoist": "tools:1", "dyno": "tools:3", "welder": "tools:4", "bay_3": "tools:2", "bay_4": "tools:7"}
const SPONSORS := {"vortex_oil": "sponsors:0", "kanzai_tyres": "sponsors:1", "brennwald_bearings": "sponsors:2", "redline_garage": "sponsors:3",
	"stinger_fuel": "sponsors:4", "night_owl_energy": "sponsors:5"}

var _sheets := {}
var _failures := 0


func _initialize() -> void:
	var parts := PARTS.duplicate()
	for i in 5:  # the electric family has pictures of its own
		for k in 4:
			parts["ev_%s" % ["short_block", "cams", "heads", "intake"][k] + ("" if i == 0 else "_%d" % i)] = "parts8:%d" % k + ["", BLUE, GOLD, RED, "*a0ffc8"][i]
	for prefix in FAMILY_TINTS:
		for slot in FAMILY_CELLS:
			for i in 5:
				var id := "%s_%s" % [prefix, slot] + ("" if i == 0 else "_%d" % i)
				if prefix == "k6" and slot == "intake" and i == 2:
					id = "kanzai_i6_manifold"
				parts[id] = "%s*%s" % [FAMILY_CELLS[slot][i], FAMILY_TINTS[prefix][i]]
	_write(parts, "res://art/parts")
	_write(DRIVERS, "res://art/drivers")
	_write(TOOLS, "res://art/ui/tools")
	_write(SPONSORS, "res://art/sponsors")
	for name in ["title", "workshop"]:  # full-screen pictures: one art pixel per screen pixel
		var img := Image.load_from_file("res://art_src/%s.jpeg" % name)
		img.convert(Image.FORMAT_RGBA8)
		var px := PixelPipeline.sample(img, img.get_width() / 480.0)
		if px.get_region(Rect2i(0, 0, 480, 270)).save_png("res://art/ui/%s.png" % name) != OK:
			_failures += 1
	print("import_sheets: %d pictures, %d failures" % [parts.size() + DRIVERS.size() + TOOLS.size() + SPONSORS.size(), _failures])
	quit(1 if _failures > 0 else 0)


func _write(pictures: Dictionary, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for id in pictures:
		var spec: PackedStringArray = pictures[id].split("*")
		var at := spec[0].split(":")
		var cells := _cells(at[0])
		if cells.size() <= int(at[1]) or cells[int(at[1])].is_empty():
			printerr("import_sheets: no picture for ", id)
			_failures += 1
			continue
		var img: Image = cells[int(at[1])]
		if spec.size() > 1:
			img = PixelPipeline.tinted(img, Color(spec[1]))
		if img.save_png(dir.path_join(id + ".png")) != OK:
			_failures += 1


func _cells(sheet: String) -> Array[Image]:
	if not _sheets.has(sheet):
		var img := Image.load_from_file(("res://art_src/sheets/%s.png" if FileAccess.file_exists("res://art_src/sheets/%s.png" % sheet) else "res://art_src/sheets/%s.jpeg") % sheet)
		img.convert(Image.FORMAT_RGBA8)
		if sheet == "parts9":
			_no_grid(img)
		var p := PixelPipeline.estimate_pitch(img)
		# Finely shaded sheets can hide the grid: 256 art pixels across is how these come out.
		_sheets[sheet] = PixelPipeline.import_sheet(img, 4, 4 if sheet == "parts9" else 2, p if p >= 10.0 else img.get_width() / 256.0, sheet.begins_with("parts") or sheet == "tools")
		print("  %s: pitch %.2f, cells %s" % [sheet, p, _sheets[sheet].map(func(c): return c.get_size())])
	return _sheets[sheet]


## Gemini drew lines between the cells of parts9 (4 x 4): near where a cell ends, rows and columns that are dark almost all the way
## across become paper, a few pixels to each side.
func _no_grid(img: Image) -> void:
	var size := img.get_size()
	for axis in 2:
		var n_along: int = size[axis]
		var across: int = size[1 - axis]
		for k in 5:
			var at := roundi(n_along * k / 4.0)
			for i in range(maxi(0, at - 24), mini(n_along, at + 25)):
				var dark := 0
				for j in across:
					var c := img.get_pixel(i, j) if axis == 0 else img.get_pixel(j, i)
					dark += int(c.get_luminance() < 0.5)
				if dark < across * 0.85:
					continue
				for d in range(-3, 4):
					var ii := clampi(i + d, 0, n_along - 1)
					for j in across:
						if axis == 0:
							img.set_pixel(ii, j, Color.WHITE)
						else:
							img.set_pixel(j, ii, Color.WHITE)
