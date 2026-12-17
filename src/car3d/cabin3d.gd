class_name Cabin3D
extends Solid3D
## The inside of a car around the driver's eyes: dashboard with working instruments, a wheel that turns, a lever your hand
## goes to when you change gear, pillars, roof, doors, seats, the mirror and what hangs from it. What it is made of comes
## from the car (CockpitData) and from what its owner chose for it (Livery, cab_*). In the car's own space (CarShape).

const SEAT_Z := 0.21  ## of the car's width, from the middle
## Wheel styles: spokes (degrees, 0 = right, counter-clockwise), rim thickness, how deep the hub sits, flat foot.
const WHEELS := {
	"classic": {"spokes": [0, 180, 270], "thick": 0.011, "deep": 0.02}, "sport": {"spokes": [10, 170, 270], "thick": 0.016, "deep": 0.02},
	"deep": {"spokes": [0, 180, 270], "thick": 0.015, "deep": 0.075}, "race": {"spokes": [0, 180], "thick": 0.018, "deep": 0.03, "flat": true},
	"wood": {"spokes": [0, 180, 270], "thick": 0.013, "deep": 0.05, "c": "8a5428"}, "thin": {"spokes": [0, 180], "thick": 0.009, "deep": 0.01},
	"four": {"spokes": [20, 160, 230, 310], "thick": 0.015, "deep": 0.02},
}
const KIND_WHEEL := {"banjo": "thin", "two_spoke": "thin", "thin2": "thin", "thin3": "classic", "wood3": "wood", "sport3": "sport", "sport4": "four", "airbag3": "sport", "airbag4": "four",
	"flat3": "race", "suede": "deep", "deep3": "deep", "one_spoke": "thin", "butterfly": "race", "yoke": "race"}

var shape: CarShape
var c := {}
var livery: Livery
var look: DriverLook
## Where the driver's eyes are.
var eye := Vector3.ZERO
var side := -1.0
var gauges := GaugeFace.new()
var wheel := Node3D.new()
var lever := Node3D.new()
var charm: Node3D = null
var mirror: MeshInstance3D
## 0 = both hands on the wheel, 1 = one on the lever.
var reach := 0.0

var _gauge_view := SubViewport.new()
var _wheel_r := 0.18
var _hands: Array[Node3D] = []
var _arms: Array[MeshInstance3D] = []
var _knob := Vector3.ZERO
var _leds: Array[ShaderMaterial] = []
var _swing := Vector2.ZERO
var _swing_v := Vector2.ZERO
var _turn := 0.0
var _t := 0.0


## What is welded in ("roll_bar", "roll_cage" or "tube_chassis"): you sit among it.
var frame := ""


static func make(model_id: String, l: Livery, p_look: DriverLook, mirror_tex: Texture2D, p_frame := "") -> Cabin3D:
	var k := Cabin3D.new()
	k.frame = p_frame
	k.shape = CarShape.of(model_id)
	k.livery = l if l != null else CarThumb.factory_paint(model_id)
	k.look = p_look if p_look != null else DriverLook.new()
	k.c = CockpitData.of(model_id)
	k._build(mirror_tex)
	return k


func _trim() -> Color:
	return Color(livery.cab_trim) if livery.cab_trim != "" else (livery.colour("body") if c.face == "paint" else Color(c.face_c))


func _dash() -> Color:
	return Color(livery.cab_dash) if livery.cab_dash != "" else Color(c.dash)


func roofless() -> bool:
	return CarShape.ROOFLESS.has(shape.model_id)


func _build(mirror_tex: Texture2D) -> void:
	side = {"left": -1.0, "right": 1.0}.get(c.get("seat", "left"), 0.0)
	var roof := shape.height if not roofless() else shape.belt + 0.62
	eye = Vector3(maxf(shape.cabin_to - 1.0, shape.cabin_from + 0.45), roof - 0.23, side * SEAT_Z * shape.body_width)
	var dash := _dash()
	var trim := _trim()
	var lip := eye.x + 0.6
	var high := eye.y - 0.175
	var half := maxf(shape.half_at(lip, high), 0.36) - 0.03
	_dashboard(lip, high, half, dash, trim)
	_instruments(lip, high, dash)
	_steering()
	_lever(trim)
	_shell(half, dash, trim)
	_mirror(mirror_tex, dash)
	_hang()
	_extras(lip, high, half, trim)
	_driver()


