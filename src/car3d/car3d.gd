class_name Car3D
extends Solid3D
## A whole car in the round, in its owner's livery: the body (CarShape) in paint, stripes, number and stickers, turning
## wheels with their rims, and wing, scoop, body kit, pipes, ride height and window tint as pieces of their own. Everything
## the STYLE page changes shows here from every side.

static var _floor: ImageTexture
static var _tread_tex: ImageTexture

var model_id := ""
var livery: Livery
var shape: CarShape
## What sits on the springs, and what turns (rear left, rear right, front left, front right).
var body := Node3D.new()
var wheel_nodes: Array[Node3D] = []
## The STYLE pieces it wears ("wing:gt", ...).
var pieces := PackedStringArray()
var tyre_part := ""
## The wheels fitted ("" = its own): see WheelArt.look.
var wheel_part := ""
## Only what its driver sees of it: the bonnet, the front wheels and what is bolted on there.
var nose_only := false
var nos_on := false

var _flame: MeshInstance3D
var _side_mat: ShaderMaterial


static func make(id: String, l: Livery, tyre := "", p_nose_only := false, wheel := "") -> Car3D:
	var c := Car3D.new()
	c.nose_only = p_nose_only
	c.tyre_part = tyre
	c.wheel_part = wheel
	c.dress(id, l)
	return c


## Builds the car anew in this livery.
func dress(id: String, l: Livery) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_mats.clear()
	wheel_nodes.clear()
	pieces.clear()
	model_id = id
	livery = l if l != null else CarThumb.factory_paint(id)
	shape = CarShape.of(id)
	body = Node3D.new()
	add_child(body)
	_skin()
	_engine()
	_wheels()
	_kit()
	_wing()
	_scoop()
	_pipes()
	_tail_flame()
	set_light(light, ambient, glow)
	settle(0.0)


## Sits the body on its springs: `pitch` radians (nose up), on top of the livery's ride height.
func settle(pitch: float, heave := 0.0) -> void:
	var turn := Basis(Vector3(0, 0, 1), pitch)
	var pivot := Vector3(shape.wheels[0].x, shape.wheels[0].y, 0)
	body.transform = Transform3D(turn, pivot - turn * pivot + Vector3(0, livery.ride * 0.035 + heave, 0))


func roll(metres: float) -> void:
	for w in wheel_nodes:
		w.rotation.z = fposmod(w.rotation.z - metres / float(w.get_meta("r")), TAU)


## Turns the front wheels (radians, + is right).
func steer(angle: float) -> void:
	for w in wheel_nodes:
		if w.get_meta("front"):
			w.get_parent().rotation.y = -angle


func advance(speed_mps: float, dt: float) -> void:
	roll(speed_mps * dt)
	_flame.visible = nos_on
	_flame.scale.x = randf_range(0.7, 1.4)


# --- the body ------------------------------------------------------------------------

func _skin() -> void:
	var m := MeshInstance3D.new()
	m.mesh = shape.mesh if not nose_only else shape.nose
	body.add_child(m)
	for i in CarShape.SKINS.size():
		var mat: ShaderMaterial
		match CarShape.SKINS[i]:
			"right":
				mat = material(_side(false))
				_side_mat = mat
			"left":
				mat = material(_side(true))
			"front", "rear":
				var dir := "res://art/%ss/%s/" % [CarShape.SKINS[i], shape.model_id]
				if ResourceLoader.exists(dir + "shell.png"):
					mat = material(load(dir + "shell.png"), Color.WHITE, false, load(dir + "paint.png"))
					mat.set_shader_parameter("paint", livery.colour("body"))
					mat.set_shader_parameter("roof", livery.colour("roof"))
					mat.set_shader_parameter("roof_v", 1.0 - (shape.belt + (shape.height - shape.belt) * 0.55) / shape.height)
				else:
					mat = material(null, livery.colour("body"))
			"top":
				mat = material(_top())
			_:
				mat = material(_under())
		m.set_surface_override_material(i, mat)


