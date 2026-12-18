extends RefCounted
## Draws the game's screens on an image (see tools/preview.gd).

var tree: SceneTree
var root: Window


func run(p_tree: SceneTree, a: PackedStringArray) -> void:
	tree = p_tree
	root = p_tree.root
	var cv := Canvas.new()
	match a[0]:
		"race":
			_race(cv, a[1], a[2], a[3], int(a[5]) if a.size() > 5 else 2)
			cv.save(a[4])
		"seat":
			_seat(cv, a[1], a[2], float(a[3]))
			cv.save(a[4])
		"garage":
			if a.size() > 3:
				root.get_node("Session").start_career("normal", 5, a[3] if a[3] != "career" else "")  # or one of the starters
				root.get_node("Session").career.money = 60000
			else:
				root.get_node("Session").enter_sandbox()
			var g: Control = load("res://src/garage/garage.tscn").instantiate()
			root.add_child(g)
			await tree.process_frame
			g.select_tab(a[1])
			for i in 4:
				await tree.process_frame
			_controls(cv, g)
			cv.save(a[2])
		"all":
			await load("res://tools/preview_all.gd").new().run(self, a[1], a.size() > 2)
		"setup":
			await load("res://tools/preview_setup.gd").new().run(self, a[1], a.size() > 2)
		"book":
			await load("res://tools/preview_book.gd").new().run(self, a[1], a.size() > 2)
		"nights":
			await load("res://tools/preview_nights.gd").new().run(self, a[1], a[2] if a.size() > 2 else "")
		"road":
			await load("res://tools/preview_road.gd").new().run(self, a[1], a[2] if a.size() > 2 else "")
		"today":
			await load("res://tools/preview_today.gd").new().run(self, a[1], a.size() > 2)
		"list":
			await load("res://tools/preview_list.gd").new().run(self, a[1], a[2] if a.size() > 2 else "")
		"land":
			await load("res://tools/preview_land.gd").new().run(self, a[1], a.size() > 2)
		"mishaps":
			await load("res://tools/preview_mishaps.gd").new().run(self, a[1], a.size() > 2)
		"wheels":
			await load("res://tools/preview_wheels.gd").new().run(self, a[1], a.slice(2))
		"car3d":
			await load("res://tools/preview_car3d.gd").new().run(self, a[1], a.slice(2))
		"wins":
			await load("res://tools/preview_wins.gd").new().run(self, a[1], a.size() > 2)
		"title":
			var t: Control = load("res://src/menu/title.tscn").instantiate()
			root.add_child(t)
			for i in 4:
				await tree.process_frame
			_controls(cv, t)
			cv.save(a[1])


func _shot(node: Control, path: String) -> void:
	for i in 24:  # past the fades and drops
		await tree.process_frame
	var cv := Canvas.new()
	_controls(cv, node)
	cv.save(path)


## The view script with every draw_* call sent to `cv`.
func _on_canvas(path: String, cv: Canvas) -> Object:
	var src := FileAccess.get_file_as_string(path)
	var re := RegEx.new()
	re.compile("(?m)^class_name .*$")
	src = re.sub(src, "", true)
	re.compile("\\b_canvas\\.draw_")
	src = re.sub(src, "draw_", true)
	re.compile("(?<![\\w.])draw_(rect|texture_rect|texture|circle|string_outline|string|polyline|line|arc|colored_polygon|set_transform)\\(")
	src = re.sub(src, "cv.d_$1(", true)
	re.compile("(?m)^(extends .*)$")
	src = re.sub(src, "$1\nvar cv", false)
	if path.ends_with("graph_view.gd") or path.ends_with("meter.gd") or path.ends_with("car_stage.gd"):
		src = src.replace("extends Control", "extends Control")
	var s := GDScript.new()
	s.source_code = src
	if s.reload() != OK:
		push_error("can't preview " + path)
	var o: Object = s.new()
	o.cv = cv
	return o


