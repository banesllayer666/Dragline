extends SceneTree
## Draws pixel art for car models that have no generated picture yet, in the same layers as tools/import_art.gd
## (paint zones in key colours, then sliced). A generated picture imported later simply replaces it.
##   godot --headless --path . -s tools/draw_cars.gd [-- --preview <folder>]

const W := 124
const H := 46
const OFF := Vector2(6, 5)
const OUT := Color("141018")
const BODY := Color(1, 0, 1)
const STRIPE := Color(0, 1, 1)
const ROOF := Color(1, 1, 0)
const GLASS := Color("9cd3f0")
const GLINT := Color("ffffff")
const TYRE := Color("1e1e22")
const RIM := Color("b8b8c0")
const CHROME := Color("b8b8c0")
const DARK := Color("3a3a44")
const LIGHT := Color("fff3c0")
const RED := Color("c8282d")
const AMBER := Color("ff9a3c")

## Points in car pixels (front on the right, y down). "lines" are dark panel gaps, "bits" [rect, colour].
const CARS := {
	"vortek_hauler": {
		"body": [[1, 15], [50, 15], [52, 14], [78, 14], [104, 16], [108, 18], [109, 29], [1, 29]],
		"roof": [[51, 14], [53, 4], [56, 2], [70, 2], [73, 4], [80, 14]],
		"glass": [[[56, 5], [69, 5], [75, 13], [56, 13]]],
		"stripe": [3, 21, 105, 3],
		"wheels": [[24, 29, 9], [87, 29, 9]],
		"lines": [[[51, 15], [51, 28]], [[77, 15], [77, 28]], [[3, 18], [49, 18]], [[65, 5], [65, 13]]],
		"bits": [[[106, 19, 3, 4], LIGHT], [[1, 18, 2, 6], RED], [[104, 26, 7, 3], CHROME], [[-1, 26, 6, 3], CHROME], [[71, 18, 4, 1], DARK],
			[[106, 24, 3, 1], AMBER]],
	},
	"brennwald_kurz": {
		"body": [[3, 14], [5, 12], [64, 13], [88, 16], [92, 19], [93, 29], [3, 29]],
		"roof": [[4, 13], [12, 3], [15, 2], [50, 2], [53, 3], [66, 14]],
		"glass": [[[9, 12], [15, 5], [28, 5], [28, 12]], [[31, 5], [49, 5], [59, 12], [31, 12]]],
		"stripe": [5, 22, 86, 2],
		"wheels": [[19, 29, 8], [75, 29, 8]],
		"lines": [[[30, 13], [30, 28]], [[61, 14], [61, 28]], [[5, 18], [90, 18]]],
		"bits": [[[89, 19, 3, 4], LIGHT], [[3, 15, 2, 6], RED], [[87, 25, 8, 4], DARK], [[1, 25, 7, 4], DARK], [[33, 16, 4, 1], DARK], [[89, 23, 3, 1], AMBER],
			[[7, 1, 8, 2], DARK]],
	},
	"kanzai_shiro": {
		"body": [[2, 15], [4, 13], [24, 12], [66, 14], [88, 16], [101, 20], [105, 24], [105, 29], [2, 29]],
		"roof": [[18, 13], [34, 5], [42, 3], [52, 3], [58, 5], [73, 15]],
		"glass": [[[27, 12], [37, 6], [44, 5], [44, 12]], [[47, 5], [52, 5], [56, 7], [66, 13], [47, 12]]],
		"stripe": [4, 24, 100, 2],
		"wheels": [[22, 29, 9], [84, 29, 9]],
		"lines": [[[45, 13], [45, 28]], [[68, 15], [68, 28]], [[6, 18], [66, 18]]],
		"bits": [[[94, 19, 6, 2], LIGHT], [[2, 16, 4, 3], RED], [[99, 26, 7, 2], DARK], [[47, 16, 4, 1], DARK],
			[[101, 23, 3, 1], AMBER]],
	},
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var preview := args[args.find("--preview") + 1] if args.has("--preview") else ""
	for id in CARS:
		var img := draw(CARS[id])
		if preview != "":
			var big := img.duplicate() as Image
			big.resize(W * 8, H * 8, Image.INTERPOLATE_NEAREST)
			big.save_png(preview.path_join(id + ".png"))
			continue
		var layers := PixelPipeline.crop_layers(PixelPipeline.slice_layers(img))
		var dir := "res://art/cars/" + String(id)
		DirAccess.make_dir_recursive_absolute(dir)
		for name in layers:
			layers[name].save_png(dir.path_join(name + ".png"))
	print("draw_cars: %d cars" % CARS.size())
	quit()


static func draw(c: Dictionary) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	_fill(img, c.roof, ROOF)
	_fill(img, c.body, BODY)
	_shade(img)
	for g in c.glass:
		_fill(img, g, GLASS)
		_glint(img, g)
	var s: Array = c.stripe
	for x in range(s[0], s[2]):
		for dy in s[3]:
			var p := Vector2i(OFF) + Vector2i(x, s[1] + dy)
			if PixelPipeline.key_zone(img.get_pixelv(p)) == "body":
				img.set_pixelv(p, STRIPE if dy < s[3] - 1 else STRIPE.darkened(0.25))
	for l in c.lines:
		_line(img, l[0], l[1])
	for b in c.bits:
		img.fill_rect(Rect2i(Vector2i(OFF) + Vector2i(b[0][0], b[0][1]), Vector2i(b[0][2], b[0][3])), b[1])
	for w in c.wheels:
		_disc(img, w, w[2] + 2.2, OUT, true)  # the arch
	_outline(img)
	for w in c.wheels:
		_disc(img, w, w[2] + 0.4, TYRE, false)
		_disc(img, w, w[2] * 0.55, RIM, false)
		_disc(img, w, w[2] * 0.3, Color("8a8f9e"), false)
		_disc(img, w, 1.2, DARK, false)
	return img


static func _fill(img: Image, pts: Array, col: Color) -> void:
	var poly := PackedVector2Array()
	for p in pts:
		poly.append(Vector2(p[0], p[1]) + OFF)
	for y in H:
		for x in W:
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), poly):
				img.set_pixel(x, y, col)