func _dashboard(lip: float, high: float, half: float, dash: Color, trim: Color) -> void:
	var foot := maxf(shape.cabin_to + 0.12, lip + 0.2)
	var top := CarShape.Faces.new()
	top.quad(Vector3(lip, high, -half), Vector3(foot, high - 0.03, -half), Vector3(foot, high - 0.03, half), Vector3(lip, high, half), Vector2(0, 0), Vector2(0, 1), Vector2(4, 1), Vector2(4, 0))
	top.quad(Vector3(lip, high, half), Vector3(lip - 0.02, high - 0.035, half), Vector3(lip - 0.02, high - 0.035, -half), Vector3(lip, high, -half), Vector2(0, 0), Vector2(0, 0.2), Vector2(4, 0.2), Vector2(4, 0))
	faces(self, top, material(_stuff("plastic"), dash.lightened(0.06)))
	var front := CarShape.Faces.new()
	var y1 := high - 0.035
	var y2 := high - 0.2
	front.quad(Vector3(lip, y1, half), Vector3(lip + 0.03, y2, half), Vector3(lip + 0.03, y2, -half), Vector3(lip, y1, -half), Vector2(0, 0), Vector2(0, 1), Vector2(6, 1), Vector2(6, 0))
	faces(self, front, material(_stuff(c.face), trim))
	var low := CarShape.Faces.new()
	low.quad(Vector3(lip + 0.03, y2, half), Vector3(lip + 0.16, y2 - 0.4, half), Vector3(lip + 0.16, y2 - 0.4, -half), Vector3(lip + 0.03, y2, -half), Vector2(0, 0), Vector2(0, 2), Vector2(5, 2), Vector2(5, 0))
	faces(self, low, material(_stuff("plastic"), dash.darkened(0.3)))
	if c["with"].has("chrome_strip") or c.kind in ["fifties", "sixties"]:
		box(self, Vector3(0.012, 0.012, half * 2.0), Vector3(lip - 0.006, y1 - 0.01, 0), Color("d8dae2"))


func _instruments(lip: float, high: float, dash: Color) -> void:
	_gauge_view.size = Vector2i(GaugeFace.SIZE)
	_gauge_view.disable_3d = true
	_gauge_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	gauges.set_up(c, livery)
	_gauge_view.add_child(gauges)
	add_child(_gauge_view)
	var w := 0.37
	var h := w * GaugeFace.SIZE.y / GaugeFace.SIZE.x
	var at := Vector3(lip - 0.035, high + 0.022, eye.z)
	if GaugeFace.KINDS.get(c.get("dials"), "") == "centre" and c.kind != "nineties":
		at.z = eye.z * 0.6
	var q := card(self, Vector2(w, h), at, lamp(Color.WHITE, _gauge_view.get_texture()), -PI / 2)
	q.rotation = Vector3(0, -PI / 2, 0)
	q.rotate_object_local(Vector3.RIGHT, -0.28)
	# The cowl over them.
	var hood := dash.darkened(0.12)
	box(self, Vector3(0.13, 0.016, w + 0.07), at + Vector3(0.03, h / 2.0 + 0.012, 0), hood)
	box(self, Vector3(0.1, h + 0.02, w + 0.05), at + Vector3(0.075, -0.004, 0), hood.darkened(0.2))
	for s in [-1.0, 1.0]:
		box(self, Vector3(0.12, h + 0.03, 0.014), at + Vector3(0.03, 0, s * (w / 2.0 + 0.026)), hood)
	if c["with"].has("leds") or livery.cab_gauges == "race":
		for i in 9:
			var m := box(self, Vector3(0.008, 0.01, 0.018), at + Vector3(-0.045, h / 2.0 + 0.012, (i - 4) * 0.03), Color("1a2a1a"))
			_leds.append(m.material_override)


