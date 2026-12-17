extends SceneTree
## The painted interiors (art_src/cockpits/<model>.png, 1536×1024: glass in magenta, the bonnet in green, gauges empty black)
## as art/cockpits/<model>/shell.png and paint.png (the bonnet in grey, for the car's own colour), 480×270; their gauges
## (art_src/cockpits/gauges*.json, in pixels of the original) as data/cockpits.json. And the rear views
## (art_src/cockpits/rears<n>.png, six cars each) as art/rears/<model>/shell.png and paint.png.
##   godot --headless --path . -s tools/import_cockpits.gd [-- <model> ...]

const PITCH := 3.0
const FROM := Vector2(48, 100)
const SIZE := Vector2i(480, 270)
## Things painted over after the import: plain dashboard copied from beside them. [what, where to]
const PATCHES := {"kanzai_shiro": [[Rect2i(112, 199, 26, 26), Vector2i(56, 199)], [Rect2i(114, 199, 15, 26), Vector2i(81, 199)], [Rect2i(114, 209, 14, 16), Vector2i(95, 209)]]}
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
	var only := OS.get_cmdline_user_args()
	var gauges := {}
	for f in DirAccess.get_files_at("res://art_src/cockpits"):
		if f.ends_with(".json"):
			var d = JSON.parse_string(FileAccess.get_file_as_string("res://art_src/cockpits/" + f))
			if d is Dictionary:
				gauges.merge(d, true)
	var out := {}
	var n := 0
	for id in CockpitData.CARS:
		if gauges.has(id):
			out[id] = gauges[id].map(_gauge)
		var path := "res://art_src/cockpits/%s.png" % id
		if not FileAccess.file_exists(path) or (not only.is_empty() and not only.has(id)):
			continue
		var img := Image.load_from_file(path)
		img.convert(Image.FORMAT_RGBA8)
		_save(_keyed(_only_bonnet(_small(img.get_region(Rect2i(Vector2i(FROM), Vector2i(SIZE * PITCH))), SIZE))), "res://art/cockpits/" + id)
		n += 1
	var f := FileAccess.open("res://data/cockpits.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	print("import_cockpits: %d interiors, gauges for %d" % [n, out.size()])
	if only.is_empty():
		_rears()
	quit()


func _gauge(g: Dictionary) -> Dictionary:
	var at := (Vector2(g.x, g.y) - FROM) / PITCH
	if g.shape == "rect":
		return {"shape": "rect", "x": snappedf(at.x, 0.1), "y": snappedf(at.y, 0.1), "w": snappedf(g.w / PITCH, 0.1), "h": snappedf(g.h / PITCH, 0.1)}
	return {"shape": "round", "x": snappedf(at.x, 0.1), "y": snappedf(at.y, 0.1), "r": snappedf(g.r / PITCH, 0.1)}


func _rears() -> void:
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
	print("import_cockpits: rears done")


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


## Some interiors have green trim of their own: only the biggest green thing, the bonnet, is paint. The rest keeps its colour by turning a
## little towards yellow, which the key leaves alone.
func _only_bonnet(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var label := PackedInt32Array()
	label.resize(w * h)
	var sizes := [0]
	for y in h:
		for x in w:
			if label[y * w + x] != 0 or not _green(img.get_pixel(x, y)):
				continue
			sizes.append(0)
			var me := sizes.size() - 1
			var todo := [Vector2i(x, y)]
			label[y * w + x] = me
			while not todo.is_empty():
				var p: Vector2i = todo.pop_back()
				sizes[me] += 1
				for j in range(maxi(0, p.y - 3), mini(h, p.y + 4)):  # over a wiper or a strap
					for i in range(maxi(0, p.x - 3), mini(w, p.x + 4)):
						if label[j * w + i] == 0 and _green(img.get_pixel(i, j)):
							label[j * w + i] = me
							todo.append(Vector2i(i, j))
	var most: int = sizes.max()
	for y in h:
		for x in w:
			var me := label[y * w + x]
			if me != 0 and sizes[me] < most * 0.06:
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, Color.from_hsv(0.215, c.s * 0.9, c.v))
	return img


static func _near(img: Image, x: int, y: int, what: Callable) -> bool:
	for j in range(maxi(0, y - 1), mini(img.get_height(), y + 2)):
		for i in range(maxi(0, x - 1), mini(img.get_width(), x + 2)):
			if what.call(img.get_pixel(i, j)):
				return true
	return false


func _save(layers: Array, dir: String) -> void:
	for p in PATCHES.get(dir.get_file(), []) if dir.contains("cockpits") else []:
		layers[0].blit_rect(layers[0].get_region(p[0]), Rect2i(Vector2i.ZERO, p[0].size), p[1])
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
