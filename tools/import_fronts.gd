extends "res://tools/import_rears.gd"
## The front views (art_src/sheets/fronts/fronts<n>.png, magenta background, green paint) as art/fronts/<model>/shell.png
## and paint.png, 120 wide like the rear views.
##   godot --headless --path . -s tools/import_fronts.gd [-- 8 9 10]   (only those sheets)

## Little badges painted over with what is beside them: model -> rects in the sheet's pixels.
const BADGES := {
	"brennwald_sturm": [Rect2i(488, 403, 48, 19)], "vortek_interceptor": [Rect2i(850, 400, 26, 18)], "vortek_ox": [Rect2i(834, 834, 42, 22)],
	"nordvik_elk": [Rect2i(140, 902, 66, 40)], "brennwald_kurz": [Rect2i(500, 170, 25, 25)], "delorme_puce": [Rect2i(843, 894, 20, 24)], "corvara_pulce": [Rect2i(868, 138, 24, 26)],
	"brennwald_kolibri": [Rect2i(156, 564, 28, 18)], "kanzai_oni": [], "vortek_hopper": [Rect2i(826, 130, 54, 16)], "corvara_lancetta": [Rect2i(793, 182, 18, 14), Rect2i(844, 168, 20, 16)],
}


func _initialize() -> void:
	var n := 0
	var only := OS.get_cmdline_user_args()
	for s in _sheets():
		if not only.is_empty() and not only.has(str(s)):
			continue
		var img := Image.load_from_file("res://art_src/sheets/fronts/fronts%d.png" % s)
		img.convert(Image.FORMAT_RGBA8)
		var cells: Dictionary = _sheets()[s]
		for id in cells:
			for b in BADGES.get(id, []):
				_cover(img, b)
			var c: Array = cells[id]
			var part := img.get_region(Rect2i(c[0], c[1], c[2] - c[0], c[3] - c[1]))
			if s == 4:
				_no_floor(part)
			_neutral(part)
			var box := _whole(part)
			part = part.get_region(box)
			_save(_keyed(_small(part, Vector2i(REAR_W, roundi(float(REAR_W) * box.size.y / box.size.x)))), "res://art/fronts/" + id)
			n += 1
	print("import_fronts: %d" % n)
	quit()


func _sheets() -> Dictionary:
	var out := {}
	_grid(out, 1, [6, 336, 346, 678, 688, 1022], ["vortek_regent", "brennwald_perle", "vortek_hopper", "ashdown_falconer", "vortek_rattler", "vortek_kestrel", "vortek_starliner", "vortek_deuce", "vortek_stinger_gt"])
	_grid(out, 2, [2, 338, 345, 679, 686, 1022], ["vortek_warden", "vortek_marshal", "vortek_stinger_r", "vortek_bullnose", "brennwald_kasten", "vortek_hauler", "ashdown_drover", "vortek_mauler", "delorme_puce"])
	_grid(out, 3, [2, 336, 345, 711, 721, 1022], ["kanzai_pixel", "brennwald_kurz", "corvara_lancetta", "brennwald_kolibri", "kanzai_kite", "kanzai_mame", "brennwald_stark", "kanzai_shiro", "kanzai_raijin"])
	_grid(out, 4, [2, 253, 262, 508, 517, 764, 773, 1020], ["brennwald_heck", "kanzai_gale", "kanzai_tabi", "kanzai_arashi", "brennwald_sturm", "kanzai_oni", "nordvik_volt", "ashdown_wisp", "", "", "", "kanzai_kaminari"])
	_grid(out, 5, [2, 250, 258, 494, 516, 734, 744, 1010], ["brennwald_blitz", "vortek_reaper", "ashdown_meteor", "corvara_fulmine", "corvara_cuneo", "", "corvara_tempesta", "", "brennwald_rakete", "", "vortek_spectre", "ashdown_paragon"])
	out[6] = {"nordvik_skoll": [4, 4, 356, 250], "corvara_zenit": [364, 4, 732, 250], "corvara_pulce": [742, 4, 1020, 250], "corvara_gelato": [4, 262, 336, 680], "ashdown_requiem": [346, 262, 694, 508],
		"vortek_interceptor": [706, 262, 1020, 508], "nordvik_elk": [4, 690, 336, 1020], "kanzai_rotor": [346, 772, 680, 1020], "vortek_ox": [688, 690, 1020, 1022]}
	_grid(out, 7, [5, 302, 345, 678, 686, 1022], ["nordvik_lyn", "kanzai_shogun", "ashdown_bluebird", "vortek_rail", "vortek_outlaw", "nocturne"])
	# 1254 pixels square, every car measured where it stands on the magenta (a few pixels of it around).
	out[8] = {"kanzai_bongo": [45, 18, 373, 343], "nordvik_kloss": [439, 18, 814, 343], "vortek_caravan": [852, 18, 1234, 343],
		"vortek_vandal": [19, 363, 399, 653], "nordvik_mus": [447, 363, 805, 653], "vortek_drifter": [842, 363, 1248, 653],
		"brennwald_winter": [18, 682, 401, 959], "kanzai_suzume": [435, 682, 815, 959], "brennwald_konsul": [842, 682, 1248, 959],
		"kanzai_tombo": [22, 994, 394, 1246], "delorme_mistral": [439, 994, 809, 1246], "vortek_shade": [846, 994, 1242, 1246]}
	out[9] = {"ashdown_rogue": [21, 38, 400, 382], "brennwald_baron": [430, 38, 824, 382], "vortek_behemoth": [846, 38, 1244, 382],
		"kanzai_kamakiri": [14, 461, 403, 808], "vortek_longnose": [428, 461, 824, 808], "delorme_tonnerre": [846, 461, 1245, 808],
		"nordvik_storm": [11, 943, 408, 1199]}
	out[10] = {"brennwald_droschke": [11, 446, 401, 822], "vortek_bellaire": [409, 446, 846, 822], "brennwald_duene": [857, 446, 1243, 822]}
	return out


