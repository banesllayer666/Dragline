extends SceneTree
## The game's icons: art_src/icons/app.png as icon.png (the window, the exe and the browser tab), and the sheets of small
## ones (icons1.png, icons2.png: 4 × 4 on magenta) as art/ui/icons/<name>.png.
##   godot --headless --path . -s tools/import_icons.gd

const SHEETS := {
	"icons1": ["trophy", "car", "piston", "wrench", "dial", "toolbox", "box", "clipboard", "helmet", "spray", "flag", "hands", "chart", "scroll", "sign", "monitor"],
	"icons2": ["sunrise", "sun", "sunset", "moon", "rain", "alarm", "lock", "envelope", "money", "key", "police", "coffee", "tag", "bottle", "tyre", "bolt"],
}
const PITCH := 4


func _initialize() -> void:
	var bad := 0
	DirAccess.make_dir_recursive_absolute("res://art/ui/icons")
	for sheet in SHEETS:
		var img := Image.load_from_file("res://art_src/icons/%s.png" % sheet)
		img.convert(Image.FORMAT_RGBA8)
		for i in 16:
			bad += int(_icon(img, Rect2i(i % 4 * 256, i / 4 * 256, 256, 256)).save_png("res://art/ui/icons/%s.png" % SHEETS[sheet][i]) != OK)
	var app := Image.load_from_file("res://art_src/icons/app.png")
	app.convert(Image.FORMAT_RGBA8)
	app.blit_rect(app, Rect2i(278, 596, 82, 46), Vector2i(196, 596))  # plain grille: no badge of any maker
	var big := app.duplicate() as Image
	big.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	big.save_png("res://web/icon-512.png")
	app.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	bad += int(app.save_png("res://icon.png") != OK)
	print("import_icons: %d failures" % bad)
	quit(1 if bad > 0 else 0)


static func _key(c: Color) -> bool:
	return c.h > 0.78 and c.h < 0.9 and c.s > 0.7 and c.v > 0.4


func _icon(img: Image, cell: Rect2i) -> Image:
	var out := Image.create(cell.size.x / PITCH, cell.size.y / PITCH, false, Image.FORMAT_RGBA8)
	for y in out.get_height():
		for x in out.get_width():
			var sum := Vector3.ZERO
			var hits := 0
			for j in PITCH:
				for i in PITCH:
					var c := img.get_pixel(cell.position.x + x * PITCH + i, cell.position.y + y * PITCH + j)
					if not _key(c):
						sum += Vector3(c.r, c.g, c.b)
						hits += 1
			if hits * 2 > PITCH * PITCH:
				sum /= hits
				var c := Color(sum.x, sum.y, sum.z)
				if c.h > 0.76 and c.h < 0.95 and c.s > 0.2:  # a rim of the background left on it
					continue
				out.set_pixel(x, y, Color(sum.x, sum.y, sum.z))
	return out.get_region(out.get_used_rect())
