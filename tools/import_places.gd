extends SceneTree
## The places you go to (art_src/places, full screen: one art pixel per screen pixel) and the sheets of four cars
## (art_src/sheets/cars*.png, 2 × 2 on white, paint in the key colours of docs/art/gemini-briefs.md).
##   godot --headless --path . -s tools/import_places.gd

const PLACES := ["town", "junkyard", "dealership", "office", "speed_shop", "car_lot", "diner", "garage"]
## How far down a taller picture starts, in its own pixels.
const FROM_Y := {"garage": 90}
const CARS := {
	"cars1": ["corvara_lancetta", "vortek_marshal", "ashdown_drover", "kanzai_mame"],
	"cars2": ["kanzai_arashi", "kanzai_tabi", "vortek_deuce", "corvara_cuneo"],
	"cars3": ["nordvik_volt", "vortek_starliner", "brennwald_kasten", "ashdown_meteor"],
	"cars4": ["corvara_pulce", "corvara_gelato", "ashdown_requiem", "vortek_interceptor"],
	"cars5": ["nordvik_elk", "kanzai_rotor", "vortek_ox", "nordvik_lyn"],
	"cars6": ["kanzai_shogun", "ashdown_bluebird", "vortek_rail", "vortek_outlaw"],
	"cars7": ["nocturne", "", "", ""],
}


func _initialize() -> void:
	var bad := 0
	DirAccess.make_dir_recursive_absolute("res://art/places")
	for p in PLACES:
		var img := Image.load_from_file("res://art_src/places/%s.png" % p)
		img.convert(Image.FORMAT_RGBA8)
		if FROM_Y.has(p):
			img = img.get_region(Rect2i(0, FROM_Y[p], img.get_width(), img.get_width() * 9 / 16))
		var px := PixelPipeline.sample(img, img.get_width() / 480.0)
		px = px.get_region(Rect2i(0, 0, 480, mini(270, px.get_height())))
		if px.get_height() < 270:
			px.resize(480, 270, Image.INTERPOLATE_NEAREST)
		bad += int(px.save_png("res://art/places/%s.png" % p) != OK)
	var only := OS.get_cmdline_user_args()
	for sheet in CARS:
		if not only.is_empty() and not only.has(sheet):
			continue
		var img := Image.load_from_file("res://art_src/sheets/%s.png" % sheet)
		img.convert(Image.FORMAT_RGBA8)
		var w := img.get_width() / 2
		var h := _between_rows(img)
		for i in 4:
			var id: String = CARS[sheet][i]
			if id == "":
				continue
			var top := 0 if i < 2 else h
			var tall := h if i < 2 else img.get_height() - h
			var mid := _between_columns(img, top, tall)
			var cell := img.get_region(Rect2i(0 if i % 2 == 0 else mid, top, mid if i % 2 == 0 else img.get_width() - mid, tall))
			var pitch := img.get_width() / 256.0  # finer than estimate_pitch reads: these sheets come out 256 art pixels across
			var layers := PixelPipeline.import_car(cell, pitch)
			if layers.is_empty():
				printerr("no grid: ", id)
				bad += 1
				continue
			_tidy(layers)
			var dir := "res://art/cars/" + id
			DirAccess.make_dir_recursive_absolute(dir)
			for name in layers:
				bad += int(layers[name].save_png(dir.path_join(name + ".png")) != OK)
			var a := CarAnchors.find(layers.detail)
			print("%-18s pitch %.2f  %s  wheels %s" % [id, pitch, layers.detail.get_size(), a.wheels])
	print("import_places: %d failures" % bad)
	quit(1 if bad > 0 else 0)


## The same between the two cars of a row (a long pickup pushes it aside).
func _between_columns(img: Image, top: int, tall: int) -> int:
	var best := Vector2i(img.get_width() / 2, img.get_width() / 2)
	var from := -1
	for x in range(img.get_width() * 35 / 100, img.get_width() * 65 / 100, 2):
		var empty := true
		for y in range(top, top + tall, 3):
			var c := img.get_pixel(x, y)
			if c.v < 0.9 or c.s > 0.08:
				empty = false
				break
		if empty and from < 0:
			from = x
		elif not empty and from >= 0:
			if x - from > best.y - best.x:
				best = Vector2i(from, x)
			from = -1
	return (best.x + best.y) / 2


## The middle of the empty band between the two rows of a sheet (a tall van pushes it down).
func _between_rows(img: Image) -> int:
	var best := Vector2i(img.get_height() / 2, img.get_height() / 2)
	var from := -1
	for y in range(img.get_height() * 3 / 10, img.get_height() * 7 / 10, 2):
		var empty := true
		for x in range(0, img.get_width(), 3):
			var c := img.get_pixel(x, y)
			if c.v < 0.9 or c.s > 0.08:
				empty = false
				break
		if empty and from < 0:
			from = y
		elif not empty and from >= 0:
			if y - from > best.y - best.x:
				best = Vector2i(from, y)
			from = -1
	return (best.x + best.y) / 2


## These sheets are drawn finer than the single pictures, so a few pixels read between two blocks: pinks left in the
## detail belong to the body, bright cyans to the stripe, and the paper seen under the car goes.
func _tidy(layers: Dictionary) -> void:
	var d: Image = layers.detail
	var w := d.get_width()
	var h := d.get_height()
	for y in h:
		for x in w:
			var c := d.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var zone := ""
			if c.h > 0.74 and c.h < 0.975 and c.s > 0.22:
				zone = "body"
			elif c.h > 0.44 and c.h < 0.56 and c.s > 0.62 and c.v > 0.75:
				zone = "stripe"
			if zone != "" and layers.has(zone):
				layers[zone].set_pixel(x, y, Color(c.v, c.v, c.v, 1.0))
				d.set_pixel(x, y, Color(0, 0, 0, 0))
	# The paper between the wheels: white runs standing on the bottom edge of their column.
	for x in w:
		var y := h - 1
		while y >= 0 and d.get_pixel(x, y).a < 0.5 and not _painted(layers, x, y):
			y -= 1
		while y >= 0 and d.get_pixel(x, y).a > 0.5 and d.get_pixel(x, y).s < 0.06 and d.get_pixel(x, y).v > 0.9:
			d.set_pixel(x, y, Color(0, 0, 0, 0))
			y -= 1


func _painted(layers: Dictionary, x: int, y: int) -> bool:
	for z in ["body", "stripe", "roof"]:
		if layers.has(z) and layers[z].get_pixel(x, y).a > 0.5:
			return true
	return false