## Light on the upper edge, shade low on the body: same hue, so it still takes the player's paint.
static func _shade(img: Image) -> void:
	for x in W:
		var top := {"body": -1, "roof": -1}
		for y in H:
			var z := PixelPipeline.key_zone(img.get_pixel(x, y))
			if z == "":
				continue
			if top.get(z, -1) < 0:
				top[z] = y
			var c: Color = BODY if z == "body" else ROOF
			if y - top[z] < (2 if z == "body" else 1):
				img.set_pixel(x, y, Color.from_hsv(c.h, 0.6, 1.0))
			elif z == "body" and y > OFF.y + 24:
				img.set_pixel(x, y, Color.from_hsv(c.h, 1.0, 0.62))
			elif z == "body" and y > OFF.y + 18:
				img.set_pixel(x, y, Color.from_hsv(c.h, 1.0, 0.82))


static func _glint(img: Image, pts: Array) -> void:
	var x0 := 999.0
	var y1 := 0.0
	for p in pts:
		x0 = minf(x0, p[0])
		y1 = maxf(y1, p[1])
	for i in 6:
		for k in 2:
			var p := Vector2i(OFF + Vector2(x0 + 6 + i + k, y1 - 1 - i))
			if img.get_pixelv(p).is_equal_approx(GLASS):
				img.set_pixelv(p, GLINT)


static func _line(img: Image, a: Array, b: Array) -> void:
	for x in range(a[0], b[0] + 1):
		for y in range(a[1], b[1] + 1):
			var p := Vector2i(OFF) + Vector2i(x, y)
			var c := img.get_pixelv(p)
			if c.a > 0.5 and c != OUT:
				img.set_pixelv(p, c.darkened(0.45) if PixelPipeline.key_zone(c) != "" and a[0] != b[0] else OUT)


static func _disc(img: Image, w: Array, r: float, col: Color, only_on_car: bool) -> void:
	var c := Vector2(w[0], w[1]) + OFF
	for y in H:
		for x in W:
			if Vector2(x + 0.5, y + 0.5).distance_to(c) <= r and (not only_on_car or img.get_pixel(x, y).a > 0.5):
				img.set_pixel(x, y, col)


static func _outline(img: Image) -> void:
	var src := img.duplicate() as Image
	for y in H:
		for x in W:
			if src.get_pixel(x, y).a > 0.5:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var p: Vector2i = Vector2i(x, y) + d
				if p.x >= 0 and p.y >= 0 and p.x < W and p.y < H and src.get_pixelv(p).a > 0.5:
					img.set_pixel(x, y, OUT)
					break
