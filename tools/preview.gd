extends SceneTree
## Pictures of the game's screens without a window: runs the views' own _draw code (and the Control tree) on an
## in-memory canvas. A close likeness for checking art and layout, not a pixel-exact screenshot.
##   powershell -NoProfile -File tools/preview.ps1 race <venue> <model> <rival model> <out.png> [lanes]
##   powershell -NoProfile -File tools/preview.ps1 garage <tab> <out.png> [career]
##   powershell -NoProfile -File tools/preview.ps1 title <out.png>

## It starts careers and sandboxes, so it only runs in a save folder of its own (preview.ps1 sets one).
const USER_DIR := "redline_garage_preview"


func _initialize() -> void:
	if not OS.get_user_data_dir().ends_with(USER_DIR):
		printerr("preview: run tools/preview.ps1 - this would touch the real saves in " + OS.get_user_data_dir())
		quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var cv := Canvas.new()
	match a[0]:
		"race":
			_race(cv, a[1], a[2], a[3], int(a[5]) if a.size() > 5 else 2)
			cv.save(a[4])
		"garage":
			if a.size() > 3:
				root.get_node("Session").start_career("normal", 5)
				root.get_node("Session").career.money = 60000
			else:
				root.get_node("Session").enter_sandbox()
			var g: Control = load("res://src/garage/garage.tscn").instantiate()
			root.add_child(g)
			await process_frame
			g.select_tab(a[1])
			for i in 4:
				await process_frame
			_controls(cv, g)
			cv.save(a[2])
		"title":
			var t: Control = load("res://src/menu/title.tscn").instantiate()
			root.add_child(t)
			for i in 4:
				await process_frame
			_controls(cv, t)
			cv.save(a[1])
	quit()


## The view script with every draw_* call sent to `cv`.
func _on_canvas(path: String, cv: Canvas) -> Object:
	var src := FileAccess.get_file_as_string(path)
	var re := RegEx.new()
	re.compile("(?m)^class_name .*$")
	src = re.sub(src, "", true)
	re.compile("\\b_canvas\\.draw_")
	src = re.sub(src, "draw_", true)
	re.compile("(?<![\\w.])draw_(rect|texture_rect|texture|circle|string_outline|string|line|arc|colored_polygon|set_transform)\\(")
	src = re.sub(src, "cv.d_$1(", true)
	re.compile("(?m)^(extends .*)$")
	src = re.sub(src, "$1\nvar cv", false)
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
	hud._draw()


func _controls(cv: Canvas, node: Node) -> void:
	for c in node.get_children():
		if c is CanvasItem and not c.visible or c.is_queued_for_deletion():
			continue
		if c is Control:
			_control(cv, c)
		elif c is CarView or c is DriverView or c is TitleLogo:
			var v := _on_canvas(c.get_script().resource_path, cv)
			for p in ["model_id", "livery", "look", "driver_id", "label"]:
				if p in c and p in v:
					v.set(p, c.get(p))
			cv.at = c.global_position
			v._draw()
			cv.at = Vector2.ZERO
		if c is ScrollContainer:
			var old := cv.clip
			cv.clip = cv.clip.intersection(Rect2i(c.get_global_rect()))
			_controls(cv, c)
			cv.clip = old
		else:
			_controls(cv, c)


