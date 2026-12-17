class_name SeatStrip
extends Solid3D
## A venue's strip in the round, as the driver sees it (CockpitView): the road with its rubber and lines, what stands along
## it, the people at the start and the finish, the starting lights, the gantry, the venue's picture all the way round, and smoke.

const LANE_M := 3.7
const TREE_M := 9.0
const PUFFS := 48
## Pictures whose sides were faded for the side view: this much of each stays out of the round.
const FADED := {"dry_lake": 0.14}
const ROAD := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 road; uniform vec3 verge; uniform vec3 seam; uniform vec3 line;
uniform float left; uniform float right; uniform float finish; uniform float nose; uniform float day = 0.0; uniform vec2 ink = vec2(1.0); uniform vec2 bump = vec2(0.0);
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float dice(vec2 p) { return fract(sin(dot(mod(p, 977.0), vec2(12.9898, 78.233))) * 4375.85); }
float band(float d, float half_w, float soft) { return 1.0 - smoothstep(half_w, half_w + soft, d); }
void fragment() {
	float far = length(w - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(12.0, 70.0, far);
	float soft = 0.01 + far * 0.004;
	float n = mix(0.5, dice(floor(w.xz * 9.0)), near);
	float n2 = mix(0.5, dice(floor(w.xz * vec2(0.7, 1.3)) + 31.0), 1.0 - smoothstep(40.0, 160.0, far));
	vec3 grass = verge * (0.72 + 0.34 * n + 0.2 * n2) * (mod(w.x, 16.0) < 8.0 ? 1.0 : 0.9);
	vec3 c = road * (0.9 + 0.14 * n + 0.12 * n2);
	c = mix(c, seam, band(abs(mod(w.x, 9.0) - 4.5), 0.04, soft) * 0.8);
	float lane = (fract(w.z / 3.7 + 0.5) - 0.5) * 3.7;
	float rubber = band(abs(abs(lane) - 0.72), 0.17, 0.06) * (1.0 - smoothstep(30.0, 110.0, w.x)) * step(-14.0, w.x);
	float other = min(abs(floor(w.z / 3.7 + 0.5)), 1.0);
	c = mix(c, vec3(0.05, 0.05, 0.06), min(rubber * 0.62 * mix(ink.x, ink.y, other), 0.95));
	float sunk = mix(bump.x, bump.y, other);
	c *= 1.0 - 0.45 * step(0.5, sunk) * step(sunk, w.x) * step(w.x, sunk + 2.5);
	float dash = step(mod(w.x, 7.0), 3.2);
	float outer = step(abs(w.z - left), 0.3) + step(abs(w.z - right), 0.3);
	c = mix(c, line, band(abs(1.85 - abs(lane)), 0.05, soft) * max(dash, min(outer, 1.0)) * 0.9);
	c = mix(c, vec3(0.95), band(abs(w.x - 0.1), 0.09, soft));
	c = mix(c, vec3(0.7, 0.7, 0.2), band(abs(w.x + 0.35), 0.03, soft));
	vec2 k = floor(vec2((w.x - finish) / 0.7, w.z / 0.7));
	float check = step(0.0, w.x - finish) * step(w.x - finish, 2.1);
	c = mix(c, vec3(mod(k.x + k.y, 2.0) < 0.5 ? 0.92 : 0.08), check);
	c = mix(grass, c, step(left, w.z) * step(w.z, right));
	float ahead = w.x - nose;
	float beam = smoothstep(0.5, 6.0, ahead) * (1.0 - smoothstep(18.0, 75.0, ahead)) * (1.0 - smoothstep(0.1, 1.0, abs(w.z) / (2.2 + max(ahead, 0.0) * 0.16)));
	float night = mix(0.6 + 0.35 * (1.0 - smoothstep(0.0, 45.0, w.x)), 1.0, day);
	ALBEDO = c * (night + beam * vec3(0.75, 0.7, 0.55));
}
"""

static var _road_shader: Shader
static var _tiles := {}

var venue_id := ""
var _road := ShaderMaterial.new()
var _sky := Solid3D.new()
## lamp id -> [colour, its bulbs' materials, their halos]
var _lamps := {}
var _puffs: Array[MeshInstance3D] = []
var _life := PackedFloat32Array()
var _drift := PackedFloat32Array()
var _next := 0
var _owed := {}
var _flag := false


## `sides`: lanes to the left (negative) and right of yours.
static func make(venue: String, finish: float, sides: Vector2, flag := false) -> SeatStrip:
	var s := SeatStrip.new()
	s.venue_id = venue
	s._flag = flag
	s._build(finish, (sides.x - 0.5) * LANE_M, (sides.y + 0.5) * LANE_M, sides)
	return s


func _build(finish: float, left: float, right: float, sides: Vector2) -> void:
	var s := Surface.of(venue_id)
	if _road_shader == null:
		_road_shader = Shader.new()
		_road_shader.code = ROAD
	_road.shader = _road_shader
	for k in ["road", "verge", "seam", "line"]:
		var c := Color(s[k])
		_road.set_shader_parameter(k, Vector3(c.r, c.g, c.b))
	_road.set_shader_parameter("left", left)
	_road.set_shader_parameter("right", right)
	_road.set_shader_parameter("finish", finish)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(maxf(1900.0, finish + 1100.0), 500)
	ground.mesh = plane
	ground.position = Vector3(plane.size.x / 2.0 - 150.0, 0, 0)
	ground.material_override = _road
	add_child(ground)
	_build_sky()
	_build_edges(s, left - 1.1, right + 1.1)
	if venue_id != TestGround.ID:
		_build_people(left - 2.6, right + 2.6, finish)
		if RoadStrip.by_day(venue_id):
			_road.set_shader_parameter("day", 1.0)
	else:
		_road.set_shader_parameter("day", TestGround.light(Session.phase()))
	_build_tree(LANE_M * (0.5 if sides.y > 0.0 else -0.5))
	_build_finish(left - 0.8, right + 0.8, finish)
	for b in TrackView.BOARDS:
		if b[0] <= finish + 1.0:
			_board(Vector3(b[0], 0, right + 3.0), b[1])
	for i in PUFFS:
		var m := card(self, Vector2.ONE, Vector3(0, -20, 0), _smoke_material())
		m.visible = false
		_puffs.append(m)
	_life.resize(PUFFS)
	_drift.resize(PUFFS)


## How dark the rubber is in your lane (x) and in the others (y), and where each has a bump (0 = none).
func set_lanes(ink: Vector2, bump: Vector2) -> void:
	_road.set_shader_parameter("ink", ink)
	_road.set_shader_parameter("bump", bump)


## `nose`: where your headlights start; `eye_x`: the sky goes with you.
func advance(nose: float, eye_x: float, dt: float) -> void:
	_road.set_shader_parameter("nose", nose)
	_sky.position.x = eye_x
	for i in PUFFS:
		if _life[i] <= 0.0:
			_puffs[i].visible = false
			continue
		_life[i] -= dt
		var p := _puffs[i]
		p.visible = true
		p.position += Vector3(-0.6, 0.7, _drift[i]) * dt
		p.scale = Vector3.ONE * (0.4 + (1.3 - _life[i]) * 1.5)
		p.material_override.albedo_color.a = clampf(_life[i] * 0.45, 0.0, 0.45)


## Tyre smoke from `who`, at most so many puffs a second.
func puff(who: int, at: Vector3, dt: float) -> void:
	_owed[who] = float(_owed.get(who, 0.0)) + dt * 24.0
	if _owed[who] < 1.0:
		return
	_owed[who] = 0.0
	_puffs[_next].position = at
	_life[_next] = 1.3
	_drift[_next] = randf_range(-0.6, 0.6)
	_next = (_next + 1) % PUFFS


func smoke_count() -> int:
	var n := 0
	for l in _life:
		n += int(l > 0.0)
	return n


func light_up(lit: Array[String]) -> void:
	for id in _lamps:
		var l: Array = _lamps[id]
		var on := lit.has(id)
		for m in l[1]:
			m.set_shader_parameter("flat_c", l[0] if on else l[0].darkened(0.8))
			m.set_shader_parameter("lit", on)
		for halo in l[2]:
			halo.visible = on


## The venue's picture all the way round, every other copy turned so the joins meet.
func _build_sky() -> void:
	add_child(_sky)
	var tex := ArtLibrary.backdrop(venue_id)
	var far := 560.0
	var top := _sky.card(_sky, Vector2.ONE * 4000.0, Vector3(0, 420, 0), _sky.lamp(BackdropView.SKY_TOP))
	top.rotation.x = PI / 2
	if tex == null:
		return
	var tall := far * PI / 2.0 * tex.get_height() / tex.get_width()
	var low := -tall * (1.0 - BackdropView.GROUND_AT) + 3.0
	var f := CarShape.Faces.new()
	var skip := float(FADED.get(venue_id, 0.0))
	for q in 4:
		for k in 6:
			var a0 := (q + k / 6.0) * PI / 2.0 - PI / 4.0
			var a1 := (q + (k + 1) / 6.0) * PI / 2.0 - PI / 4.0
			var u0 := k / 6.0 if q % 2 == 0 else 1.0 - k / 6.0
			var u1 := (k + 1) / 6.0 if q % 2 == 0 else 1.0 - (k + 1) / 6.0
			var p0 := Vector3(cos(a0) * far, low, sin(a0) * far)
			var p1 := Vector3(cos(a1) * far, low, sin(a1) * far)
			var up := Vector3(0, tall, 0)
			f.quad(p0, p0 + up, p1 + up, p1, Vector2(lerpf(skip, 1.0 - skip, u0), 0.998), Vector2(lerpf(skip, 1.0 - skip, u0), 0.002), Vector2(lerpf(skip, 1.0 - skip, u1), 0.002), Vector2(lerpf(skip, 1.0 - skip, u1), 0.998))
	_sky.faces(_sky, f, _sky.lamp(Color.WHITE, tex))


func _build_edges(s: Dictionary, left: float, right: float) -> void:
	var post := Color(s.post)
	var long := 900.0
	var mid := long / 2.0 - 40.0
	for z in [left, right]:
		match s.edge:
			"wall":
				var f := CarShape.Faces.new()
				var d := 0.18 * signf(z)
				f.quad(Vector3(-40, 0, z), Vector3(-40, 0.85, z), Vector3(long, 0.85, z), Vector3(long, 0, z), Vector2(0, 1), Vector2(0, 0), Vector2(long / 6.0, 0), Vector2(long / 6.0, 1))
				f.quad(Vector3(-40, 0.85, z), Vector3(-40, 0.85, z + d), Vector3(long, 0.85, z + d), Vector3(long, 0.85, z), Vector2(0, 0), Vector2(0, 0.1), Vector2(long / 6.0, 0.1), Vector2(long / 6.0, 0))
				faces(self, f, material(_wall_tile(), Color(0.7, 0.7, 0.74)))
			"kerb":
				box(self, Vector3(long, 0.14, 0.3), Vector3(mid, 0.07, z), post.darkened(0.35))
			"none":
				pass
			_:
				box(self, Vector3(long, 0.12 if s.edge == "rail" else 0.05, 0.04), Vector3(mid, 0.72, z), post.darkened(0.15))
				box(self, Vector3(long, 0.05, 0.04), Vector3(mid, 0.4, z), post.darkened(0.3))
		var posts := CarShape.Faces.new()
		for k in 60:
			_post(posts, Vector3(k * 12.0 - 24.0, 0, z), 0.95, 0.1)
		faces(self, posts, material(null, post.darkened(0.35)))
		var poles := CarShape.Faces.new()
		var bulbs := CarShape.Faces.new()
		for k in 18:  # lamp posts, for the speed of it
			var x := k * 38.0 + 14.0
			var out: float = z + 2.4 * signf(z)
			_post(poles, Vector3(x, 0, out), 6.4, 0.13)
			poles.quad(Vector3(x, 6.4, out), Vector3(x, 6.5, out), Vector3(x, 6.5, out - signf(z) * 1.5), Vector3(x, 6.4, out - signf(z) * 1.5))
			bulbs.quad(Vector3(x - 0.2, 6.38, out - signf(z) * 0.9), Vector3(x - 0.2, 6.5, out - signf(z) * 0.9), Vector3(x - 0.2, 6.5, out - signf(z) * 1.6), Vector3(x - 0.2, 6.38, out - signf(z) * 1.6))
			bulbs.quad(Vector3(x - 0.2, 6.38, out - signf(z) * 0.9), Vector3(x + 0.2, 6.38, out - signf(z) * 0.9), Vector3(x + 0.2, 6.38, out - signf(z) * 1.6), Vector3(x - 0.2, 6.38, out - signf(z) * 1.6))
		faces(self, poles, material(null, Color("3a3e4a")))
		faces(self, bulbs, lamp(Color("fff0c0")))


## Two crossed faces make a post.
static func _post(f: CarShape.Faces, at: Vector3, high: float, wide: float) -> void:
	var up := Vector3(0, high, 0)
	for d in [Vector3(0, 0, wide / 2.0), Vector3(wide / 2.0, 0, 0)]:
		f.quad(at - d, at - d + up, at + d + up, at + d)


func _build_people(left: float, right: float, finish: float) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = venue_id.hash()
	var spots: Array[Vector2] = []
	for k in 15:
		for s in [left, right]:
			spots.append(Vector2(-3.0 + k * 2.3 + dice.randf_range(-0.7, 0.7), s + signf(s) * dice.randf_range(0.0, 1.8)))
	for k in 8:
		spots.append(Vector2(finish - 8.0 + k * 3.0, left - 0.6 if k % 2 == 0 else right + 0.6))
	for i in spots.size():
		_person(People.onlooker(i * 5 + 3 if (i * 5 + 3) % People.CROWD != People.FLAG else i), Vector3(spots[i].x, 0, spots[i].y), dice.randf_range(0.94, 1.04))


func _person(tex: Texture2D, at: Vector3, k := 1.0) -> void:
	if tex == null:
		return
	var p := Sprite3D.new()
	p.texture = tex
	p.pixel_size = 1.76 * k / tex.get_height()
	p.offset = Vector2(0, tex.get_height() / 2.0)
	p.position = at
	p.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	p.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	p.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	p.modulate = Color(0.82, 0.82, 0.9)
	add_child(p)


func _build_tree(z: float) -> void:
	var where := WorldData.venue(venue_id)
	var x := TREE_M
	if _flag or where != null and where.flag_start:  # somebody with a flag instead
		_person(People.onlooker(People.FLAG), Vector3(x, 0, z))
		return
	box(self, Vector3(0.1, 2.3, 0.1), Vector3(x, 1.15, z), Color("5a5e6a"))
	box(self, Vector3(0.12, 1.7, 0.5), Vector3(x - 0.04, 1.6, z), Color("1e202a"))
	box(self, Vector3(0.7, 0.25, 0.7), Vector3(x, 0.12, z), Color("c8a030"))
	var rows := [["stage", "fff3c0"], ["amber1", "ffb020"], ["amber2", "ffb020"], ["amber3", "ffb020"], ["green", "3cff6a"], ["red", "ff3030"]]
	for i in rows.size():
		var c := Color(rows[i][1])
		var bulbs := []
		var halos := []
		for dz in [-0.12, 0.12]:
			var at := Vector3(x - 0.1, 2.28 - i * 0.26, z + dz)
			bulbs.append(ball(self, at, 0.085, c.darkened(0.8)).material_override)
			var halo := card(self, Vector2(0.5, 0.5), at - Vector3(0.1, 0, 0), _halo_material(c), -PI / 2)
			halo.visible = false
			halos.append(halo)
		_lamps[rows[i][0]] = [c, bulbs, halos]


func _build_finish(left: float, right: float, x: float) -> void:
	for z in [left, right]:
		box(self, Vector3(0.22, 5.6, 0.22), Vector3(x, 2.8, z), Color("8a8f9e"))
	var white := CarShape.Faces.new()
	var black := CarShape.Faces.new()
	var n := 22
	var w := (right - left) / n
	for i in n:
		for k in 2:
			var a := Vector3(x, 4.62 + k * 0.45, left + i * w)
			(white if (i + k) % 2 == 0 else black).quad(a, a + Vector3(0, 0.45, 0), a + Vector3(0, 0.45, w), a + Vector3(0, 0, w))
	faces(self, white, lamp(Color("d8d8dc")))
	faces(self, black, material(null, Color("16161c")))
	for i in 5:
		box(self, Vector3(0.1, 0.12, 0.3), Vector3(x - 0.15, 4.5, left + (i + 0.5) * (right - left) / 5.0), Color.WHITE).material_override = lamp(Color("fff0c0"))


func _board(at: Vector3, text: String) -> void:
	box(self, Vector3(0.1, 3.0, 0.1), at + Vector3(0, 1.5, 0), Color("2a2c34"))
	box(self, Vector3(0.08, 1.1, 2.1), at + Vector3(0, 2.6, 0), TrackView.C_BOARD)
	var l := Label3D.new()
	l.text = text
	l.font = PixelSkin.font("strong")
	l.font_size = 32
	l.pixel_size = 0.022
	l.outline_size = 0
	l.modulate = TrackView.C_BOARD_TEXT
	l.position = at + Vector3(-0.06, 2.6, 0)
	l.rotation.y = -PI / 2
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	add_child(l)


static func _wall_tile() -> Texture2D:
	if not _tiles.has("wall"):
		var img := Image.create(64, 12, false, Image.FORMAT_RGBA8)
		img.fill(Color("a8acb4"))
		for r in [[0, 0, 64, 2, "d0d4da"], [0, 10, 64, 2, "6a6e78"], [0, 0, 1, 12, "5a5e68"], [32, 4, 24, 4, "c04038"]]:
			img.fill_rect(Rect2i(r[0], r[1], r[2], r[3]), Color(r[4]))
		_tiles["wall"] = ImageTexture.create_from_image(img)
	return _tiles["wall"]


func _halo_material(c: Color) -> StandardMaterial3D:
	if not _tiles.has("glow"):
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 16:
				img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - Vector2(x - 7.5, y - 7.5).length() / 8.0, 0.0, 1.0)))
		_tiles["glow"] = ImageTexture.create_from_image(img)
	var m := _smoke_material()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	m.albedo_color = Color(c, 0.5)
	m.albedo_texture = _tiles["glow"]
	return m


func _smoke_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_color = Color(0.8, 0.8, 0.84, 0.0)
	return m