func _race(cv: Canvas, venue: String, mine: String, rival: String, lanes: int) -> void:
	var spacing := 0.0 if lanes <= 1 else (40.0 if lanes == 2 else maxf(24.0, 120.0 / lanes))
	var cam := Vector2(80.0, 135.0)
	var tv := _on_canvas("res://src/race/track_view.gd", cv)
	tv.venue_id = venue
	tv.set_lanes(lanes, spacing)
	var bd := _on_canvas("res://src/race/backdrop_view.gd", cv)
	bd.venue_id = venue
	bd.ground_y = tv.top_y() - 40.0 - cam.y + 135.0
	bd._draw_backdrop()
	cv.at = Vector2(240, 135) - cam
	tv._draw()
	for i in range(lanes - 1, -1, -1):
		var v := _on_canvas("res://src/race/car_view.gd", cv)
		v.model_id = mine if i == 0 else rival
		v.livery = Livery.new() if i == 0 else Livery.random_for(40 + i)
		v.label = "" if i == 0 else "Rival"
		cv.scale = 1.0 if lanes <= 2 else 0.5
		cv.at = Vector2(240, 135) - cam + Vector2(-4, 214.0 - i * spacing)
		v._draw()
	cv.scale = 1.0
	cv.at = Vector2.ZERO
	var run := DragRun.new(CarBuild.stock(CarCatalog.get_model(mine)).to_spec(), ChristmasTree.TreeType.PRO, 1)
	var hud := _on_canvas("res://src/race/hud.gd", cv)
	hud.run = run
	run.car.engine_rpm = 5200.0
	if lanes == 1:  # alone: the slip after a pass
		var ai := AiDriver.new(AiProfile.get_profile("champ"), 5)
		while run.phase != DragRun.Phase.FINISHED:
			run.step(ai.input_for(run), 1.0 / 120.0)
		var real := TimeslipPanel.new()
		real.show_slip(run)
		var slip := _on_canvas("res://src/race/timeslip_panel.gd", cv)
		slip._lines = real.lines()
		slip._draw()
		hud.slip_out = true
	hud._draw()


## Views that draw themselves, and what has to be copied onto their stand-in.
const DRAWN := ["CarView", "DriverView", "TitleLogo", "Meter", "GraphView", "CarStage", "TitleFx", "PlaceFrame", "MeetGround"]
const COPIED := ["tyre_part", "mirrored", "wheel_angle", "people", "place", "venue_id", "shadows", "bays", "model_id", "livery", "look", "driver_id", "label", "share", "inner", "colour", "_series", "_markers", "_bands", "x_unit", "pitch", "_t"]


## The driver's seat: venue, model, metres from the start, picture.
func _seat(cv: Canvas, venue: String, model: String, front: float) -> void:
	var v := _on_canvas("res://src/race/cockpit_view.gd", cv)
	v.model_id = model
	v.livery = CarThumb.factory_paint(model)
	v.venue_id = venue
	var run := DragRun.new(CarBuild.stock(CarCatalog.get_model(model)).to_spec(), ChristmasTree.TreeType.PRO, 1)
	run.car.engine_rpm = 5200.0
	run.finish_m = Timeslip.EIGHTH_M
	v.run = run
	v.front_m = front
	v.speed_mps = 2.0 + front * 0.3
	v.lit = ["stage", "amber2"] as Array[String]
	v.others = [{"run": null, "front": front + 9.0 if front > 0.0 else front, "colour": Color("2d6ac8"), "side": 1.0, "model": "kanzai_raijin"}] as Array[Dictionary]
	for i in 60:
		v.advance(1.0 / 60.0)
	v._draw()


func _controls(cv: Canvas, node: Node) -> void:
	for c in node.get_children():
		if c is CanvasItem and not c.visible or c.is_queued_for_deletion():
			continue
		if c is Control:
			_control(cv, c)
		var script: Script = c.get_script()
		if script != null and DRAWN.has(str(script.get_global_name())):
			var v := _on_canvas(script.resource_path, cv)
			for p in COPIED:
				if p in c and p in v:
					v.set(p, c.get(p))
			if c is Control:
				v.size = c.size
			cv.at = c.global_position
			cv.scale = absf(c.scale.x)
			cv.mirror = signf(c.scale.x)
			cv.tint = c.modulate
			v._draw()
			cv.tint = Color.WHITE
			cv.mirror = 1.0
			cv.scale = 1.0
			cv.at = Vector2.ZERO
		if c is Sprite2D and c.texture != null:
			var s: Vector2 = c.texture.get_size() * c.scale.abs()
			cv.d_texture_rect(c.texture, Rect2(c.global_position + c.offset * c.scale.abs() - (s / 2.0 if c.centered else Vector2.ZERO), Vector2(-s.x if c.flip_h else s.x, s.y)), false, c.modulate)
		if c is ScrollContainer:
			var old := cv.clip
			cv.clip = cv.clip.intersection(Canvas.px(c.get_global_rect()))
			_controls(cv, c)
			cv.clip = old
		else:
			_controls(cv, c)