func _grid(out: Dictionary, sheet: int, rows: Array, ids: Array) -> void:
	out[sheet] = {}
	for i in ids.size():
		if ids[i] != "":
			var c := i % 3
			out[sheet][ids[i]] = [[5, 346, 688][c], rows[i / 3 * 2], [336, 678, 1020][c], rows[i / 3 * 2 + 1]]


## Copies the column left of the badge over it, row by row.
func _cover(img: Image, r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			img.set_pixel(x, y, img.get_pixel(r.position.x - 3 - (x - r.position.x) % 6, y))


## A thin line under the tyres is the drawing's ground, not the car: the lowest rows that stand alone go.
func _no_floor(img: Image) -> void:
	var w := img.get_width()
	for y in range(img.get_height() - 1, img.get_height() - 26, -1):
		var ends := [w, 0]
		for x in w:
			if not _glass(img.get_pixel(x, y)):
				ends = [mini(ends[0], x), maxi(ends[1], x)]
		var count := 0
		for x in range(ends[0], ends[1] + 1):
			count += 0 if _glass(img.get_pixel(x, y)) else 1
		if ends[1] > ends[0] and count > (ends[1] - ends[0]) * 0.93 and count > w * 0.7:
			for x in w:
				img.set_pixel(x, y, Color(1, 0, 1))


## Tyres, shadows and glass came out greenish or purple: they are nobody's paint.
func _neutral(img: Image) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.h > 0.23 and c.h < 0.62 and c.v < 0.23:
				img.set_pixel(x, y, Color(c.v * 0.5, c.v * 0.55, c.v * 0.75))
			elif c.h >= 0.44 and c.h < 0.53 and c.s > 0.4 and c.v < 0.6:  # the paint in a teal shadow
				img.set_pixel(x, y, Color(0, c.v, 0))
			elif not _glass(c) and c.h > 0.68 and c.h < 0.95 and c.s > 0.2 and c.v < 0.5:
				img.set_pixel(x, y, Color(c.v * 0.42, c.v * 0.6, c.v * 0.85))


func _whole(img: Image) -> Rect2i:
	var cols := PackedInt32Array()
	var rows := PackedInt32Array()
	cols.resize(img.get_width())
	rows.resize(img.get_height())
	for y in img.get_height():
		for x in img.get_width():
			if not _glass(img.get_pixel(x, y)):
				cols[x] += 1
				rows[y] += 1
	var a := Vector2i(0, 0)
	var b := Vector2i(img.get_width() - 1, img.get_height() - 1)
	while a.x < b.x and cols[a.x] < 4: a.x += 1
	while b.x > a.x and cols[b.x] < 4: b.x -= 1
	while a.y < b.y and rows[a.y] < 4: a.y += 1
	while b.y > a.y and rows[b.y] < 4: b.y -= 1
	return Rect2i(a, b - a + Vector2i.ONE)
