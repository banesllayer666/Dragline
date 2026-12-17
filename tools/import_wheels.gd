extends SceneTree
## Cuts the sheets of rims (art_src/sheets/wheels1.png, wheels2.png: 4 × 2 on magenta, colourless metal) into
## art/wheels/<style>.png: one rim filling the picture, see-through between its spokes.
##   godot --headless --path . -s tools/import_wheels.gd

const SIZE := 72
const SHEETS := {"wheels1": ["five_spoke", "steel", "wire", "dish", "slot_mag", "off_road", "turbine", "drag_star"],
	"wheels2": ["mesh", "ten_spoke", "twin_five", "aero", "six_spoke", "deep_dish", "blade", "y_spoke"]}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://art/wheels")
	var bad := 0
	for sheet in SHEETS:
		var img := Image.load_from_file("res://art_src/sheets/%s.png" % sheet)
		img.convert(Image.FORMAT_RGBA8)
		var w := img.get_width() / 4
		var h := img.get_height() / 2
		for i in 8:
			var cx := (i % 4) * w + w / 2
			var top := _edge(img, cx, (i / 4) * h, 1)
			var bottom := _edge(img, cx, (i / 4 + 1) * h - 1, -1)
			var r := (bottom - top + 1) / 2.0
			bad += int(_rim(img, Vector2(cx, top + r), r).save_png("res://art/wheels/%s.png" % SHEETS[sheet][i]) != OK)
			print("%-10s centre %d,%d radius %.0f" % [SHEETS[sheet][i], cx, int(top + r), r])
	quit(1 if bad > 0 else 0)


static func _key(c: Color) -> bool:
	return c.s > 0.35 and c.h > 0.78 and c.h < 0.9


## The first row from "from" that has metal in the middle column.
func _edge(img: Image, x: int, from: int, way: int) -> int:
	var y := from
	while _key(img.get_pixel(x, y)):
		y += way
	return y


func _rim(img: Image, at: Vector2, r: float) -> Image:
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	const N := 5
	for y in SIZE:
		for x in SIZE:
			var sum := 0.0
			var hits := 0
			for j in N:
				for i in N:
					var p := Vector2(x + (i + 0.5) / N, y + (j + 0.5) / N) / SIZE * 2.0 - Vector2.ONE
					if p.length() > 1.0:
						continue
					var s := (at + p * r).clamp(Vector2.ZERO, Vector2(img.get_size()) - Vector2.ONE)
					var c := img.get_pixelv(Vector2i(s))
					if not _key(c):
						sum += c.get_luminance()
						hits += 1
			if hits > 0:
				var v := clampf((sum / hits - 0.5) * 1.12 + 0.54, 0.0, 1.0)
				out.set_pixel(x, y, Color(v, v, v, float(hits) / (N * N)))
	return out
