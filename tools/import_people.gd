extends SceneTree
## Cuts the sheets of people (art_src/people, 4 × 2 on magenta): standing figures into art/people/<who>.png and the new
## rivals' faces into art/drivers/<who>.png. The player's figures keep their green suit and blue helmet: People paints them.
##   godot --headless --path . -s tools/import_people.gd

const BODY_H := 118
const FACE_H := 56
const BODIES := {
	"bodies_harlan": ["rookie", "wildcard", "champ", "sharp", "regular", "hothead", "veteran", "pro"],
	"bodies_sundown": ["rex_calder", "mina_kowalski", "cal_ortega", "jolene_pratt", "dusty_rhoades", "ivy_santos", "hector_vail", "sid_barlow"],
	"bodies_minato": ["kenji_mori", "daisuke_ota", "yuki_nagano", "taro_ishida", "aya_fujita", "rina_kato", "mei_tanabe", "sho_hayama"],
	"bodies_alpenfeld": ["lukas_brenner", "elise_moreau", "jonas_keller", "viktor_hale", "greta_vogt", "sven_aalto", "anke_weiss", "matteo_ricci"],
	"bodies_puerto": ["nico_salazar", "paloma_reyes", "tiago_marques", "luz_herrera", "eddy_duarte", "carmen_vidal", "rafa_montoya", "dona_estrella"],
	"bodies_karsk": ["pavel_orlov", "inga_halvorsen", "dmitri_kask", "sanna_virtanen", "bogdan_zima", "yelena_moroz", "aksel_thorne", "ruslan_karelin"],
	"bodies_under": ["moth", "sal_crane", "deacon", "needle", "mister_night", "seller", "welder", "bouncer"],
	"crowd1": ["crowd_1", "crowd_2", "crowd_3", "crowd_4", "crowd_5", "crowd_6", "crowd_7", "crowd_8"],
	"crowd2": ["crowd_9", "crowd_10", "crowd_11", "crowd_12", "crowd_13", "crowd_14", "crowd_15", "crowd_16"],
	"you_bodies": ["you_1", "you_2", "you_3", "you_4", "you_5", "you_6", "you_7", "you_8"],
}
const FACES := {
	"faces_puerto": "bodies_puerto", "faces_karsk": "bodies_karsk", "faces_under": "bodies_under", "you_faces": "you_bodies",
}


func _initialize() -> void:
	var bad := 0
	DirAccess.make_dir_recursive_absolute("res://art/people")
	for sheet in BODIES:
		bad += _cut(sheet, BODIES[sheet], "res://art/people/%s.png", BODY_H)
	for sheet in FACES:
		bad += _cut(sheet, BODIES[FACES[sheet]], "res://art/drivers/%s.png", FACE_H)
	print("import_people: %d failures" % bad)
	quit(1 if bad > 0 else 0)


static func _key(c: Color) -> bool:
	return c.h > 0.78 and c.h < 0.9 and ((c.v > 0.55 and c.s > 0.7) or (c.s > 0.9 and c.v > 0.2))


func _cut(sheet: String, names: Array, to: String, tall: int) -> int:
	var path := "res://art_src/people/%s.png" % sheet
	if not FileAccess.file_exists(path):
		print("  no ", sheet)
		return 0
	var img := Image.load_from_file(path)
	img.convert(Image.FORMAT_RGBA8)
	var boxes := _boxes(img)
	if boxes.size() != 8:
		printerr("  %s: %d figures" % [sheet, boxes.size()])
		return 1
	# One scale for a whole sheet, so tall people stay tall.
	var heights: Array = boxes.map(func(b): return b.size.y)
	heights.sort()
	var pitch: float = float(heights[-2]) / tall
	var bad := 0
	for i in 8:
		bad += int(_shrink(img, boxes[i], pitch).save_png(to % names[i]) != OK)
	print("  %-18s pitch %.2f" % [sheet, pitch])
	return bad


## The eight figures, row by row: each the biggest blob whose middle is in its cell.
func _boxes(img: Image) -> Array:
	const S := 4
	var w := img.get_width() / S
	var h := img.get_height() / S
	var seen := PackedByteArray()
	seen.resize(w * h)
	var found := []
	for sy in h:
		for sx in w:
			if seen[sy * w + sx] or _key(img.get_pixel(sx * S + 1, sy * S + 1)):
				continue
			var stack := [Vector2i(sx, sy)]
			seen[sy * w + sx] = 1
			var r := Rect2i(sx, sy, 1, 1)
			var n := 0
			while not stack.is_empty():
				var q: Vector2i = stack.pop_back()
				n += 1
				r = r.merge(Rect2i(q, Vector2i.ONE))
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var p := q + Vector2i(dx, dy)
						if p.x >= 0 and p.y >= 0 and p.x < w and p.y < h and not seen[p.y * w + p.x] and not _key(img.get_pixel(p.x * S + 1, p.y * S + 1)):
							seen[p.y * w + p.x] = 1
							stack.append(p)
			found.append({"n": n, "r": Rect2i(r.position * S - Vector2i(2, 2), r.size * S + Vector2i(4, 4)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))})
	var out := []
	for cell in 8:
		var box := Rect2(Vector2(cell % 4, cell / 4) * Vector2(img.get_width() / 4.0, img.get_height() / 2.0), Vector2(img.get_width() / 4.0, img.get_height() / 2.0))
		var best := {"n": 100}
		for f in found:
			if box.has_point(Rect2(f.r).get_center()) and f.n > best.n:
				best = f
		if best.has("r"):
			out.append(best.r)
	return out


func _shrink(img: Image, box: Rect2i, pitch: float) -> Image:
	var size := Vector2i((Vector2(box.size) / pitch).ceil())
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	const N := 4
	for y in size.y:
		for x in size.x:
			var sum := Vector3.ZERO
			var hits := 0
			for j in N:
				for i in N:
					var p := Vector2i(Vector2(box.position) + Vector2(x + (i + 0.5) / N, y + (j + 0.5) / N) * pitch)
					if not box.has_point(p):
						continue
					var c := img.get_pixelv(p)
					if not _key(c):
						sum += Vector3(c.r, c.g, c.b)
						hits += 1
			if hits * 2 >= N * N:
				sum /= hits
				out.set_pixel(x, y, Color(sum.x, sum.y, sum.z))
	var used := out.get_used_rect()
	return out.get_region(used) if used.size.x > 0 else out