func _control(cv: Canvas, c: Control) -> void:
	var r := c.get_global_rect()
	if c is ColorRect:
		cv.d_rect(r, c.color)
	elif c is TextureRect and c.texture != null:
		if c.stretch_mode == TextureRect.STRETCH_KEEP_CENTERED:
			cv.d_texture(c.texture, (r.position + (r.size - c.texture.get_size()) / 2.0).floor(), c.modulate)
		else:
			cv.d_texture_rect(c.texture, r, false, c.modulate)
	elif c is Panel or c is PanelContainer:
		cv.style(c.get_theme_stylebox("panel"), r)
	elif c is BaseButton:
		var state := "disabled" if c.disabled else ("pressed" if c.button_pressed else "normal")
		var sb := c.get_theme_stylebox(state)
		cv.style(sb, r)
		if c is Button:
			var fs := c.get_theme_font_size("font_size")
			var font := c.get_theme_font("font")
			var col := c.get_theme_color("font_disabled_color" if c.disabled else "font_color")
			var inner := Rect2(r.position + sb.get_offset(), r.size - sb.get_minimum_size())
			var icon: Texture2D = c.icon
			var lines: PackedStringArray = c.text.split("\n")
			var lh := font.get_height(fs)
			var y: float = inner.position.y + (inner.size.y - lh * lines.size()) / 2.0
			if icon != null and c.vertical_icon_alignment == VERTICAL_ALIGNMENT_TOP:
				cv.d_texture(icon, Vector2(inner.position.x + (inner.size.x - icon.get_width()) / 2.0, inner.position.y).floor())
				y = inner.end.y - lh * lines.size()
			elif icon != null:
				cv.d_texture(icon, Vector2(inner.position.x, inner.position.y + (inner.size.y - icon.get_height()) / 2.0).floor())
				inner.position.x += icon.get_width() + 3
				inner.size.x -= icon.get_width() + 3
			for l in lines:
				cv.d_string(font, Vector2(inner.position.x, y + font.get_ascent(fs)), l, HORIZONTAL_ALIGNMENT_LEFT if c is OptionButton or c is CheckBox or c.alignment == HORIZONTAL_ALIGNMENT_LEFT else HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, fs, col)
				y += lh
	elif c is LineEdit:
		cv.style(c.get_theme_stylebox("normal"), r)
		var fs := c.get_theme_font_size("font_size")
		cv.d_string(c.get_theme_font("font"), r.position + Vector2(4, r.size.y / 2.0 + 3), c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c.get_theme_color("font_color"))
	elif c is ItemList:
		cv.style(c.get_theme_stylebox("panel"), r)
		var old := cv.clip
		cv.clip = cv.clip.intersection(Rect2i(r))
		for i in c.item_count:
			var ir: Rect2 = c.get_item_rect(i)
			var fs := c.get_theme_font_size("font_size")
			var x := ir.position.x + 4
			if c.get_item_icon(i) != null:
				cv.d_texture(c.get_item_icon(i), (r.position + Vector2(x, ir.position.y + (ir.size.y - c.get_item_icon(i).get_height()) / 2.0)).floor())
				x += c.get_item_icon(i).get_width() + 4
			cv.d_string(c.get_theme_font("font"), r.position + Vector2(x, ir.get_center().y + 3), c.get_item_text(i), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c.get_theme_color("font_color"))
		cv.clip = old
	elif c is Label:
		var fs := c.get_theme_font_size("font_size")
		var font := c.get_theme_font("font")
		for i in c.get_line_count():
			var b: Rect2 = c.get_character_bounds(0)
			var lh: float = c.get_line_height() + c.get_theme_constant("line_spacing")
			var lines: PackedStringArray = c.text.split("\n")
			if i < lines.size():
				cv.d_string(font, r.position + Vector2(0, font.get_ascent(fs) + i * lh), lines[i], c.horizontal_alignment, r.size.x, fs, c.get_theme_color("font_color"))


