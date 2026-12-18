extends RefCounted
## Wheels on every car (see tools/preview.gd): per car the bare picture with the wheel anchors ringed in magenta,
## then the car as the garage and the race draw it (stock wheels, an aftermarket rim, turning fast).
##   powershell -NoProfile -File tools/preview.ps1 wheels <folder> [model ...]
##   powershell -NoProfile -File tools/preview.ps1 wheels <folder> fit <tyre part|-> <wheel part|-> <model ...>
##     (per model <model>_fit.png: as it came, with the parts on, turning, and its list picture with them)
## Without models: every car on contact sheets (sheet_1.png ...); with models: one close-up each (<model>.png).

const ASIDE := ["deep_dish", "drag_star"]


func run(p: Object, folder: String, models: PackedStringArray) -> void:
	if models.size() == 1 and models[0] == "thumbs":
		thumbs(folder)
		return
	if models.size() == 1 and models[0] == "audit":
		audit()
		return
	if models.size() == 1 and models[0] == "lists":
		await lists(p, folder)
		return
	if models.size() > 3 and models[0] == "fit":
		await fit(p, folder, models[1], models[2], models.slice(3))
		return
	if models.size() > 3 and models[0] == "close":
		close(p, folder, models[1], models[2], models.slice(3))
		return
	if models.size() > 1 and models[0] == "screens":
		await screens(p, folder, models[1], models[2] if models.size() > 2 else "")
		return
	DirAccess.make_dir_recursive_absolute(folder)
	if models.is_empty():
		var ids: Array = []
		for m in CarCatalog.all():
			ids.append(m.id)
		ids.sort()
		var per := 8
		for s in ceili(ids.size() / float(per)):
			_sheet(p, folder.path_join("sheet_%d.png" % (s + 1)), ids.slice(s * per, (s + 1) * per), 1.0)
		return
	for m in models:
		_sheet(p, folder.path_join(m + ".png"), [m], 1.9)


## Rows of cars: bare art with anchors, stock wheels, an aftermarket rim, spinning.
func _sheet(p: Object, path: String, ids: Array, k: float) -> void:
	var cv = p.Canvas.new()
	var cell := Vector2(150, 62) * k
	var rows := ids.size() if ids.size() > 1 else 4
	var size: Vector2i = Vector2i(int(cell.x * (4 if ids.size() > 1 else 1)) + 4, int(cell.y * rows) + 4) * p.Canvas.Z
	cv.img = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	cv.img.fill(Color("6a7a6a"))
	cv.clip = Rect2i(Vector2i.ZERO, size)
	for r in ids.size():
		var id: String = ids[r]
		for c in 4:
			var cellpos := Vector2(c, r) * cell if ids.size() > 1 else Vector2(0, c) * cell
			var v = p._on_canvas("res://src/race/car_view.gd", cv)
			v.model_id = id
			v.livery = Livery.factory(r + 3, id)
			if c == 0:
				v.bare = true
				v.set("keep_art_wheels", true)  # the art's own wheels, to check the rings against
			elif c == 2:
				v.livery.wheel_style = ASIDE[r % 2]
				v.livery.rim_color = "e0b020"
			elif c == 3:
				v.turn_rate = 80.0
				v.wheel_angle = 0.7
			cv.scale = k
			cv.at = cellpos + Vector2(cell.x - 6 * k, cell.y - 6 * k)
			v._draw()
			if c == 0:
				var rect: Rect2 = v.sprite_rect()
				for wh in v.sprite_wheels():
					_ring(cv, Vector2(wh.x, wh.y), wh.z)
				cv.d_string(PixelSkin.font("strong"), rect.position + Vector2(0, -2), id, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color.WHITE)
	cv.scale = 1.0
	cv.at = Vector2.ZERO
	cv.save(path)


func _ring(cv, c: Vector2, r: float) -> void:
	for i in 64:
		var a := TAU * i / 64.0
		var q: Vector2 = cv.to_px(c + Vector2.from_angle(a) * r)
		cv.put(int(q.x), int(q.y), Color.MAGENTA)
	var m: Vector2 = cv.to_px(c)
	cv.put(int(m.x), int(m.y), Color.MAGENTA)