## A blower or a tall scoop standing out of the bonnet: the side picture's shape, narrow.
func _engine() -> void:
	if shape.bump.is_empty():
		return
	var k := CarShape.Faces.new()
	var lid := CarShape.Faces.new()
	var z := 0.2
	for i in shape.bump.size() - 1:
		var a: Vector3 = shape.bump[i]  # along, foot, top
		var b: Vector3 = shape.bump[i + 1]
		if b.x - a.x > 0.06:
			continue
		for s in [-1.0, 1.0]:
			k.quad(Vector3(a.x, a.y, s * z), Vector3(a.x, a.z, s * z), Vector3(b.x, b.z, s * z), Vector3(b.x, b.y, s * z), shape._side_uv_raw(a.x, a.y), shape._side_uv_raw(a.x, a.z - 0.04), shape._side_uv_raw(b.x, b.z - 0.04), shape._side_uv_raw(b.x, b.y))
		lid.quad(Vector3(a.x, a.z, -z), Vector3(b.x, b.z, -z), Vector3(b.x, b.z, z), Vector3(a.x, a.z, z), shape._side_uv_raw(a.x, a.z - 0.05), shape._side_uv_raw(b.x, b.z - 0.05), shape._side_uv_raw(b.x, b.z - 0.05), shape._side_uv_raw(a.x, a.z - 0.05))
	var first: Vector3 = shape.bump[0]
	var last: Vector3 = shape.bump[-1]
	for e in [first, last]:
		lid.quad(Vector3(e.x, e.y, -z), Vector3(e.x, e.z, -z), Vector3(e.x, e.z, z), Vector3(e.x, e.y, z), shape._side_uv_raw(e.x, e.y), shape._side_uv_raw(e.x, e.z - 0.04), shape._side_uv_raw(e.x, e.z - 0.04), shape._side_uv_raw(e.x, e.y))
	faces(body, k, _side_mat)
	faces(body, lid, _side_mat)


## The side as the player styled it, drawn by the same code as on the strip, without what is a piece of its own here.
func _side(left: bool) -> Texture2D:
	var vp := SubViewport.new()
	vp.size = shape.size_px
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var v := CarView.new()
	v.model_id = shape.model_id
	v.livery = livery
	v.bare = true
	v.mirrored = left
	v.position = Vector2(shape.size_px)
	vp.add_child(v)
	add_child(vp)
	return vp.get_texture()


## Seen from above: bonnet, roof and boot in their colours, with the stripes, the shut lines and the seats of an open car.
func _top() -> Texture2D:
	var w := shape.size_px.x
	var h := 40
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var body_c := livery.colour("body")
	var roof_c := livery.colour("roof")
	var stripe := livery.colour("stripe_color")
	var roofless := CarShape.ROOFLESS.has(shape.model_id)
	for x in w:
		var along := shape.x_of(x + 0.5)
		var on_roof := shape.top[x] > shape.belt + (shape.height - shape.belt) * 0.6
		for y in h:
			var across := absf(y + 0.5 - h / 2.0) / (h / 2.0)
			var c := (roof_c if on_roof else body_c).lightened(0.08 if across < 0.5 else 0.0)
			if livery.stripe == "racing" and across > 0.1 and across < 0.32:
				c = stripe
			if across > 0.9:
				c = c.darkened(0.12)
			if on_roof and (along < shape.cabin_from + 0.15 or along > shape.cabin_to - 0.1):
				c = c.darkened(0.25)
			if not on_roof and (absf(along - shape.cabin_to - 0.12) < 0.03 or absf(along - shape.cabin_from + 0.2) < 0.03):
				c = c.darkened(0.45)  # where bonnet and boot lid end
			if not on_roof and along > shape.cabin_to + 0.12 and across > 0.78 and across < 0.82:
				c = c.darkened(0.4)
			if roofless and along > shape.cabin_from * 0.9 and along < shape.cabin_to * 0.7 and across < 0.8:
				c = Color("101014") if across < 0.08 else (Color("2a1c18") if fmod(absf(along) * 2.2, 1.0) > 0.3 else Color("18120f"))
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## The underside: floor pans, gearbox and propshaft, the axles and the exhaust with its silencers.
static func _under() -> Texture2D:
	if _floor != null:
		return _floor
	var img := Image.create(128, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color("17181d"))
	for y in [6, 41]:
		img.fill_rect(Rect2i(0, y, 128, 2), Color("24262d"))
	for x in range(8, 128, 18):
		img.fill_rect(Rect2i(x, 8, 1, 32), Color("101116"))
	for r in [[22, 22, 80, 4, "3a3c44"], [72, 17, 22, 14, "4c4f59"], [94, 14, 18, 20, "565964"], [16, 18, 10, 12, "4c4f59"], [20, 2, 3, 44, "3a3c44"], [105, 2, 2, 44, "3a3c44"]]:
		img.fill_rect(Rect2i(r[0], r[1], r[2], r[3]), Color(r[4]))  # propshaft, gearbox, sump, differential, axles
	for y in [12, 34]:
		img.fill_rect(Rect2i(2, y, 92, 2), Color("8a7a68"))
		img.fill_rect(Rect2i(30, y - 2, 16, 6), Color("75706a"))
	_floor = ImageTexture.create_from_image(img)
	return _floor


