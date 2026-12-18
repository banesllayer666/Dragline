class_name CarShape
extends RefCounted
## A car as a solid: a closed mesh as long and as tall as its side picture, as wide at every height as its front and
## rear pictures say, with wheel arches cut in, a top and an underside. Units are metres: x forwards, y up, z to the
## car's right; the middle of the car stands on the origin. Its skins are separate surfaces (see SKINS).

const PX := 24.0  ## art pixels a metre, as on the strip
const SKINS: PackedStringArray = ["right", "left", "front", "rear", "top", "under"]
const STEP := 2  ## art pixels between two ribs
const ROWS := 12
const ACROSS := 8
## Cars whose wheels stand outside the body: how wide the body is of the whole.
const OPEN := {"ashdown_wisp": 0.56, "ashdown_bluebird": 0.5, "vortek_rail": 0.4, "vortek_deuce": 0.6, "vortek_rattler": 0.62, "brennwald_duene": 0.7}
## No roof over the seats.
const ROOFLESS: PackedStringArray = ["ashdown_wisp", "ashdown_bluebird", "vortek_deuce", "kanzai_mame", "vortek_starliner", "ashdown_rogue",
	"vortek_bellaire", "brennwald_duene"]

static var _cache := {}

var model_id := ""
var mesh: ArrayMesh
## What you see of it from the driver's seat: everything before the windscreen.
var nose: ArrayMesh
## What stands out of the bonnet, if anything: Vector3(along, foot, top) a column.
var bump: Array[Vector3] = []
var size_px := Vector2i.ZERO
## Metres: whole length, height and width, and how wide the body is (less than `width` when the wheels stand outside).
var length := 4.4
var height := 1.4
var width := 1.8
var body_width := 1.8
## Rear and front wheel: x, y (metres) and radius.
var wheels: Array[Vector3] = []
var tyre_w := 0.24
## Along the body, one entry a pixel: its upper and lower edge in metres.
var top := PackedFloat32Array()
var bottom := PackedFloat32Array()
## The glasshouse: from where the rear window starts to where the windscreen ends (metres), and the height of its foot.
var cabin_from := -1.0
var cabin_to := 1.0
var belt := 0.9
var deck := Vector2.ZERO
var hood := Vector2.ZERO
var rocker := 0.2

var _front_w := PackedFloat32Array()
var _rear_w := PackedFloat32Array()
## The same before anything was evened out: where the pictures have something to show.
var _front_art := PackedFloat32Array()
var _rear_art := PackedFloat32Array()


static func of(id: String) -> CarShape:
	if not _cache.has(id):
		var s := CarShape.new()
		s.model_id = id if not ArtLibrary.car_layers(id).is_empty() else "vortek_stinger_gt"
		s._build()
		_cache[id] = s
	return _cache[id]


static func clear_cache() -> void:
	_cache.clear()


## Metres forward of the middle for column `px` of the side picture.
func x_of(px: float) -> float:
	return (px - size_px.x / 2.0) / PX


func y_of(px: float) -> float:
	return (size_px.y - px) / PX


## Half the body's width `up` metres above the road, `along` metres forward of the middle.
func half_at(along: float, up: float) -> float:
	var v := clampf(up / height, 0.0, 1.0) * (ROWS * 2)
	var i := mini(int(v), ROWS * 2 - 1)
	var f := lerpf(_front_w[i], _front_w[i + 1], v - i)
	var r := lerpf(_rear_w[i], _rear_w[i + 1], v - i)
	var k := smoothstep(-length * 0.3, length * 0.3, along)
	var w := lerpf(r, f, k) * body_width / 2.0
	var from_end := (length / 2.0 - absf(along)) / (length * 0.1)
	if from_end < 1.0:  # the corners are round, seen from above
		w *= 1.0 - 0.17 * pow(1.0 - maxf(from_end, 0.0), 2.0)
	return maxf(w, 0.04)


func top_at(along: float) -> float:
	return top[clampi(roundi(along * PX + size_px.x / 2.0), 0, top.size() - 1)]


func bottom_at(along: float) -> float:
	return bottom[clampi(roundi(along * PX + size_px.x / 2.0), 0, bottom.size() - 1)]