## Close-ups of the wheels, one row per model: the bare art round each wheel, the car as it came, then with the tyre
## and wheel parts on (strip drawing), then its list picture with them, ten screen pixels to an art pixel.
##   powershell -NoProfile -File tools/preview.ps1 wheels <folder> close <tyre part|-> <wheel part|-> <model ...>
## (writes <folder>/close_<tyre>.png, and lists_<tyre>.png: the list pictures whole, as it came and with the parts)
func close(p: Object, folder: String, tyre: String, wheel: String, models: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	tyre = "" if tyre == "-" else tyre
	wheel = "" if wheel == "-" else wheel
	const K := 9
	var crops: Array = []
	var cell := Vector2i(0, 0)
	for id in models:
		var row: Array = []
		var a := ArtLibrary.car_anchors(id)
		var found: Array = a.get("wheels", [])
		for kind in 4:
			var full: Image
			var z := 1
			if kind == 3:
				full = CarThumb.image(id, Livery.factory(3, id), true, tyre, wheel)
			elif kind == 0:
				full = CarThumb.image(id, Livery.factory(3, id), false)
			else:
				var size := Vector2i(ArtLibrary.car_layers(id).detail.get_size())
				var cv = p.Canvas.new()
				cv.img = Image.create(size.x * p.Canvas.Z, size.y * p.Canvas.Z, false, Image.FORMAT_RGBA8)
				cv.img.fill(Color(0, 0, 0, 0))
				cv.clip = Rect2i(Vector2i.ZERO, cv.img.get_size())
				var v = p._on_canvas("res://src/race/car_view.gd", cv)
				v.model_id = id
				v.livery = Livery.factory(3, id)
				if kind == 2:
					v.tyre_part = tyre
					v.set("wheel_part", wheel)
				cv.at = Vector2(size)
				v._draw()
				full = cv.img
				z = p.Canvas.Z
			for wh in found:
				var r := int(ceil(wh.z)) + 5
				var box := Rect2i(Vector2i(int(wh.x) - r, int(wh.y) - r) * z, Vector2i(r * 2, r * 2) * z).intersection(Rect2i(Vector2i.ZERO, full.get_size()))
				var crop := full.get_region(box)
				crop.resize(crop.get_width() * K / z, crop.get_height() * K / z, Image.INTERPOLATE_NEAREST)
				row.append(crop)
				cell = cell.max(crop.get_size())
		crops.append(row)
	var out := Image.create((cell.x + 6) * 8, (cell.y + 6) * crops.size(), false, Image.FORMAT_RGBA8)
	out.fill(Color("6a7a6a"))
	for j in crops.size():
		for i in crops[j].size():
			var c: Image = crops[j][i]
			out.blend_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), Vector2i(i * (cell.x + 6), j * (cell.y + 6)))
	var path := folder.path_join("close_%s.png" % (tyre if tyre != "" else "stock"))
	out.save_png(path)
	print("preview: ", path)
	# The list pictures whole, as lists show them (three screen pixels to a picture pixel): as it came, with the parts.
	var pics: Array = []
	for id in models:
		for fitted in [false, true]:
			var img := CarThumb.image(id, Livery.factory(3, id), true, tyre if fitted else "", wheel if fitted else "")
			img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
			pics.append(img)
	var sheet := Image.create(2 * 150 * 3, ceili(pics.size() / 2.0) * 70 * 3, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("262b3a"))
	for i in pics.size():
		sheet.blend_rect(pics[i], Rect2i(Vector2i.ZERO, pics[i].get_size()), Vector2i(i % 2 * 450 + 6, i / 2 * 210 + 6))
	var lists := folder.path_join("lists_%s.png" % (tyre if tyre != "" else "stock"))
	sheet.save_png(lists)
	print("preview: ", lists)


## The places and pages where a car's wheels show, with `id` as the car you drive (and an aftermarket rim fitted).
##   powershell -NoProfile -File tools/preview.ps1 wheels <folder> screens <model> [rim]
func screens(p: Object, folder: String, id: String, rim := "") -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var s: Node = p.root.get_node("Session")
	DayEvents.enabled = false
	Settings.hints = false
	s.start_career("normal", 7)
	s.career.money = 90000
	s.build = CarBuild.brand_new(CarCatalog.get_model(id))
	s.livery = Livery.factory(5, id)
	if rim != "":
		s.livery.wheel_style = rim
		s.livery.rim_color = "e0b020"
	s.place = "garage"
	s.career.midnight = true
	var g: Control = load("res://src/garage/garage.tscn").instantiate()
	p.root.add_child(g)
	var tag := id + ("_" + rim if rim != "" else "")
	for place in ["garage", "meet"]:
		g.go_to(place)
		await p._shot(g, "%s/%s_place_%s.png" % [folder, tag, place])
	g.go_to("garage")
	for t in ["style", "car"]:
		g.close_window()
		g.open_window(t, "")
		await p._shot(g, "%s/%s_%s.png" % [folder, tag, t])
	g.queue_free()