# --- wheels ------------------------------------------------------------------------------

func _wheels() -> void:
	var looks := WheelArt.look(shape.model_id, tyre_part, wheel_part, livery.wheel_style, livery.colour("rim_color"))
	var open := CarShape.OPEN.has(shape.model_id)
	var proud := 0.1 if livery.kit == "widebody" else 0.03
	for i in 2:
		if nose_only and i == 0:
			continue
		var w := shape.wheels[i]
		var r: float = w.z * float(looks[i].scale)  # a bigger tyre stands on the same ground
		var wide: float = shape.tyre_w * float(looks[i].width)
		var out := shape.width / 2.0 if open else shape.half_at(w.x, w.y + w.z * 0.6)
		for side in [-1.0, 1.0]:
			var hub := Node3D.new()
			hub.position = Vector3(w.x, r, (out + proud - wide / 2.0) * side)  # its outer face where the car's own was
			add_child(hub)
			var spin := Node3D.new()
			spin.set_meta("r", r)
			spin.set_meta("front", i == 1)
			hub.add_child(spin)
			wheel_nodes.append(spin)
			_wheel(spin, r, side, looks[i], wide)
		if open:  # the axles show
			box(self, Vector3(0.07, 0.07, shape.width - 0.2), Vector3(w.x, w.z * float(looks[i].scale), 0), Color("6a6e78"))


func _wheel(spin: Node3D, r: float, side: float, look: Dictionary, wide: float) -> void:
	var tyre: String = look.tyre
	var half := wide / 2.0
	var n := 20
	var tread := CarShape.Faces.new()
	var disc := CarShape.Faces.new()
	for k in n:
		var a := Vector2.from_angle(TAU * k / n) * r
		var b := Vector2.from_angle(TAU * (k + 1) / n) * r
		tread.quad(Vector3(a.x, a.y, half), Vector3(a.x, a.y, -half), Vector3(b.x, b.y, -half), Vector3(b.x, b.y, half), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1))
		for z in [-1.0, 1.0]:
			var mid := Vector3(0, 0, z * half)
			disc.quad(mid, Vector3(a.x, a.y, z * half), Vector3(b.x, b.y, z * half), mid,
				Vector2(0.5, 0.5), Vector2(0.5 + a.x / r / 2, 0.5 - a.y / r / 2), Vector2(0.5 + b.x / r / 2, 0.5 - b.y / r / 2), Vector2(0.5, 0.5))
	var mesh := ArrayMesh.new()
	tread.into(mesh)
	disc.into(mesh)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.set_surface_override_material(0, material(_tread()))
	m.set_surface_override_material(1, material(WheelArt.back(tyre)))
	spin.add_child(m)
	var face := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * r * 2.0
	face.mesh = q
	face.position.z = side * (half + 0.006)
	if side < 0.0:
		face.rotation.y = PI
	face.material_override = material(WheelArt.front(look.style, tyre, look.colour, false, look.bolts), Color.WHITE, true)
	spin.add_child(face)


static func _tread() -> Texture2D:
	if _tread_tex == null:
		var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		img.fill(Color("202126"))
		for i in 8:
			img.set_pixel(i, 1 + i % 2, Color("101014"))
			img.set_pixel(i, 5 + i % 2, Color("101014"))
			img.set_pixel(i, 3, Color("2c2e35"))
		_tread_tex = ImageTexture.create_from_image(img)
	return _tread_tex


# --- what the player bolts on ------------------------------------------------------------------

func _wing() -> void:
	if livery.wing == "none" or nose_only:
		return
	var c := livery.colour("body").darkened(0.1)
	var at := Vector3(shape.deck.x, shape.deck.y, 0)
	var w := shape.half_at(at.x, at.y * 0.8) * 2.0
	match livery.wing:
		"lip":
			box(body, Vector3(0.22, 0.05, w * 0.82), at + Vector3(-0.06, 0.05, 0), c)
		"gt":
			box(body, Vector3(0.36, 0.04, w * 0.92), at + Vector3(0, 0.36, 0), c)
			for s in [-1.0, 1.0]:
				box(body, Vector3(0.4, 0.2, 0.03), at + Vector3(0, 0.33, s * w * 0.46), c.darkened(0.3))
				box(body, Vector3(0.1, 0.38, 0.03), at + Vector3(0.04, 0.17, s * w * 0.25), Color("2a2c34"))
		_:
			box(body, Vector3(0.62, 0.05, w * 0.8), at + Vector3(-0.1, 0.62, 0), c)
			for s in [-1.0, 1.0]:
				box(body, Vector3(0.7, 0.34, 0.03), at + Vector3(-0.1, 0.52, s * w * 0.4), c.darkened(0.3))
				tube(body, at + Vector3(0.1, 0, s * w * 0.2), at + Vector3(-0.1, 0.6, s * w * 0.2), 0.025, Color("b8b8c0"))
	pieces.append("wing:" + livery.wing)