func _build() -> void:
	var img := CarThumb.image(model_id, Livery.new(), false)
	size_px = img.get_size()
	length = size_px.x / PX
	height = size_px.y / PX
	var front := _pair("res://art/fronts/%s/" % model_id)
	var rear := _pair("res://art/rears/%s/" % model_id)
	if front == null:
		front = rear
	if rear == null:
		rear = front
	var ratio := 1.3 if rear == null else float(rear.get_width()) / rear.get_height()
	width = minf(size_px.y * ratio, 26.0 + 0.19 * size_px.x) / PX
	body_width = width * float(OPEN.get(model_id, 1.0))
	_front_w = _outline(front, _front_art)
	_rear_w = _outline(rear, _rear_art)
	var a := ArtLibrary.car_anchors(model_id)
	for w in a.get("wheels", []):
		wheels.append(Vector3(x_of(w.x), y_of(w.y), w.z / PX))
	if wheels.size() != 2:
		var r := height * 0.25
		wheels = [Vector3(-length * 0.3, r, r), Vector3(length * 0.3, r, r)]
	tyre_w = 0.2 + wheels[0].z * 0.16
	_edges(img, a)
	deck = Vector2(x_of(a.deck.x), y_of(a.deck.y)) if a.has("deck") else Vector2(-length * 0.42, height * 0.7)
	hood = Vector2(x_of(a.hood.x), y_of(a.hood.y)) if a.has("hood") else Vector2(length * 0.3, height * 0.65)
	rocker = y_of(a.rocker_y) if a.has("rocker_y") else 0.2
	_find_bump()
	mesh = _mesh(-INF)
	nose = _mesh(cabin_to - 0.02)


## Shell and paint of a front or rear picture in one, or null.
static func _pair(dir: String) -> Image:
	if not ResourceLoader.exists(dir + "shell.png"):
		return null
	var shell := CarThumb._pixels(load(dir + "shell.png"))
	var paint := CarThumb._pixels(load(dir + "paint.png"))
	paint.blend_rect(shell, Rect2i(Vector2i.ZERO, shell.get_size()), Vector2i.ZERO)
	return paint