func _steering() -> void:
	var name: String = livery.cab_wheel if WHEELS.has(livery.cab_wheel) else KIND_WHEEL.get(c.wheel, "sport")
	var s: Dictionary = WHEELS[name]
	_wheel_r = clampf(float(c.r) / 440.0, 0.145, 0.185)
	if livery.cab_wheel != "own":
		_wheel_r = 0.165 if name in ["race", "deep"] else 0.18
	var rim := Color(s.get("c", c.wheel_c if livery.cab_wheel == "own" else "1a1a1e"))
	var pivot := Node3D.new()
	pivot.position = Vector3(eye.x + 0.43, eye.y - 0.172 - _wheel_r, eye.z)
	pivot.rotation.z = -0.36  # leans away from you at the top
	add_child(pivot)
	pivot.add_child(wheel)
	# The wheel lies in its own y-z plane: its axis points at the driver (-x).
	var r := ring(wheel, _wheel_r, s.thick, rim)
	r.rotation.z = PI / 2
	if s.get("flat", false):
		box(wheel, Vector3(s.thick * 2, s.thick * 2, _wheel_r * 1.1), Vector3(0, -_wheel_r * 0.86, 0), rim)
	box(wheel, Vector3(s.thick * 2.6, s.thick * 1.2, 0.02), Vector3(-0.003, _wheel_r, 0), Color(livery.cab_glow) if livery.cab_glow != "" else Color(c.accent))
	var hub := Vector3(s.deep, 0, 0)
	var metal := Color("8a8e98") if c.kind in ["sixties", "muscle", "race"] or livery.cab_wheel in ["deep", "race", "wood"] else Color("26262c")
	for a in s.spokes:
		var v := Vector3(0, sin(deg_to_rad(a)), cos(deg_to_rad(a))) * _wheel_r
		tube(wheel, hub, v, 0.012, metal)
	var boss := tube(wheel, hub + Vector3(0.02, 0, 0), hub - Vector3(0.018, 0, 0), 0.05 if c.wheel.begins_with("airbag") or c.wheel == "flat3" else 0.034, Color("1c1c22"))
	boss.name = "Boss"
	tube(wheel, hub - Vector3(0.018, 0, 0), hub - Vector3(0.022, 0, 0), 0.018, livery.colour("body"))
	tube(pivot, hub, Vector3(0.3, -0.02, 0), 0.026, Color("18181c"))


func _lever(trim: Color) -> void:
	var inwards := -side if side != 0.0 else 1.0
	var at := Vector3(eye.x + 0.36, eye.y - 0.62, eye.z + inwards * 0.29)
	lever.position = at
	add_child(lever)
	box(self, Vector3(0.5, 0.16, 0.2), at + Vector3(0.02, -0.06, 0), _dash().darkened(0.2))
	box(self, Vector3(0.14, 0.02, 0.12), at + Vector3(0, 0.025, 0), trim)
	ball(self, at + Vector3(0, 0.03, 0), 0.05, Color("141418"))
	_knob = Vector3(0.0, 0.25, 0.0)
	tube(lever, Vector3.ZERO, _knob, 0.009, Color("b8bcc6"))
	match livery.cab_knob:
		"eight":
			ball(lever, _knob, 0.03, Color("101014"))
			ball(lever, _knob + Vector3(-0.02, 0.012, 0), 0.015, Color("f0f0f0"))
		"skull":
			ball(lever, _knob, 0.03, Color("e8e4d4"))
			for z in [-0.011, 0.011]:
				ball(lever, _knob + Vector3(-0.024, 0.003, z), 0.008, Color("101014"))
			box(lever, Vector3(0.02, 0.016, 0.026), _knob + Vector3(-0.012, -0.027, 0), Color("d8d4c4"))
		"pistol":
			box(lever, Vector3(0.03, 0.12, 0.026), _knob + Vector3(0, 0.0, 0), Color("6a3a1c"))
			box(lever, Vector3(0.05, 0.02, 0.03), _knob + Vector3(0.01, 0.06, 0), Color("b8bcc6"))
		"ball":
			ball(lever, _knob, 0.027, livery.colour("body"))
		_:
			ball(lever, _knob, 0.026, Color("1c1c22") if c.kind not in ["sixties", "muscle"] else Color("7a4a24"))


