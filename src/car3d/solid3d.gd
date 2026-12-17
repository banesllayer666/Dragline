class_name Solid3D
extends Node3D
## Something built of boxes, tubes and pixel pictures in the round, all in one look: no real lights, the shade comes from
## which way a face looks, in steps, so it sits beside the pixel art.

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D skin : filter_nearest, source_color, repeat_enable;
uniform sampler2D mask : filter_nearest, hint_default_transparent;
uniform bool has_mask = false;
uniform bool cut = false;
uniform bool lit = false;
uniform vec4 paint : source_color = vec4(1.0);
uniform vec4 roof : source_color = vec4(1.0);
uniform float roof_v = 0.0;
uniform vec4 flat_c : source_color = vec4(1.0);
uniform float light = 1.0;
uniform vec3 ambient = vec3(1.0);
uniform float glow = 0.0;
varying vec3 way;
void vertex() { way = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec4 s = texture(skin, UV) * flat_c;
	vec3 c = s.rgb;
	if (has_mask) {
		vec4 m = texture(mask, UV);
		c = mix(vec3(0.03, 0.03, 0.05), m.rgb * (UV.y < roof_v ? roof.rgb : paint.rgb), step(0.4, m.a));
		c = mix(c, s.rgb, s.a);
	} else if (cut) {
		if (s.a < 0.5) discard;
	} else {
		c = mix(vec3(0.02, 0.02, 0.03), s.rgb, step(0.4, s.a));
	}
	float d = 0.66 + 0.32 * max(way.y, 0.0) + 0.12 * abs(way.z) + 0.07 * way.x - 0.3 * max(-way.y, 0.0);
	d = floor(d * 14.0 + 0.5) / 14.0;
	float bright = max(c.r, max(c.g, c.b));
	float shines = step(0.82, bright) * step(0.4, c.r) * glow * (has_mask ? 1.0 : 0.0);
	ALBEDO = lit ? c : mix(c * d * light * 1.15 * ambient, c * 1.3, shines);
}
"""

static var _shader: Shader
static var _white: ImageTexture

## The light on it, its colour, and how hard its lamps shine (0..1).
var light := 1.0
var ambient := Color.WHITE
var glow := 1.0
var _mats: Array[ShaderMaterial] = []


static func shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	return _shader


static func blank() -> ImageTexture:
	if _white == null:
		var i := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		i.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(i)
	return _white


func material(tex: Texture2D, colour := Color.WHITE, cut := false, mask: Texture2D = null) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader()
	m.set_shader_parameter("skin", tex if tex != null else blank())
	m.set_shader_parameter("cut", cut)
	m.set_shader_parameter("flat_c", colour)
	if mask != null:
		m.set_shader_parameter("mask", mask)
		m.set_shader_parameter("has_mask", true)
	m.set_shader_parameter("light", light)
	m.set_shader_parameter("ambient", Vector3(ambient.r, ambient.g, ambient.b))
	m.set_shader_parameter("glow", glow)
	_mats.append(m)
	return m


## A colour that shines by itself: lamps, displays.
func lamp(colour: Color, tex: Texture2D = null, cut := false) -> ShaderMaterial:
	var m := material(tex, colour, cut)
	m.set_shader_parameter("lit", true)
	return m


func set_light(p_light: float, p_ambient: Color, p_glow: float) -> void:
	light = p_light
	ambient = p_ambient
	glow = p_glow
	for m in _mats:
		m.set_shader_parameter("light", light)
		m.set_shader_parameter("ambient", Vector3(ambient.r, ambient.g, ambient.b))
		m.set_shader_parameter("glow", glow)


func box(to: Node3D, size: Vector3, at: Vector3, colour: Color, tex: Texture2D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = at
	m.material_override = material(tex, colour)
	to.add_child(m)
	return m


func tube(to: Node3D, from: Vector3, until: Vector3, r: float, colour: Color, r2 := -1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r if r2 < 0.0 else r2
	c.bottom_radius = r
	c.height = 1.0
	c.radial_segments = 8
	c.rings = 1
	m.mesh = c
	m.material_override = material(null, colour)
	to.add_child(m)
	stretch(m, from, until)
	return m


## Lays a tube between two points.
static func stretch(m: MeshInstance3D, from: Vector3, until: Vector3) -> void:
	var along := until - from
	var long := maxf(along.length(), 0.001)
	var y := along / long
	var x := y.cross(Vector3(0.31, 0.22, 0.93)).normalized()
	m.transform = Transform3D(Basis(x, y * long, x.cross(y)), (from + until) / 2.0)


func ball(to: Node3D, at: Vector3, r: float, colour: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 8
	s.rings = 4
	m.mesh = s
	m.position = at
	m.material_override = material(null, colour)
	to.add_child(m)
	return m


func ring(to: Node3D, r: float, thick: float, colour: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = r - thick
	t.outer_radius = r + thick
	t.rings = 28
	t.ring_segments = 6
	m.mesh = t
	m.material_override = material(null, colour)
	to.add_child(m)
	return m


func faces(to: Node3D, k: CarShape.Faces, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	k.into(mesh)
	m.mesh = mesh
	m.material_override = mat
	to.add_child(m)
	return m


## A picture standing upright that looks along `yaw`.
func card(to: Node3D, size: Vector2, at: Vector3, mat: Material, yaw := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	m.mesh = q
	m.position = at
	m.rotation.y = yaw
	m.material_override = mat
	to.add_child(m)
	return m


static var _grey: ImageTexture


## What a mirror shows where there is nothing to see.
static func grey() -> ImageTexture:
	if _grey == null:
		var i := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		i.fill(Color("3a4658"))
		_grey = ImageTexture.create_from_image(i)
	return _grey