## How wide (0..1) the car is at ROWS * 2 + 1 heights, the road first: the run of pixels from the middle out, so a
## mirror on its stalk doesn't count, and above the belt never wider than below it.
func _outline(img: Image, art: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := ROWS * 2 + 1
	var open := OPEN.has(model_id)
	if img == null or open:
		for i in n:
			out.append(clampf(1.0 - maxf(0.0, i / float(n) - 0.6) * 0.6, 0.3, 1.0))
			art.append(out[-1] * float(OPEN.get(model_id, 1.0)) * 0.9)
		return out
	var w := img.get_width()
	var h := img.get_height()
	for i in n:
		var y := clampi(roundi((h - 1) * (1.0 - i / float(n - 1))), 0, h - 1)
		var best := 0
		for side in [-1, 1]:
			var run := 0
			var gap := 0
			while gap < 5 and run < w / 2:
				var c := img.get_pixel(clampi(w / 2 + side * run, 0, w - 1), y)
				gap = 0 if c.a > 0.4 else gap + 1
				run += 1
			best += run - gap
		out.append(clampf(best / float(w), 0.0, 1.0))
		art.append(out[-1])
	var most := 0.0
	for i in n:
		if i < ROWS:  # between the tyres you see under the car: the body is as wide as above
			out[i] = maxf(out[i], 0.93)
		if i <= ROWS:
			most = maxf(most, out[i])
		else:
			out[i] = minf(out[i], out[i - 1])
	for i in n:
		out[i] = clampf(out[i] / maxf(most, 0.1), 0.12, 1.0)
	return out


func _edges(img: Image, a: Dictionary) -> void:
	var sill: float = y_of(a.rocker_y) if a.has("rocker_y") else height * 0.18
	var glass: Image = a.get("glass")
	var lo := INF
	var hi := -INF
	var low_glass := 0.0
	for x in size_px.x:
		var t := 0
		while t < size_px.y - 1 and img.get_pixel(x, t).a < 0.5:
			t += 1
		var b := size_px.y - 1
		while b > t and img.get_pixel(x, b).a < 0.5:
			b -= 1
		var at := x_of(x + 0.5)
		var under := y_of(b + 1)
		for w in wheels:  # room for the wheels
			var d := absf(at - w.x)
			var r := w.z * 1.08
			if d < r:
				under = maxf(under, w.y + sqrt(r * r - d * d)) if not OPEN.has(model_id) else maxf(under, sill)
			elif d < r + 0.1:
				under = maxf(under, minf(sill, w.y))
		var over := y_of(t)
		top.append(over)
		bottom.append(minf(under, over - 0.04))
		if glass != null:
			for y in range(t, size_px.y / 2 + 2):
				if y < glass.get_height() and glass.get_pixel(x, y).a > 0.5:
					lo = minf(lo, at)
					hi = maxf(hi, at)
					low_glass = maxf(low_glass, y)
	if lo < hi:
		cabin_from = lo
		cabin_to = hi
		belt = y_of(low_glass)
	else:
		cabin_from = -length * 0.2
		cabin_to = length * 0.12
		belt = height * 0.66
	cabin_from = minf(cabin_from, cabin_to - 0.9)  # room to sit
	# One stray pixel isn't a bump.
	for x in range(1, top.size() - 1):
		if top[x] > top[x - 1] + 0.08 and top[x] > top[x + 1] + 0.08:
			top[x] = maxf(top[x - 1], top[x + 1])


## An engine or scoop on the bonnet is not as wide as the car: it comes off the body's outline.
func _find_bump() -> void:
	if OPEN.has(model_id) and model_id != "vortek_deuce":
		return
	var from := int((cabin_to + 0.1) * PX + size_px.x / 2.0)
	var until := int((length * 0.42) * PX + size_px.x / 2.0)
	if until - from < 12:
		return
	var y0 := belt + 0.05
	var y1 := minf(top[until], y0)
	for x in range(from, until):
		var level := lerpf(y0, y1, float(x - from) / (until - from))
		if top[x] > level + 0.12:
			bump.append(Vector3(x_of(x + 0.5), level - 0.03, top[x]))
			top[x] = level
	if bump.size() < 4:
		bump.clear()


class Faces:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector2Array()

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ta := Vector2.ZERO, tb := Vector2.ZERO, tc := Vector2.ZERO, td := Vector2.ZERO) -> void:
		var up := (c - a).cross(b - a)
		if up.length_squared() < 1e-10:
			up = (d - a).cross(c - a)
		up = up.normalized()
		v.append_array([a, b, c, a, c, d])
		t.append_array([ta, tb, tc, ta, tc, td])
		for i in 6:
			n.append(up)

	## Adds it to `mesh` as its next surface.
	func into(mesh: ArrayMesh) -> void:
		if v.is_empty():  # a van has no nose
			quad(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TEX_UV] = t
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _mesh(from: float) -> ArrayMesh:
	var skins := {}
	for s in SKINS:
		skins[s] = Faces.new()
	var ribs := PackedInt32Array()
	var x := 0
	while x < size_px.x:
		ribs.append(x)
		x += STEP
	ribs.append(size_px.x)
	for i in ribs.size() - 1:
		if (ribs[i] - size_px.x / 2.0) / PX < from:
			continue
		_rib(skins, (ribs[i] - size_px.x / 2.0) / PX, (ribs[i + 1] - size_px.x / 2.0) / PX,
			_edge(bottom, ribs[i]), _edge(bottom, ribs[i + 1]), _edge(top, ribs[i]), _edge(top, ribs[i + 1]))
	_cap(skins.front, length / 2.0, true)
	_cap(skins.rear, -length / 2.0, false)
	var out := ArrayMesh.new()
	for s in SKINS:
		skins[s].into(out)
	return out


func _edge(of_: PackedFloat32Array, px: int) -> float:
	return (of_[clampi(px - 1, 0, of_.size() - 1)] + of_[clampi(px, 0, of_.size() - 1)]) / 2.0


func _side_uv_raw(along: float, up: float) -> Vector2:
	return Vector2(along / length + 0.5, clampf(1.0 - up / height, 0.0, 0.999))


## UV of a point on the side picture, kept a little inside its edge.
func _side_uv(along: float, up: float) -> Vector2:
	up = minf(up, top_at(along) - 0.07)
	return Vector2(clampf(along / length + 0.5, 0.012, 0.988), clampf(1.0 - up / height, 0.0, 0.999))


## UV of a point on the front (+1) or rear (-1) picture: `across` (-1..1) of what the car is wide there.
func _end_uv(across: float, up: float, facing: float) -> Vector2:
	up = minf(up, height - 0.09)
	var art := _front_art if facing > 0.0 else _rear_art
	var v := clampf(up / height, 0.0, 1.0) * (ROWS * 2)
	var i := mini(int(v), ROWS * 2 - 1)
	return Vector2(0.5 - facing * across * lerpf(art[i], art[i + 1], v - i) * 0.48, clampf(1.0 - up / height, 0.0, 0.995))


