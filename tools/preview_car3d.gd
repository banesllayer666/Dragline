extends RefCounted
## The car in the round (Car3D) without a GPU (see tools/preview.gd): a small software rasteriser that walks the car's
## meshes and draws them as Solid3D's shader would (unshaded, the shade in steps from which way a face looks), from
## several angles, as the STYLE page's turntable sees it.
##   powershell -NoProfile -File tools/preview.ps1 car3d <folder> <model> [model ...] [rim=<style>] [tyre=<part>] [wheel=<part>]
## One picture a model (<model>_3d.png): four angles round the car, a low look at the wheels, and the front and rear.

const VIEW := Vector2i(250, 92)  ## the STYLE page's turntable
const K := 2  ## pixels a turntable pixel
## [yaw, tilt, near]
const ANGLES := [[0.9, 0.2, 1.0], [PI / 2.0, 0.05, 1.0], [2.4, 0.25, 1.0], [-0.6, 0.15, 1.0], [1.25, -0.05, 0.55], [0.0, 0.1, 1.0], [PI, 0.1, 1.0], [-PI / 2.0, 0.05, 1.0]]

var _tex := {}


func run(p: Object, folder: String, args: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var rim := ""
	var tyre := ""
	var wheel := ""
	var models: Array = []
	for a in args:
		if a.begins_with("rim="):
			rim = a.substr(4)
		elif a.begins_with("tyre="):
			tyre = a.substr(5)
		elif a.begins_with("wheel="):
			wheel = a.substr(6)
		else:
			models.append(a)
	for id in models:
		var l := Livery.factory(7, id)
		if rim != "":
			l.wheel_style = rim
			l.rim_color = "e0b020"
		var make: Callable = Car3D.make  # called by hand, so the tool runs against older copies too
		var car: Car3D = make.callv([id, l, tyre, false, wheel] if make.get_argument_count() > 4 else [id, l, tyre])
		car.set_light(1.05, Color.WHITE, 0.8)
		p.root.add_child(car)
		_tex.clear()
		_sides(p, car)
		var cols := 2
		var out := Image.create(VIEW.x * K * cols, VIEW.y * K * ceili(ANGLES.size() / float(cols)), false, Image.FORMAT_RGBA8)
		for i in ANGLES.size():
			var a: Array = ANGLES[i]
			var img := _render(car, a[0], a[1], a[2])
			out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(i % cols, i / cols) * VIEW * K)
		var name: String = id + ("_" + rim if rim != "" else "") + ("_" + tyre if tyre != "" else "") + ("_" + wheel if wheel != "" else "") + "_3d.png"
		out.save_png(folder.path_join(name))
		print("preview: ", folder.path_join(name))
		car.queue_free()
		await p.tree.process_frame


## The side skins come from SubViewports, which draw nothing without a GPU: draw the same CarView on the preview canvas.
func _sides(p: Object, car: Car3D) -> void:
	for vp in car.get_children():
		if not vp is SubViewport:
			continue
		var real: CarView = vp.get_child(0)
		var cv = p.Canvas.new()
		var size: Vector2i = car.shape.size_px * p.Canvas.Z
		cv.img = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		cv.clip = Rect2i(Vector2i.ZERO, size)
		var v = p._on_canvas("res://src/race/car_view.gd", cv)
		v.model_id = real.model_id
		v.livery = real.livery
		v.bare = true
		v.mirrored = real.mirrored
		cv.at = Vector2(car.shape.size_px)
		v._draw()
		_tex[vp.get_texture()] = cv.img


func _image(t: Texture2D) -> Image:
	if t == null:
		return null
	if not _tex.has(t):
		var i := t.get_image()
		if i != null:
			if i.is_compressed():
				i.decompress()
			i.convert(Image.FORMAT_RGBA8)
		_tex[t] = i
	return _tex[t]


func _render(car: Car3D, yaw: float, tilt: float, near: float) -> Image:
	var size := VIEW * K
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color("3a3f52"))
	var depth := PackedFloat32Array()
	depth.resize(size.x * size.y)
	depth.fill(INF)
	var s := car.shape
	var far := maxf(s.length * 1.02, s.height * 2.6) * (1.0 + 0.9 * VIEW.y / float(VIEW.x)) * 1.08 * near
	var mid := Vector3(0, s.height * 0.45, 0)
	var eye := mid + Vector3(cos(yaw) * cos(tilt), sin(tilt), sin(yaw) * cos(tilt)) * far
	var view := Transform3D.IDENTITY.looking_at(mid - eye, Vector3.UP).translated(eye).affine_inverse()
	var proj := Projection.create_perspective(28.0, float(VIEW.x) / VIEW.y, 0.04, 100.0)
	var meshes: Array = []
	_collect(car, meshes)
	for m: MeshInstance3D in meshes:
		var xf := m.global_transform
		for si in m.mesh.get_surface_count():
			var mat: ShaderMaterial = m.material_override if m.material_override != null else m.get_surface_override_material(si)
			if mat == null:
				continue
			var arr := m.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var uvs = arr[Mesh.ARRAY_TEX_UV]
			var norms = arr[Mesh.ARRAY_NORMAL]
			var idx = arr[Mesh.ARRAY_INDEX]
			var count: int = idx.size() if idx != null and idx.size() > 0 else verts.size()
			var sh := _shading(mat)
			for t in range(0, count - 2, 3):
				var ids := [t, t + 1, t + 2] if idx == null or idx.size() == 0 else [idx[t], idx[t + 1], idx[t + 2]]
				var pts: Array = []
				var ok := true
				for k in 3:
					var w: Vector3 = xf * verts[ids[k]]
					var e: Vector3 = view * w
					var c: Vector4 = proj * Vector4(e.x, e.y, e.z, 1.0)
					if c.w <= 0.05:
						ok = false
						break
					pts.append(Vector3((c.x / c.w * 0.5 + 0.5) * size.x, (0.5 - c.y / c.w * 0.5) * size.y, c.w))
				if not ok:
					continue
				var n: Vector3 = (xf.basis * norms[ids[0]]).normalized() if norms != null and norms.size() > 0 else Vector3.UP
				var tuv: Array = []
				for k in 3:
					tuv.append(uvs[ids[k]] if uvs != null and uvs.size() > 0 else Vector2.ZERO)
				_tri(img, depth, pts, tuv, n, sh)
	return img