func _text(cv: Canvas, c: Control, r: Rect2, text: String, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var fs := c.get_theme_font_size("font_size")
	var font := c.get_theme_font("font")
	cv.d_string(font, Vector2(r.position.x, r.position.y + (r.size.y - font.get_height(fs)) / 2.0 + font.get_ascent(fs)), text, align, r.size.x, fs, color)


func _control(cv: Canvas, c: Control) -> void:
	var r := c.get_global_rect()
	if c is ColorRect:
		cv.d_rect(r, c.color)
	elif c is TextureRect and c.texture != null:
		if c.stretch_mode == TextureRect.STRETCH_KEEP_CENTERED:
			cv.d_texture(c.texture, (r.position + (r.size - c.texture.get_size()) / 2.0).floor(), c.modulate)
		elif c.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
			var k := minf(r.size.x / c.texture.get_width(), r.size.y / c.texture.get_height())
			var s: Vector2 = c.texture.get_size() * k
			cv.d_texture_rect(c.texture, Rect2(r.position + (r.size - s) / 2.0, s), false, c.modulate)
		else:
			cv.d_texture_rect(c.texture, r, false, c.modulate)
	elif c is Panel or c is PanelContainer:
		cv.style(c.get_theme_stylebox("panel"), r)
	elif c is HSeparator:
		cv.d_rect(Rect2(r.position.x, r.get_center().y, r.size.x, 0.5), PixelSkin.C_RAIL)
	elif c is BaseButton:
		var state := "disabled" if c.disabled else ("pressed" if c.button_pressed else "normal")
		var sb := c.get_theme_stylebox(state)
		cv.style(sb, r)
		if c.has_focus():
			cv.style(c.get_theme_stylebox("focus"), r)
		if c is Button:
			var col := c.get_theme_color("font_disabled_color" if c.disabled else "font_color")
			var inner := Rect2(r.position + sb.get_offset(), r.size - sb.get_minimum_size())
			var icon: Texture2D = c.icon
			if c is CheckBox:
				icon = c.get_theme_icon("checked" if c.button_pressed else "unchecked")
			if c is OptionButton:
				var arrow := c.get_theme_icon("arrow")
				cv.d_texture(arrow, Vector2(r.end.x - arrow.get_width() - 4, r.get_center().y - 2).floor())
				inner.size.x -= arrow.get_width() + 4
			if icon != null and c.vertical_icon_alignment == VERTICAL_ALIGNMENT_TOP:
				var room := inner.size - Vector2(0, 12)
				var k := minf(1.0, minf(room.x / icon.get_width(), room.y / icon.get_height()))
				cv.d_texture_rect(icon, Rect2(inner.position + Vector2((inner.size.x - icon.get_width() * k) / 2.0, (room.y - icon.get_height() * k) / 2.0), icon.get_size() * k))
				inner = Rect2(inner.position.x, inner.end.y - 11, inner.size.x, 11)
			elif icon != null:
				cv.d_texture(icon, Vector2(inner.position.x, inner.position.y + (inner.size.y - icon.get_height()) / 2.0).floor())
				inner.position.x += icon.get_width() + 4
				inner.size.x -= icon.get_width() + 4
			var left: bool = c is OptionButton or c is CheckBox or c.alignment == HORIZONTAL_ALIGNMENT_LEFT
			var old := cv.clip
			cv.clip = cv.clip.intersection(Canvas.px(Rect2(inner.position, inner.size + Vector2(1, 0))))
			_text(cv, c, inner, c.atr(c.text), col, HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER)
			cv.clip = old
	elif c is LineEdit:
		cv.style(c.get_theme_stylebox("normal"), r)
		var shown: String = c.text if c.text != "" else c.atr(c.placeholder_text)
		_text(cv, c, r.grow_individual(-4, 0, -4, 0), shown, c.get_theme_color("font_color") if c.text != "" else c.get_theme_color("font_placeholder_color"))
	elif c is SpinBox:
		var e: LineEdit = c.get_line_edit()
		_control(cv, e)
		for k in 2:
			cv.d_rect(Rect2(r.end.x - 9, r.position.y + 4 + k * 5, 5, 2), PixelSkin.C_DIM)
	elif c is ItemList:
		cv.style(c.get_theme_stylebox("panel"), r)
		var old := cv.clip
		cv.clip = cv.clip.intersection(Canvas.px(r.grow(-1)))
		for i in c.item_count:
			var ir: Rect2 = c.get_item_rect(i)
			ir.position += r.position
			if c.is_selected(i):
				cv.style(c.get_theme_stylebox("selected"), ir)
			var x := ir.position.x + 4
			var icon: Texture2D = c.get_item_icon(i)
			if icon != null:
				var room := Vector2(c.fixed_icon_size) if c.fixed_icon_size != Vector2i.ZERO else icon.get_size()
				var k := minf(room.x / icon.get_width(), room.y / icon.get_height())
				cv.d_texture_rect(icon, Rect2(Vector2(x, ir.position.y) + (room - icon.get_size() * k) / 2.0, icon.get_size() * k))
				x += room.x + 4
			var col: Color = c.get_item_custom_fg_color(i)
			_text(cv, c, Rect2(x, ir.position.y, ir.size.x, ir.size.y), c.atr(c.get_item_text(i)), col if col != Color() and col.a > 0.0 else c.get_theme_color("font_color"))
		cv.clip = old
	elif c is Label and c.text != "":
		var fs := c.get_theme_font_size("font_size")
		var font := c.get_theme_font("font")
		var lines: PackedStringArray = []
		for para in c.atr(c.text).split("\n"):
			if c.autowrap_mode == TextServer.AUTOWRAP_OFF:
				lines.append(para)
				continue
			var line := ""
			for word in para.split(" "):
				if line != "" and font.get_string_size(line + " " + word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x + 0.5:
					lines.append(line)
					line = word
				else:
					line = word if line == "" else line + " " + word
			lines.append(line)
		var old := cv.clip
		if c.clip_text:
			cv.clip = cv.clip.intersection(Canvas.px(r.grow(1)))
		var lh := font.get_height(fs) + c.get_theme_constant("line_spacing")
		var y := r.position.y + (maxf(0.0, r.size.y - lh * lines.size()) / 2.0 if c.vertical_alignment == VERTICAL_ALIGNMENT_CENTER else 0.0)
		for i in lines.size():
			cv.d_string(font, Vector2(r.position.x, y + font.get_ascent(fs) + i * lh), lines[i], c.horizontal_alignment, r.size.x, fs, c.get_theme_color("font_color"))
		cv.clip = old


## The drawing calls the views use, on an Image of Z pixels to an art pixel: text comes out as on a real screen.
class Canvas:
	const Z := 3
	const SIZE := Vector2i(480 * Z, 270 * Z)
	var img := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	var at := Vector2.ZERO
	var scale := 1.0
	var clip := Rect2i(Vector2i.ZERO, SIZE)
	var _tex := {}
	var _pos := Vector2.ZERO
	var _rot := 0.0
	var _turned := Vector2.ONE
	## -1 for a node that stands mirrored.
	var mirror := 1.0

	static func px(r: Rect2) -> Rect2i:
		var p := Vector2i((r.position * Z).round())
		return Rect2i(p, Vector2i((r.end * Z).round()) - p)

	func d_set_transform(p: Vector2, rot := 0.0, s := Vector2.ONE) -> void:
		_pos = p
		_rot = rot
		_turned = s

	func save(path: String) -> void:
		img.save_png(path)
		print("preview: ", path)

	func to_px(p: Vector2) -> Vector2:
		return (((p * _turned).rotated(_rot) + _pos) * Vector2(scale * mirror, scale) + at) * Z


	func from_px(p: Vector2) -> Vector2:
		return (((p / Z - at) / Vector2(scale * mirror, scale)) - _pos).rotated(-_rot) / _turned

	var tint := Color.WHITE

	func put(x: int, y: int, c: Color) -> void:
		c *= tint
		if c.a > 0.0 and clip.has_point(Vector2i(x, y)):
			img.set_pixel(x, y, img.get_pixel(x, y).blend(c))

	func d_rect(r: Rect2, c: Color, filled := true, width := 1.0) -> void:
		r = r.abs()
		if not filled:
			for e in [Rect2(r.position, Vector2(r.size.x, width)), Rect2(r.position.x, r.end.y - width, r.size.x, width),
					Rect2(r.position, Vector2(width, r.size.y)), Rect2(r.end.x - width, r.position.y, width, r.size.y)]:
				d_rect(e, c)
			return
		if _rot != 0.0:
			var done := {}
			var k := Z * scale * 1.5
			for j in maxi(1, int(r.size.y * k)):
				for i in maxi(1, int(r.size.x * k)):
					var w := Vector2i(to_px(r.position + Vector2(i + 0.5, j + 0.5) / k))
					if not done.has(w):
						done[w] = true
						put(w.x, w.y, c)
			return
		var p0 := to_px(r.position)
		var p1 := to_px(r.end)
		var a := Vector2i(p0.min(p1).round())
		var b := Vector2i(p0.max(p1).round())
		var box := Rect2i(a, (b - a).max(Vector2i.ONE)).intersection(clip)
		c *= tint
		if c.a >= 1.0:
			img.fill_rect(box, c)
			return
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				img.set_pixel(x, y, img.get_pixel(x, y).blend(c))

	func pixels(t: Texture2D) -> Image:
		if not _tex.has(t):
			var i := t.get_image()
			if i.is_compressed():
				i.decompress()
			i.convert(Image.FORMAT_RGBA8)
			_tex[t] = i
		return _tex[t]

	func d_texture(t: Texture2D, p: Vector2, mod := Color.WHITE) -> void:
		d_texture_rect(t, Rect2(p, t.get_size()), false, mod)

	func d_texture_rect(t: Texture2D, r: Rect2, tile := false, mod := Color.WHITE) -> void:
		var src := pixels(t)
		var flip := r.size.x < 0.0
		var size := r.size.abs()
		if _rot != 0.0 or mirror * _turned.x < 0.0:
			var box := Rect2(to_px(r.position), Vector2.ZERO)
			for q in [Vector2(size.x, 0), Vector2(0, size.y), size]:
				box = box.expand(to_px(r.position + q))
			for y in range(maxi(int(box.position.y), clip.position.y), mini(ceili(box.end.y), clip.end.y)):
				for x in range(maxi(int(box.position.x), clip.position.x), mini(ceili(box.end.x), clip.end.x)):
					var uv := (from_px(Vector2(x + 0.5, y + 0.5)) - r.position) / size
					if uv.x >= 0.0 and uv.y >= 0.0 and uv.x < 1.0 and uv.y < 1.0:
						put(x, y, src.get_pixel(int((1.0 - uv.x if flip else uv.x) * src.get_width()) if not flip else clampi(int((1.0 - uv.x) * src.get_width()), 0, src.get_width() - 1), int(uv.y * src.get_height())) * mod)
			return
		var p := to_px(r.position).round()
		var k := scale * Z
		for y in range(maxi(int(p.y), clip.position.y), mini(int(p.y + size.y * k), clip.end.y)):
			for x in range(maxi(int(p.x), clip.position.x), mini(int(p.x + size.x * k), clip.end.x)):
				var u := (x - p.x) / k
				var v := (y - p.y) / k
				var sx := posmod(int(u), src.get_width()) if tile else clampi(int(u / size.x * src.get_width()), 0, src.get_width() - 1)
				var sy := posmod(int(v), src.get_height()) if tile else clampi(int(v / size.y * src.get_height()), 0, src.get_height() - 1)
				if flip:
					sx = src.get_width() - 1 - sx
				put(x, y, src.get_pixel(sx, sy) * mod)

	func d_circle(c: Vector2, r: float, col: Color, _f := true, _w := -1.0, _aa := false) -> void:
		var p := to_px(c)
		var rr := r * scale * Z
		for y in range(int(p.y - rr) - 1, int(p.y + rr) + 2):
			for x in range(int(p.x - rr) - 1, int(p.x + rr) + 2):
				if Vector2(x + 0.5, y + 0.5).distance_to(p) <= rr:
					put(x, y, col)

	func d_line(a: Vector2, b: Vector2, col: Color, w := 1.0, _aa := false) -> void:
		if a.x == b.x or a.y == b.y:
			d_rect(Rect2(a.min(b) - Vector2.ONE * w / 2.0, (a - b).abs() + Vector2.ONE * w), col)
			return
		var n := maxi(1, int(a.distance_to(b) * scale * Z))
		for i in n + 1:
			d_rect(Rect2(a.lerp(b, float(i) / n) - Vector2.ONE * w / 2.0, Vector2.ONE * w), Color(col, 1.0))

	func d_polyline(pts: PackedVector2Array, col: Color, w := 1.0, _aa := false) -> void:
		for i in pts.size() - 1:
			d_line(pts[i], pts[i + 1], col, w)

	func d_arc(c: Vector2, r: float, a0: float, a1: float, n: int, col: Color, w := 1.0, _aa := false) -> void:
		for i in n * 4:
			d_rect(Rect2(c + Vector2.from_angle(lerpf(a0, a1, i / (n * 4.0))) * r - Vector2.ONE * w / 2.0, Vector2.ONE * w), col)

	func d_colored_polygon(pts: PackedVector2Array, col: Color) -> void:
		for y in SIZE.y:
			for x in SIZE.x:
				if Geometry2D.is_point_in_polygon((Vector2(x + 0.5, y + 0.5) / Z - at) / Vector2(scale * mirror, scale), pts):
					put(x, y, col)

	func d_string_outline(_f, _p, _t, _a = 0, _w = -1, _s = 16, _o = 1, _c = Color.WHITE) -> void:
		pass

	func d_string(font: Font, pos: Vector2, text: String, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, fs := 16, col := Color.WHITE) -> void:
		var ts := TextServerManager.get_primary_interface()
		var big := int(fs * Z * scale)
		var sz := Vector2i(big, 0)
		var total := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if width > 0.0 and align == HORIZONTAL_ALIGNMENT_CENTER:
			pos.x += (width - total) / 2.0
		elif width > 0.0 and align == HORIZONTAL_ALIGNMENT_RIGHT:
			pos.x += width - total
		var pen := to_px(pos)
		for ch in text:
			var rid := RID()
			for id in font.get_rids():  # the first face that has the letter (stars come from a fallback)
				if ts.font_has_char(id, ch.unicode_at(0)):
					rid = id
					break
			if not rid.is_valid():
				pen.x += big * 0.5
				continue
			var g := ts.font_get_glyph_index(rid, big, ch.unicode_at(0), 0)
			ts.font_render_glyph(rid, sz, g)
			var ti := ts.font_get_glyph_texture_idx(rid, sz, g)
			if ti >= 0:
				var page := ts.font_get_texture_image(rid, sz, ti)
				var uv := ts.font_get_glyph_uv_rect(rid, sz, g)
				var off := ts.font_get_glyph_offset(rid, sz, g)
				for gy in int(uv.size.y):
					for gx in int(uv.size.x):
						var dot := page.get_pixel(int(uv.position.x) + gx, int(uv.position.y) + gy)
						if dot.a > 0.05:
							put(int(pen.x + off.x) + gx, int(pen.y + off.y) + gy, Color(col, col.a * dot.a))
			pen.x += ts.font_get_glyph_advance(rid, big, g).x

	func style(sb: StyleBox, r: Rect2) -> void:
		if not (sb is StyleBoxFlat):
			return
		if sb.draw_center:
			d_rect(r, sb.bg_color)
		if sb.border_width_top > 0:
			d_rect(r, sb.border_color, false, 0.6)
		elif sb.border_width_left > 0:
			d_rect(Rect2(r.position, Vector2(sb.border_width_left, r.size.y)), sb.border_color)