func _rib(skins: Dictionary, xa: float, xb: float, ba: float, bb: float, ta: float, tb: float) -> void:
	for j in ROWS:
		var f0 := j / float(ROWS)
		var f1 := (j + 1) / float(ROWS)
		var a0 := lerpf(ba, ta, f0)
		var a1 := lerpf(ba, ta, f1)
		var b0 := lerpf(bb, tb, f0)
		var b1 := lerpf(bb, tb, f1)
		var ha0 := _round(xa, a0, f0)
		var ha1 := _round(xa, a1, f1)
		var hb0 := _round(xb, b0, f0)
		var hb1 := _round(xb, b1, f1)
		# The picture's dark outline stays off the edge: sample just inside it.
		var inside := 0.03 if j == ROWS - 1 else 0.0
		var ua0 := _side_uv(xa, a0)
		var ua1 := _side_uv(xa, a1 - inside)
		var ub0 := _side_uv(xb, b0)
		var ub1 := _side_uv(xb, b1 - inside)
		skins.right.quad(Vector3(xa, a0, ha0), Vector3(xa, a1, ha1), Vector3(xb, b1, hb1), Vector3(xb, b0, hb0), ua0, ua1, ub1, ub0)
		skins.left.quad(Vector3(xb, b0, -hb0), Vector3(xb, b1, -hb1), Vector3(xa, a1, -ha1), Vector3(xa, a0, -ha0), ub0, ub1, ua1, ua0)
	var slope := (tb - ta) / maxf(xb - xa, 0.001)
	var skin: Faces = skins.top
	var facing := 0.0
	if slope < -0.36:
		skin = skins.front
		facing = 1.0
	elif slope > 0.36:
		skin = skins.rear
		facing = -1.0
	var ha := _round(xa, ta, 1.0)
	var hb := _round(xb, tb, 1.0)
	for k in ACROSS:
		var z0 := -1.0 + 2.0 * k / ACROSS
		var z1 := -1.0 + 2.0 * (k + 1) / ACROSS
		var p := [Vector3(xa, ta, ha * z0), Vector3(xa, ta, ha * z1), Vector3(xb, tb, hb * z1), Vector3(xb, tb, hb * z0)]
		var uv := []
		for i in 4:
			uv.append(Vector2(p[i].x / length + 0.5, p[i].z / body_width + 0.5) if facing == 0.0 else _end_uv(z1 if i in [1, 2] else z0, p[i].y, facing))
		skin.quad(p[0], p[3], p[2], p[1], uv[0], uv[3], uv[2], uv[1])
	var la := _round(xa, ba, 0.0)
	var lb := _round(xb, bb, 0.0)
	skins.under.quad(Vector3(xa, ba, -la), Vector3(xa, ba, la), Vector3(xb, bb, lb), Vector3(xb, bb, -lb),
		Vector2(xa / length + 0.5, 0), Vector2(xa / length + 0.5, 1), Vector2(xb / length + 0.5, 1), Vector2(xb / length + 0.5, 0))


## Half the width with the upper edge broken: no car has a knife for a shoulder.
func _round(along: float, up: float, share: float) -> float:
	return maxf(half_at(along, up) - (0.05 if share >= 1.0 else 0.0), 0.03)


func _cap(skin: Faces, along: float, is_front: bool) -> void:
	var px := size_px.x if is_front else 0
	var t := _edge(top, px)
	var b := _edge(bottom, px)
	var f := 1.0 if is_front else -1.0
	for j in ROWS:
		var y0 := lerpf(b, t, j / float(ROWS))
		var y1 := lerpf(b, t, (j + 1) / float(ROWS))
		var h0 := _round(along, y0, j / float(ROWS)) * f
		var h1 := _round(along, y1, (j + 1) / float(ROWS)) * f
		skin.quad(Vector3(along, y0, h0), Vector3(along, y1, h1), Vector3(along, y1, -h1), Vector3(along, y0, -h0),
			_end_uv(f, y0, f), _end_uv(f, y1, f), _end_uv(-f, y1, f), _end_uv(-f, y0, f))