## The drawing calls the views use, on an Image.
class Canvas:
	const SIZE := Vector2i(480, 270)
	var img := Image.create(480, 270, false, Image.FORMAT_RGBA8)
	var at := Vector2.ZERO
	var scale := 1.0
	var clip := Rect2i(0, 0, 480, 270)
	var _tex := {}
	var _pos := Vector2.ZERO
	var _rot := 0.0

	func d_set_transform(p: Vector2, rot := 0.0, _s := Vector2.ONE) -> void:
		_pos = p
		_rot = rot

	func save(path: String) -> void:
		var big := img.duplicate() as Image
		big.resize(SIZE.x * 3, SIZE.y * 3, Image.INTERPOLATE_NEAREST)
		big.save_png(path)
		print("preview: ", path)

	func put(x: int, y: int, c: Color) -> void:
		if c.a > 0.0 and clip.has_point(Vector2i(x, y)):
			img.set_pixel(x, y, img.get_pixel(x, y).blend(c))

	func d_rect(r: Rect2, c: Color, filled := true, width := 1.0) -> void:
		r = r.abs()
		if not filled:
			for e in [Rect2(r.position, Vector2(r.size.x, width)), Rect2(r.position.x, r.end.y - width, r.size.x, width),
					Rect2(r.position, Vector2(width, r.size.y)), Rect2(r.end.x - width, r.position.y, width, r.size.y)]:
				d_rect(e, c)
			return
		if _pos != Vector2.ZERO or _rot != 0.0:
			var done := {}
			for j in int(r.size.y * 2.0):
				for i in int(r.size.x * 2.0):
					var w := Vector2i(((r.position + Vector2(i + 0.5, j + 0.5) / 2.0).rotated(_rot) + _pos) * scale + at)
					if not done.has(w):
						done[w] = true
						put(w.x, w.y, c)
			return
		var p := (r.position * scale + at).round()
		var q := (r.end * scale + at).round()
		for y in range(maxi(int(p.y), clip.position.y), mini(int(q.y), clip.end.y)):
			for x in range(maxi(int(p.x), clip.position.x), mini(int(q.x), clip.end.x)):
				put(x, y, c)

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
		var p := (r.position * scale + at).round()
		for y in range(maxi(int(p.y), clip.position.y), mini(int(p.y + size.y * scale), clip.end.y)):
			for x in range(maxi(int(p.x), clip.position.x), mini(int(p.x + size.x * scale), clip.end.x)):
				var u := (x - p.x) / scale
				var v := (y - p.y) / scale
				var sx := posmod(int(u), src.get_width()) if tile else clampi(int(u / size.x * src.get_width()), 0, src.get_width() - 1)
				var sy := posmod(int(v), src.get_height()) if tile else clampi(int(v / size.y * src.get_height()), 0, src.get_height() - 1)
				if flip:
					sx = src.get_width() - 1 - sx
				put(x, y, src.get_pixel(sx, sy) * mod)

	func d_circle(c: Vector2, r: float, col: Color, _f := true, _w := -1.0, _aa := false) -> void:
		var p := (c.rotated(_rot) + _pos) * scale + at
		var rr := r * scale
		for y in range(int(p.y - rr) - 1, int(p.y + rr) + 2):
			for x in range(int(p.x - rr) - 1, int(p.x + rr) + 2):
				if Vector2(x + 0.5, y + 0.5).distance_to(p) <= rr:
					put(x, y, col)

	func d_line(a: Vector2, b: Vector2, col: Color, w := 1.0, _aa := false) -> void:
		var n := maxi(1, int(a.distance_to(b) * scale * 2.0))
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			d_rect(Rect2(p - Vector2.ONE * w / 2.0, Vector2.ONE * maxf(w, 1.0)), col)

	func d_arc(c: Vector2, r: float, a0: float, a1: float, n: int, col: Color, w := 1.0, _aa := false) -> void:
		for i in n * 4:
			d_rect(Rect2(c + Vector2.from_angle(lerpf(a0, a1, i / (n * 4.0))) * r - Vector2.ONE * w / 2.0, Vector2.ONE * w), col)

	func d_colored_polygon(pts: PackedVector2Array, col: Color) -> void:
		for y in SIZE.y:
			for x in SIZE.x:
				if Geometry2D.is_point_in_polygon((Vector2(x + 0.5, y + 0.5) - at) / scale, pts):
					put(x, y, col)

	func d_string_outline(_f, _p, _t, _a = 0, _w = -1, _s = 16, _o = 1, _c = Color.WHITE) -> void:
		pass

	func d_string(font: Font, pos: Vector2, text: String, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, fs := 16, col := Color.WHITE) -> void:
		var ts := TextServerManager.get_primary_interface()
		var rid: RID = font.get_rids()[0]
		var sz := Vector2i(fs, 0)
		var total := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := pos.x
		if width > 0.0 and align == HORIZONTAL_ALIGNMENT_CENTER:
			x += (width - total) / 2.0
		elif width > 0.0 and align == HORIZONTAL_ALIGNMENT_RIGHT:
			x += width - total
		for ch in text:
			var g := ts.font_get_glyph_index(rid, fs, ch.unicode_at(0), 0)
			ts.font_render_glyph(rid, sz, g)
			var ti := ts.font_get_glyph_texture_idx(rid, sz, g)
			if ti >= 0:
				var page := ts.font_get_texture_image(rid, sz, ti)
				var uv := ts.font_get_glyph_uv_rect(rid, sz, g)
				var off := ts.font_get_glyph_offset(rid, sz, g)
				for gy in int(uv.size.y):
					for gx in int(uv.size.x):
						var px := page.get_pixel(int(uv.position.x) + gx, int(uv.position.y) + gy)
						if px.a > 0.05:
							var q := Vector2(x + off.x + gx, pos.y + off.y + gy) * scale + at
							put(int(q.x), int(q.y), Color(col, col.a * px.a))
			x += ts.font_get_glyph_advance(rid, fs, g).x

	func style(sb: StyleBox, r: Rect2) -> void:
		if sb is StyleBoxFlat:
			if sb.draw_center:
				d_rect(r, sb.bg_color)
			if sb.border_width_top > 0:
				d_rect(r, sb.border_color, false, sb.border_width_top)
		elif sb is StyleBoxTexture and sb.texture != null:
			var src := pixels(sb.texture)
			var m := [int(sb.texture_margin_left), int(sb.texture_margin_top), int(sb.texture_margin_right), int(sb.texture_margin_bottom)]
			for y in int(r.size.y):
				for x in int(r.size.x):
					var sx: int = x if x < m[0] else (src.get_width() - int(r.size.x) + x if x >= int(r.size.x) - m[2] else m[0] + (x - m[0]) % maxi(1, src.get_width() - m[0] - m[2]))
					var sy: int = y if y < m[1] else (src.get_height() - int(r.size.y) + y if y >= int(r.size.y) - m[3] else m[1] + (y - m[1]) % maxi(1, src.get_height() - m[1] - m[3]))
					put(int(r.position.x) + x, int(r.position.y) + y, src.get_pixel(clampi(sx, 0, src.get_width() - 1), clampi(sy, 0, src.get_height() - 1)) * sb.modulate_color)