## What is around you: pillars, roof, doors, the other seat, the back.
func _shell(half: float, dash: Color, trim: Color) -> void:
	var lining := Color("5a5650") if c.kind in ["fifties", "slab", "sixties"] else Color("2e3036")
	var foot := shape.cabin_to + 0.12
	var roof := shape.height - 0.05
	var head := clampf(eye.x + 0.34, shape.cabin_from + 0.4, foot - 0.12)
	var wide := maxf(shape.half_at(eye.x, shape.height * 0.97), half * 0.7) - 0.03
	var door := maxf(shape.half_at(eye.x, shape.belt), 0.4) - 0.04
	if roofless():
		roof = eye.y + 0.12
		head = foot - 0.18
		wide = half * 0.9
	for s in [-1.0, 1.0]:
		var low := Vector3(foot, minf(shape.belt, eye.y - 0.16), s * half)
		var up := Vector3(head, roof, s * wide)
		tube(self, low, up, 0.034, lining.darkened(0.15), 0.028)
		# The door: its sill at your elbow, and the panel under it.
		box(self, Vector3(foot - shape.cabin_from, 0.05, 0.08), Vector3((foot + shape.cabin_from) / 2.0, minf(shape.belt, eye.y - 0.2) - 0.02, s * door), dash)
		box(self, Vector3(foot - shape.cabin_from, 0.5, 0.03), Vector3((foot + shape.cabin_from) / 2.0, minf(shape.belt, eye.y - 0.2) - 0.28, s * (door - 0.01)), trim.darkened(0.15), _stuff("leather"))
		box(self, Vector3(0.14, 0.03, 0.05), Vector3(eye.x + 0.25, minf(shape.belt, eye.y - 0.2) - 0.14, s * (door - 0.05)), Color("b8bcc6"))
		# The mirror on the door.
		box(self, Vector3(0.06, 0.1, 0.17), Vector3(foot - 0.22, minf(shape.belt, eye.y - 0.16) + 0.06, s * (half + 0.17)), livery.colour("body").darkened(0.15))
		card(self, Vector2(0.15, 0.08), Vector3(foot - 0.252, minf(shape.belt, eye.y - 0.16) + 0.06, s * (half + 0.17)), lamp(Color("33465e")), -PI / 2)
		if not roofless():
			tube(self, Vector3(eye.x - 0.28, shape.belt, s * door), Vector3(eye.x - 0.32, roof, s * wide), 0.045, lining.darkened(0.1))
			tube(self, Vector3(shape.cabin_from, shape.belt, s * door), Vector3(shape.cabin_from + 0.35, roof, s * wide), 0.05, lining.darkened(0.1))
			box(self, Vector3(head - shape.cabin_from - 0.3, 0.05, 0.05), Vector3((head + shape.cabin_from + 0.3) / 2.0, roof, s * wide), lining.darkened(0.2))
	if not roofless():
		box(self, Vector3(head - shape.cabin_from - 0.25, 0.02, wide * 2.0), Vector3((head + shape.cabin_from + 0.25) / 2.0, roof + 0.025, 0), lining)
		for s in [-1.0, 1.0]:  # sun visors
			box(self, Vector3(0.11, 0.014, wide * 0.8), Vector3(head - 0.07, roof - 0.005, s * wide * 0.5), lining.lightened(0.12))
	else:
		tube(self, Vector3(head, roof, -wide), Vector3(head, roof, wide), 0.018, Color("c8ccd4"))
	box(self, Vector3(0.05, 0.035, wide * 2.0), Vector3(head, roof, 0), lining.darkened(0.25))
	# Seats, seen when you look round; the back wall and shelf.
	var seat := trim.darkened(0.25) if c.kind != "race" else Color("26262c")
	var places := [-eye.z] if side != 0.0 else [-0.5 * half, 0.5 * half]
	if shape.model_id != "vortek_rail":
		for z in places:
			box(self, Vector3(0.46, 0.14, 0.42), Vector3(eye.x + 0.02, eye.y - 0.78, z), seat, _stuff("leather"))
			box(self, Vector3(0.13, 0.62, 0.42), Vector3(eye.x - 0.26, eye.y - 0.42, z), seat, _stuff("leather"))
			box(self, Vector3(0.09, 0.15, 0.24), Vector3(eye.x - 0.27, eye.y - 0.03, z), seat.lightened(0.06))
	box(self, Vector3(0.06, 0.6, door * 2.0), Vector3(shape.cabin_from + 0.1, shape.belt - 0.36, 0), dash.darkened(0.3))
	box(self, Vector3(foot - shape.cabin_from, 0.02, door * 2.0), Vector3((foot + shape.cabin_from) / 2.0, 0.24, 0), Color("141418"))