## The car lists, whose pictures are CarThumb's: the sandbox's pick list and the market.
func lists(p: Object, folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var s: Node = p.root.get_node("Session")
	DayEvents.enabled = false
	Settings.hints = false
	s.enter_sandbox()
	var g: Control = load("res://src/garage/garage.tscn").instantiate()
	p.root.add_child(g)
	g.open_window("car", "pick")
	await p._shot(g, folder + "/lists_pick.png")
	for page in g.sections("car"):
		g.close_window()
		g.open_window("car", page)
		await p._shot(g, "%s/lists_car_%s.png" % [folder, page])
	g.queue_free()
	s.start_career("normal", 7)
	s.career.money = 90000
	g = load("res://src/garage/garage.tscn").instantiate()
	p.root.add_child(g)
	g.open_window("market", "")
	await p._shot(g, folder + "/lists_market.png")
	g.queue_free()


## Numbers for every car: picture size, wheels, how far each stands off the ground, and how many pixels of the
## picture's own tyre show round the drawn wheel ("left").
func audit() -> void:
	var ids: Array = []
	for m in CarCatalog.all():
		ids.append(m.id)
	ids.sort()
	for id in ids:
		var layers := ArtLibrary.car_layers(id)
		var img: Image = layers.detail.get_image()
		img.decompress() if img.is_compressed() else null
		img.convert(Image.FORMAT_RGBA8)
		var a := ArtLibrary.car_anchors(id)
		var line := "%-20s %3dx%-3d %s" % [id, img.get_width(), img.get_height(), "M" if CarAnchors.WHEELS.has(id) else "f"]
		for wh in a.wheels:
			line += "  (%5.1f %5.1f r%4.1f gap%4.1f left%3d)" % [wh.x, wh.y, wh.z, img.get_height() - wh.y - wh.z, _left(img, wh)]
		print(line)


static func _left(img: Image, wh: Vector3) -> int:
	var n := 0
	for y in range(int(wh.y - wh.z - 4), img.get_height()):
		for x in range(int(wh.x - wh.z - 5), int(wh.x + wh.z + 6)):
			if x < 0 or y < 0 or x >= img.get_width():
				continue
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(wh.x, wh.y))
			if d <= wh.z + 0.8 or d > wh.z + 4.0 or y < wh.y:
				continue
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and c.s < 0.18 and c.v < 0.8:
				n += 1
	return n


## Every car's list picture (CarThumb) in its factory look, three pixels to a picture pixel, as lists show them.
func thumbs(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var ids: Array = []
	for m in CarCatalog.all():
		ids.append(m.id)
	ids.sort()
	var cell := Vector2i(146, 70)
	var cols := 6
	var k := 3
	var out := Image.create(cell.x * cols * k, cell.y * ceili(ids.size() / float(cols)) * k, false, Image.FORMAT_RGBA8)
	out.fill(Color("262b3a"))
	for i in ids.size():
		var img := CarThumb.image(ids[i], CarThumb.factory_paint(ids[i]))
		img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
		var at := Vector2i(i % cols * cell.x, i / cols * cell.y) * k + Vector2i(cell.x * k - img.get_width(), cell.y * k - img.get_height()) / 2
		out.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)
	out.save_png(folder.path_join("thumbs.png"))
	print("preview: ", folder.path_join("thumbs.png"))


## A car as it came, then with tyre and wheel parts fitted ("-" = none): standing, turning, and as lists show it.
func fit(p: Object, folder: String, tyre: String, wheel: String, models: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	tyre = "" if tyre == "-" else tyre
	wheel = "" if wheel == "-" else wheel
	var k := 1.9
	for id in models:
		var cv = p.Canvas.new()
		var cell := Vector2(150, 62) * k
		var size: Vector2i = Vector2i(int(cell.x) + 4, int(cell.y * 4) + 4) * p.Canvas.Z
		cv.img = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		cv.img.fill(Color("6a7a6a"))
		cv.clip = Rect2i(Vector2i.ZERO, size)
		for row in 3:
			var v = p._on_canvas("res://src/race/car_view.gd", cv)
			v.model_id = id
			v.livery = Livery.factory(3, id)
			if row > 0:
				v.tyre_part = tyre
				v.set("wheel_part", wheel)
			if row == 2:
				v.turn_rate = 80.0
				v.wheel_angle = 0.7
			cv.scale = k
			cv.at = Vector2(0, row) * cell + Vector2(cell.x - 6 * k, cell.y - 6 * k)
			v._draw()
			if row == 0:
				cv.d_string(PixelSkin.font("strong"), v.sprite_rect().position + Vector2(0, -2), "%s: as it came / %s + %s" % [id, tyre, wheel], HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color.WHITE)
		cv.scale = 1.0
		cv.at = Vector2.ZERO
		var make: Callable = CarThumb.image  # called by hand, so the tool runs against older copies too
		var img: Image = make.callv([id, Livery.factory(3, id), true, tyre, wheel] if make.get_argument_count() > 3 else [id, Livery.factory(3, id)])
		var z := int(k * p.Canvas.Z)
		img.resize(img.get_width() * z, img.get_height() * z, Image.INTERPOLATE_NEAREST)
		cv.img.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(int((cell.x - 6 * k) * p.Canvas.Z) - img.get_width(), int((cell.y * 4 - 6 * k) * p.Canvas.Z) - img.get_height()))
		cv.save(folder.path_join(id + "_fit.png"))
