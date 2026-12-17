extends SceneTree
## The rear views (art_src/cockpits/rears<n>.png, six cars each: magenta background, green paint) as
## art/rears/<model>/shell.png and paint.png (the paint in grey, for the car's own colour).
##   godot --headless --path . -s tools/import_rears.gd

const REAR_W := 120
const REARS := [
	["vortek_regent", "brennwald_perle", "vortek_hopper", "ashdown_falconer", "vortek_rattler", "vortek_kestrel"],
	["vortek_starliner", "vortek_deuce", "vortek_stinger_gt", "vortek_warden", "vortek_marshal", "vortek_stinger_r"],
	["vortek_bullnose", "brennwald_kasten", "vortek_hauler", "ashdown_drover", "vortek_mauler", "delorme_puce"],
	["kanzai_pixel", "brennwald_kurz", "corvara_lancetta", "brennwald_kolibri", "kanzai_kite", "kanzai_mame"],
	["brennwald_stark", "kanzai_shiro", "kanzai_raijin", "brennwald_heck", "kanzai_gale", "kanzai_tabi"],
	["kanzai_arashi", "brennwald_sturm", "kanzai_oni", "nordvik_volt", "ashdown_wisp", "kanzai_kaminari"],
	["brennwald_blitz", "vortek_reaper", "ashdown_meteor", "corvara_fulmine", "corvara_cuneo", "brennwald_rakete"],
	["corvara_tempesta", "vortek_spectre", "ashdown_paragon", "nordvik_skoll", "corvara_zenit", ""],
	[],
	["corvara_pulce", "corvara_gelato", "ashdown_requiem", "vortek_interceptor", "nordvik_elk", "kanzai_rotor"],
	["vortek_ox", "nordvik_lyn", "kanzai_shogun", "ashdown_bluebird", "vortek_rail", "vortek_outlaw"],
	["nocturne", "", "", "", "", ""],
]


func _initialize() -> void:
	for k in REARS.size():
		var path := "res://art_src/cockpits/rears%d.png" % (k + 1 if k < 8 else k)
		if REARS[k].is_empty() or not FileAccess.file_exists(path):
			continue
		var img := Image.load_from_file(path)
		img.convert(Image.FORMAT_RGBA8)
		var cell := Vector2i(img.get_width() / 3, img.get_height() / 2)
		for i in 6:
			if REARS[k][i] == "":
				continue
			var part := img.get_region(Rect2i(Vector2i(i % 3, i / 3) * cell, cell))
			var box := _car_box(part)
			part = part.get_region(box)
			_save(_keyed(_small(part, Vector2i(REAR_W, roundi(float(REAR_W) * box.size.y / box.size.x)))), "res://art/rears/" + REARS[k][i])
	print("import_rears: done")
	quit()


## Every pixel of the small picture is the middle one, by brightness, of what it stands for: sharp, without stray dots.
func _small(img: Image, size: Vector2i) -> Image:
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var p := Vector2(img.get_size()) / Vector2(size)
	for y in size.y:
		for x in size.x:
			var seen := PackedFloat32Array()
			var by := {}
			for j in 3:
				for i in 3:
					var c := img.get_pixel(mini(int((x + (i + 0.5) / 3.0) * p.x), img.get_width() - 1), mini(int((y + (j + 0.5) / 3.0) * p.y), img.get_height() - 1))
					seen.append(c.get_luminance() + (2.0 if _glass(c) else 0.0))
					by[seen[-1]] = c
			seen.sort()
			out.set_pixel(x, y, by[seen[4]])
	return out


static func _glass(c: Color) -> bool:
	return c.h > 0.77 and c.h < 0.9 and c.s > 0.55 and c.v > 0.45


static func _green(c: Color) -> bool:
	return c.h > 0.23 and c.h < 0.45 and c.s > 0.45 and c.v > 0.06


## Glass out, the bonnet (or body) in grey on its own layer. [shell, paint]
func _keyed(img: Image) -> Array:
	var w := img.get_width()
	var h := img.get_height()
	var paint := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bright := 0.01
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if _green(c):
				bright = maxf(bright, c.v)
	var from := img.duplicate() as Image
	for y in h:
		for x in w:
			var c := from.get_pixel(x, y)
			if not _green(c) and c.h > 0.2 and c.h < 0.47 and c.s > 0.12 and _near(from, x, y, _green):  # light on the paint
				paint.set_pixel(x, y, Color(1, 1, 1, 1))
				img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - c.s, 0.2, 0.75) * c.v))
			elif _glass(c):
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif _green(c):
				# White light on the paint stays white: what isn't saturated shows as shine over the colour.
				var v := clampf(c.v / bright, 0.0, 1.0)
				paint.set_pixel(x, y, Color(v, v, v, 1.0))
				img.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - c.s) * 0.9, 0.0, 0.6)) if c.s < 0.8 else Color(0, 0, 0, 0))
			elif c.h > 0.75 and c.h < 0.95 and c.s > 0.25 and _near(from, x, y, _glass):  # the key colour on an edge
				img.set_pixel(x, y, Color(c.g, c.g, c.g * 1.15, 1.0).darkened(0.2))
	return [img, paint]


static func _near(img: Image, x: int, y: int, what: Callable) -> bool:
	for j in range(maxi(0, y - 1), mini(img.get_height(), y + 2)):
		for i in range(maxi(0, x - 1), mini(img.get_width(), x + 2)):
			if what.call(img.get_pixel(i, j)):
				return true
	return false


func _save(layers: Array, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	layers[0].save_png(dir + "/shell.png")
	layers[1].save_png(dir + "/paint.png")


## Where the car stands in its cell: the biggest thing that isn't background.
func _car_box(img: Image) -> Rect2i:
	var w := img.get_width()
	var h := img.get_height()
	var cols := PackedInt32Array()
	var rows := PackedInt32Array()
	cols.resize(w)
	rows.resize(h)
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			if not _glass(img.get_pixel(x, y)):
				cols[x] += 1
				rows[y] += 1
	var a := _run(cols, 4)
	var b := _run(rows, 6)
	return Rect2i(a.x, b.x, maxi(2, a.y - a.x), maxi(2, b.y - b.x))


## The longest stretch with something in it.
func _run(sums: PackedInt32Array, least: int) -> Vector2i:
	var best := Vector2i(0, 0)
	var from := -1
	for i in range(0, sums.size() + 2, 2):
		var full := i < sums.size() and sums[i] >= least
		if full and from < 0:
			from = i
		elif not full and from >= 0:
			if i - from > best.y - best.x:
				best = Vector2i(from, i)
			from = -1
	return best