func _mirror(tex: Texture2D, dash: Color) -> void:
	var at := Vector3(eye.x + 0.47, eye.y + 0.09, eye.z * 0.28)
	if roofless():
		at.y = eye.y + 0.05
	# Turned a little to the driver. The picture in a mirror is the wrong way round.
	var frame := Node3D.new()
	frame.position = at
	frame.rotation.y = clampf((at.z - eye.z) * 0.9, -0.3, 0.3)
	add_child(frame)
	box(frame, Vector3(0.03, 0.074, 0.252), Vector3(0.02, 0, 0), dash.darkened(0.3))
	mirror = card(frame, Vector2(0.24, 0.06), Vector3.ZERO, lamp(Color(0.9, 0.95, 1.0), tex), -PI / 2)
	mirror.scale.x = -1.0
	tube(self, at + Vector3(0.03, 0.03, 0), at + Vector3(0.08, 0.12, 0), 0.008, dash)


## What swings under the mirror.
func _hang() -> void:
	var what: String = livery.cab_charm
	if what == "own":
		what = "dice" if c["with"].has("dice") else ("tree" if c["with"].has("charm") else "none")
	if what == "none":
		return
	charm = Node3D.new()
	charm.position = (mirror.get_parent() as Node3D).position + Vector3(-0.01, -0.037, 0)
	add_child(charm)
	var cord := Color("d8d0c0")
	match what:
		"dice":
			for s in [-1.0, 1.0]:
				tube(charm, Vector3.ZERO, Vector3(0, -0.06 - (s + 1) * 0.008, s * 0.022), 0.0015, cord)
				var d := box(charm, Vector3.ONE * 0.034, Vector3(0, -0.078 - (s + 1) * 0.008, s * 0.024), Color.WHITE, _dots())
				d.rotation = Vector3(0.3 * s, 0.5, 0.2)
		"tree":
			tube(charm, Vector3.ZERO, Vector3(0, -0.04, 0), 0.0015, cord)
			for k in 3:
				tube(charm, Vector3(0, -0.085 + k * 0.016, 0), Vector3(0, -0.06 + k * 0.016, 0), 0.024 - k * 0.005, Color("2da84a"), 0.004)
			box(charm, Vector3(0.006, 0.014, 0.008), Vector3(0, -0.09, 0), Color("6a4426"))
		"disc":
			tube(charm, Vector3.ZERO, Vector3(0, -0.05, 0), 0.0015, cord)
			ball(charm, Vector3(0, -0.07, 0), 0.022, Color("c8e0f0"))
			box(charm, Vector3(0.046, 0.006, 0.046), Vector3(0, -0.07, 0), Color("8ab0d0"))
		"spanner":
			tube(charm, Vector3.ZERO, Vector3(0, -0.04, 0), 0.0015, cord)
			box(charm, Vector3(0.006, 0.06, 0.01), Vector3(0, -0.07, 0), Color("c8ccd4"))
			for y in [-0.038, -0.102]:
				box(charm, Vector3(0.007, 0.014, 0.024), Vector3(0, y, 0), Color("c8ccd4"))