func _scoop() -> void:
	if livery.scoop == "none":
		return
	var small := livery.scoop == "small"
	var size := Vector3(0.42, 0.11, 0.4) if small else Vector3(0.95, 0.14, 0.6)
	var at := Vector3(minf(shape.hood.x, shape.length / 2.0 - size.x * 0.8), 0, 0)
	at.y = minf(shape.top_at(at.x + size.x / 2.0), shape.top_at(at.x - size.x / 2.0)) + size.y / 2.0 - 0.01
	box(body, size, at, livery.colour("body").darkened(0.08))
	box(body, Vector3(0.02, size.y * 0.6, size.z * 0.8), at + Vector3(size.x / 2.0 + 0.005, 0.0, 0), Color("08080c"))
	pieces.append("scoop:" + livery.scoop)


func _kit() -> void:
	var c := livery.colour("body").darkened(0.12)
	if livery.kit == "widebody":
		for w in shape.wheels:
			for s in [-1.0, 1.0]:
				_flare(w, s, c)
		pieces.append("kit:widebody")
	elif livery.kit == "drag_lite":
		var x0 := shape.wheels[0].x + shape.wheels[0].z * 1.1
		var x1 := shape.wheels[1].x - shape.wheels[1].z * 1.1
		for s in [-1.0, 1.0]:
			box(body, Vector3(x1 - x0, 0.13, 0.05), Vector3((x0 + x1) / 2.0, maxf(shape.rocker - 0.02, 0.12), s * shape.half_at(0.0, 0.3)), c.darkened(0.25))
		pieces.append("kit:drag_lite")


## A wide arch round wheel `w`, standing out from the body.
func _flare(w: Vector3, s: float, c: Color) -> void:
	var k := CarShape.Faces.new()
	var r0 := w.z * 1.06
	var r1 := w.z * 1.3
	var z0: float = s * (shape.half_at(w.x, w.y + w.z) - 0.04)
	var z1: float = s * (shape.half_at(w.x, w.y + w.z * 0.6) + 0.1)
	var o := Vector3(w.x, w.y, 0)
	for i in 9:
		var a := Vector2.from_angle(-0.1 + (PI + 0.2) * (i if s > 0.0 else i + 1) / 9.0)
		var b := Vector2.from_angle(-0.1 + (PI + 0.2) * (i + 1 if s > 0.0 else i) / 9.0)
		k.quad(o + Vector3(b.x * r1, b.y * r1, z0), o + Vector3(a.x * r1, a.y * r1, z0), o + Vector3(a.x * r0, a.y * r0, z1), o + Vector3(b.x * r0, b.y * r0, z1))
	faces(body, k, material(null, c))


func _pipes() -> void:
	var chrome := Color("c0c2cc")
	match livery.exhaust:
		"side":
			var x0 := shape.wheels[0].x + shape.wheels[0].z * 1.15
			var x1 := shape.wheels[1].x - shape.wheels[1].z * 1.2
			for s in [-1.0, 1.0]:
				var z: float = s * (shape.half_at(0.0, 0.3) + 0.03)
				tube(body, Vector3(x0, shape.rocker, z), Vector3(x1, shape.rocker + 0.03, z), 0.045, chrome)
			pieces.append("exhaust:side")
		"zoomies":
			var y := shape.wheels[1].y
			for s in [-1.0, 1.0]:
				for k in 4:
					var x := shape.wheels[1].x - shape.wheels[1].z - 0.1 - k * 0.13
					var z: float = s * shape.half_at(x, y + 0.2)
					tube(body, Vector3(x, y + 0.15, z - s * 0.04), Vector3(x - 0.16, y + 0.55, z + s * 0.16), 0.032, chrome)
			pieces.append("exhaust:zoomies")
		_:
			for s in [-1.0, 1.0]:
				var z: float = s * shape.width * 0.27
				var y := shape.bottom_at(-shape.length / 2.0 + 0.15) + 0.02
				tube(body, Vector3(-shape.length / 2.0 - 0.03, y, z), Vector3(-shape.length / 2.0 + 0.25, y, z), 0.035, chrome)


func _tail_flame() -> void:
	_flame = box(body, Vector3(0.5, 0.07, 0.07), Vector3(-shape.length / 2.0 - 0.3, 0.2, shape.width * 0.27), Color("8fd4ff"))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("8fd4ff")
	_flame.material_override = m
	_flame.visible = false