func _collect(n: Node, out: Array) -> void:
	if n is SubViewport:
		return
	if n is MeshInstance3D and n.is_visible_in_tree() and n.mesh != null:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)


func _shading(m: ShaderMaterial) -> Dictionary:
	var g := func(k: String, d): return m.get_shader_parameter(k) if m.get_shader_parameter(k) != null else d
	var amb: Vector3 = g.call("ambient", Vector3.ONE)
	return {"skin": _image(g.call("skin", null)), "mask": _image(g.call("mask", null)), "has_mask": g.call("has_mask", false),
		"cut": g.call("cut", false), "lit": g.call("lit", false), "flat": g.call("flat_c", Color.WHITE), "paint": g.call("paint", Color.WHITE),
		"roof": g.call("roof", Color.WHITE), "roof_v": g.call("roof_v", 0.0), "light": g.call("light", 1.0),
		"ambient": Color(amb.x, amb.y, amb.z), "glow": g.call("glow", 0.0)}


static func _sample(i: Image, uv: Vector2) -> Color:
	if i == null:
		return Color.WHITE
	var x := posmod(floori(uv.x * i.get_width()), i.get_width())
	var y := posmod(floori(uv.y * i.get_height()), i.get_height())
	return i.get_pixel(x, y)


func _tri(img: Image, depth: PackedFloat32Array, p: Array, uv: Array, n: Vector3, sh: Dictionary) -> void:
	var a: Vector3 = p[0]
	var b: Vector3 = p[1]
	var c: Vector3 = p[2]
	var area := (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
	if absf(area) < 1e-6:
		return
	var w := img.get_width()
	var h := img.get_height()
	var x0 := maxi(0, floori(minf(a.x, minf(b.x, c.x))))
	var x1 := mini(w - 1, ceili(maxf(a.x, maxf(b.x, c.x))))
	var y0 := maxi(0, floori(minf(a.y, minf(b.y, c.y))))
	var y1 := mini(h - 1, ceili(maxf(a.y, maxf(b.y, c.y))))
	var d := 0.66 + 0.32 * maxf(n.y, 0.0) + 0.12 * absf(n.z) + 0.07 * n.x - 0.3 * maxf(-n.y, 0.0)
	d = floorf(d * 14.0 + 0.5) / 14.0
	var light: float = sh.light
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var px := x + 0.5
			var py := y + 0.5
			var l0 := ((b.x - px) * (c.y - py) - (c.x - px) * (b.y - py)) / area
			var l1 := ((c.x - px) * (a.y - py) - (a.x - px) * (c.y - py)) / area
			var l2 := 1.0 - l0 - l1
			if l0 < 0.0 or l1 < 0.0 or l2 < 0.0:
				continue
			var iw := l0 / a.z + l1 / b.z + l2 / c.z
			var z := 1.0 / iw
			var k := y * w + x
			if z >= depth[k]:
				continue
			var t: Vector2 = (uv[0] * (l0 / a.z) + uv[1] * (l1 / b.z) + uv[2] * (l2 / c.z)) * z
			var s: Color = _sample(sh.skin, t) * sh.flat
			var col := Color(s.r, s.g, s.b)
			if sh.has_mask:
				var m := _sample(sh.mask, t)
				var tint: Color = sh.roof if t.y < sh.roof_v else sh.paint
				col = Color(0.03, 0.03, 0.05) if m.a < 0.4 else Color(m.r * tint.r, m.g * tint.g, m.b * tint.b)
				col = col.lerp(Color(s.r, s.g, s.b), s.a)
			elif sh.cut:
				if s.a < 0.5:
					continue
			elif s.a < 0.4:
				col = Color(0.02, 0.02, 0.03)
			if not sh.lit:
				var amb: Color = sh.ambient
				col = Color(col.r * d * light * 1.15 * amb.r, col.g * d * light * 1.15 * amb.g, col.b * d * light * 1.15 * amb.b)
			depth[k] = z
			img.set_pixel(x, y, Color(minf(col.r, 1.0), minf(col.g, 1.0), minf(col.b, 1.0)))