func _extras(lip: float, high: float, half: float, trim: Color) -> void:
	var has: Array = c["with"]
	var mid := -eye.z * 0.25 if side != 0.0 else 0.25 * half
	var y := high - 0.085
	if has.has("screen") or has.has("wide_screen") or has.has("navi"):
		var w := 0.34 if has.has("wide_screen") else 0.21
		box(self, Vector3(0.02, 0.12, w), Vector3(lip - 0.015, high + 0.01, mid), Color("101014"))
		card(self, Vector2(w - 0.02, 0.1), Vector3(lip - 0.028, high + 0.01, mid), lamp(Color.WHITE, _map()), -PI / 2)
	elif has.has("radio") or has.has("cb"):
		box(self, Vector3(0.02, 0.05, 0.17), Vector3(lip - 0.006, y, mid), Color("18181c"))
		box(self, Vector3(0.004, 0.018, 0.08), Vector3(lip - 0.018, y + 0.008, mid), Color("c88a3a"))
		for s in [-1.0, 1.0]:
			tube(self, Vector3(lip, y, mid + s * 0.066), Vector3(lip - 0.028, y, mid + s * 0.066), 0.011, Color("c8ccd4"))
	for z in [half * 0.86, -half * 0.86, mid + 0.17, mid - 0.17]:
		if absf(z - eye.z) < 0.26 or absf(z) > half - 0.05:
			continue
		if has.has("round_vents") or c.kind == "super":
			tube(self, Vector3(lip + 0.02, y, z), Vector3(lip - 0.01, y, z), 0.036, Color("101014"))
			tube(self, Vector3(lip, y, z), Vector3(lip - 0.016, y, z), 0.012, trim.lightened(0.3))
		elif c.kind not in ["race", "fifties"]:
			for k in 3:
				box(self, Vector3(0.012, 0.007, 0.1), Vector3(lip, y - 0.014 + k * 0.014, z), Color("0e0e12"))
	if has.has("switches") or has.has("toggles") or has.has("cage"):
		for k in 5:
			tube(self, Vector3(lip, y - 0.045, mid - 0.08 + k * 0.04), Vector3(lip - 0.03, y - 0.032, mid - 0.08 + k * 0.04), 0.004, Color("d8dae2") if k != 0 else Color("e0302a"))
	var glow_c := Color(livery.cab_glow) if livery.cab_glow != "" else (Color(c.accent) if has.has("glow") else Color.TRANSPARENT)
	if glow_c.a > 0.0:
		var m := box(self, Vector3(0.006, 0.006, half * 1.96), Vector3(lip - 0.012, high - 0.042, 0), glow_c)
		m.material_override = lamp(glow_c)
	var caged := frame in ["roll_cage", "tube_chassis"]
	if frame == "roll_bar" and livery.cab_cage != "cage":
		var steel := Color("c03028")
		for s in [-1.0, 1.0]:
			tube(self, Vector3(eye.x - 0.35, 0.25, s * (half - 0.05)), Vector3(eye.x - 0.35, eye.y + 0.1, s * half * 0.8), 0.022, steel)
		tube(self, Vector3(eye.x - 0.35, eye.y + 0.1, -half * 0.8), Vector3(eye.x - 0.35, eye.y + 0.1, half * 0.8), 0.022, steel)
		tube(self, Vector3(eye.x - 0.35, 0.3, -half * 0.9), Vector3(eye.x - 0.35, eye.y + 0.08, half * 0.75), 0.018, steel)
	if caged or livery.cab_cage == "cage" or (livery.cab_cage == "own" and (has.has("cage") or c.kind == "race") and not roofless()):
		var bar := Color("c8ccd4") if c.kind != "race" else livery.colour("stripe_color")
		for s in [-1.0, 1.0]:
			var z: float = s * (half - 0.05)
			tube(self, Vector3(eye.x + 0.5, 0.25, z), Vector3(eye.x + 0.44, eye.y + 0.08, z * 0.86), 0.02, bar)
			tube(self, Vector3(eye.x + 0.44, eye.y + 0.08, z * 0.86), Vector3(eye.x - 0.35, eye.y + 0.12, z * 0.84), 0.02, bar)
			tube(self, Vector3(eye.x - 0.35, 0.25, z), Vector3(eye.x - 0.35, eye.y + 0.12, z * 0.84), 0.022, bar)
			tube(self, Vector3(eye.x + 0.47, eye.y - 0.5, z), Vector3(eye.x - 0.35, eye.y - 0.28, z), 0.018, bar)
		tube(self, Vector3(eye.x - 0.35, eye.y + 0.12, -half * 0.8), Vector3(eye.x - 0.35, eye.y + 0.12, half * 0.8), 0.022, bar)
		tube(self, Vector3(eye.x - 0.35, 0.3, -half * 0.9), Vector3(eye.x - 0.35, eye.y + 0.1, half * 0.8), 0.018, bar)


## Your hands and forearms, in your own suit.
func _driver() -> void:
	var suit := Color(look.suit)
	var glove := Color("26262c") if suit.get_luminance() > 0.2 else Color("b8b8c0")
	for s in [-1.0, 1.0]:
		var h := Node3D.new()
		add_child(h)
		box(h, Vector3(0.055, 0.075, 0.05), Vector3.ZERO, glove)
		box(h, Vector3(0.05, 0.016, 0.052), Vector3(-0.008, 0.02, 0), glove.lightened(0.15))
		box(h, Vector3(0.05, 0.016, 0.052), Vector3(-0.008, -0.012, 0), glove.lightened(0.1))
		_hands.append(h)
		_arms.append(tube(self, Vector3.ZERO, Vector3.ONE, 0.05, suit, 0.034))


# --- moving ------------------------------------------------------------------------------------

## A step of the inside's own life. `push` is the car's acceleration (m/s²), `sway` how hard it shakes sideways.
func advance(run: DragRun, revs: float, speed_mps: float, push: float, sway: float, dt: float) -> void:
	_t += dt
	gauges.run = run
	if run != null:
		var car := run.car
		gauges.set_needle("rpm", revs / gauges.rpm_top(), dt * 1.6)
		gauges.set_needle("mph", speed_mps * Timeslip.MPS_TO_MPH / GaugeFace.TOP_MPH, dt)
		gauges.set_needle("boost", clampf(car.spec.boost_in(revs, car.gear) / 30.0, 0.0, 1.0) if car.spec.boost_psi > 0.0 else 0.0, dt)
		gauges.set_needle("nos", car.nos_remaining_s / maxf(car.spec.nos_capacity_s, 0.001), dt)
		reach = move_toward(reach, 1.0 if car.is_shifting else 0.0, dt * (14.0 if car.is_shifting else 5.0))
		var share := revs / maxf(car.spec.shift_light_rpm, 1.0)
		for i in _leds.size():
			var on := share > 0.62 + i * 0.043
			_leds[i].set_shader_parameter("lit", on)
			_leds[i].set_shader_parameter("flat_c", (Color("3cff6a") if i < 4 else (Color("ffb020") if i < 7 else Color("ff3030"))) if on else Color("1a2420"))
	# You hold it straight, with small corrections, more of them when the tyres let go.
	var want := sin(_t * 2.3) * 0.02 + sin(_t * 7.1) * 0.015 + sway
	_turn = lerpf(_turn, want, minf(1.0, dt * 9.0))
	wheel.rotation.x = _turn
	lever.rotation.z = (0.16 if run != null and run.car.gear % 2 == 0 else -0.16) * (1.0 - 0.6 * reach)
	lever.rotation.x = sin(_t * 60.0) * 0.006
	_place_hands()
	if charm != null:  # a weight on a string
		var pull := Vector2(-push * 0.06, sway * 4.0)
		_swing_v += ((pull - _swing) * 60.0 - _swing_v * 2.2) * dt
		_swing = (_swing + _swing_v * dt).limit_length(1.1)
		charm.rotation = Vector3(_swing.y, sin(_t * 0.6) * 0.5, _swing.x)


func _place_hands() -> void:
	var grab := lever.transform * _knob
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var rim: Vector3 = wheel.get_parent().transform * (wheel.transform * Vector3(-0.004, sin(0.5) * _wheel_r, s * cos(0.5) * _wheel_r))
		var at := rim
		var shifts := s == (-side if side != 0.0 else 1.0)
		if shifts:
			var k := smoothstep(0.0, 1.0, reach)
			at = rim.lerp(grab + Vector3(-0.02, 0.01, 0), k) + Vector3(-0.03, 0.02, 0) * sin(k * PI)
		_hands[i].position = at
		_hands[i].rotation = Vector3(0.25 * s, 0, 0.35)
		var elbow := Vector3(eye.x - 0.02, eye.y - 0.56, eye.z + s * 0.3)
		stretch(_arms[i], elbow, at + Vector3(-0.03, -0.03, 0))


# --- what it is made of ---------------------------------------------------------------------------

static var _stuffs := {}


## A small tile of a material in grey, to be coloured.
static func _stuff(what: String) -> Texture2D:
	if _stuffs.has(what):
		return _stuffs[what]
	var img := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	var dice := RandomNumberGenerator.new()
	dice.seed = what.hash()
	for y in 16:
		for x in 32:
			var v := 1.0
			match what:
				"wood":
					v = 0.82 + 0.16 * sin(y * 1.7 + sin(x * 0.35) * 1.8) + dice.randf() * 0.06
				"brushed":
					v = 0.88 + dice.randf() * 0.04 + (0.08 if y % 3 == 0 else 0.0)
				"carbon":
					v = 0.75 if (x / 2 + y / 2) % 2 == 0 else 1.05
				"turned":
					v = 0.8 + 0.25 * absf(sin(Vector2(x % 8 - 4, y % 8 - 4).length() * 1.4))
				"leather":
					v = 0.9 if x % 16 == 0 else 0.97 + dice.randf() * 0.05
				"crackle":
					v = 0.85 + dice.randf() * 0.3
				"paint":
					v = 1.08 if y < 3 else 1.0
				_:
					v = 0.95 + dice.randf() * 0.08
			img.set_pixel(x, y, Color(v, v, v))
	_stuffs[what] = ImageTexture.create_from_image(img)
	return _stuffs[what]


static func _dots() -> Texture2D:
	if not _stuffs.has("dots"):
		var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
		img.fill(Color("f0f0f0"))
		for p in [Vector2i(2, 2), Vector2i(6, 6), Vector2i(2, 6), Vector2i(6, 2), Vector2i(4, 4)]:
			img.set_pixelv(p, Color("141018"))
		_stuffs["dots"] = ImageTexture.create_from_image(img)
	return _stuffs["dots"]


static func _map() -> Texture2D:
	if not _stuffs.has("map"):
		var img := Image.create(40, 20, false, Image.FORMAT_RGBA8)
		img.fill(Color("0c1a2a"))
		for r in [[0, 6, 40, 1], [0, 14, 40, 1], [9, 0, 1, 20], [27, 0, 1, 20]]:
			img.fill_rect(Rect2i(r[0], r[1], r[2], r[3]), Color("2a4a6a"))
		img.fill_rect(Rect2i(0, 10, 40, 2), Color("e0b020"))
		img.fill_rect(Rect2i(18, 9, 3, 4), Color("ff5a3a"))
		_stuffs["map"] = ImageTexture.create_from_image(img)
	return _stuffs["map"]
