class_name CarAnchors
extends RefCounted
## Finds where things sit on a car's detail art (one pixel per art pixel, facing right) so STYLE
## options can be drawn over it: the wheels (big dark discs), the glass (light-blue pixels), the
## deck and hood tops (for wing and scoop) and the rocker line (for side pipes).

const DARK_V := 0.24  # up to the palette's 3a3a3a, the lighter tyre tone in generated art
const DECK_AT := 0.08
const HOOD_AT := 0.75
## How dark a ring must be all the way round to count as a tyre.
const RING_MIN := 0.85
## A wheel found ending at most this far above the picture's bottom edge is grown to stand on it.
const WHEEL_GAP_MAX := 4.0


## Wheels (rear first) measured by hand where the art hides them from find(): low arches, pale or uneven tyres.
const WHEELS := {
	"kanzai_tabi": [Vector3(24, 27.5, 8.5), Vector3(89.5, 27.5, 8.5)], "vortek_starliner": [Vector3(28.5, 26.7, 7.3), Vector3(94, 26.7, 7.3)],
	"ashdown_meteor": [Vector3(18.5, 20.7, 9.0), Vector3(86.7, 20.7, 9.0)], "nordvik_volt": [Vector3(22, 25.7, 8.3), Vector3(88, 25.7, 8.3)],
	"kanzai_mame": [Vector3(23.5, 33.5, 10.5), Vector3(88.5, 33.5, 10.5)],
	"brennwald_kasten": [Vector3(20.5, 41.7, 9.2), Vector3(73, 41.7, 9.2)], "vortek_deuce": [Vector3(16, 33, 11), Vector3(91.3, 35, 9)],
	"kanzai_shogun": [Vector3(23, 30, 8.8), Vector3(102, 30, 8.8)], "ashdown_bluebird": [Vector3(15, 24, 12.5), Vector3(97.5, 24, 12.5)],
	"vortek_rail": [Vector3(14, 22.5, 14), Vector3(111, 26.5, 9)], "vortek_outlaw": [Vector3(31, 27.5, 10.5), Vector3(97.5, 29, 8.5)],
	"nordvik_elk": [Vector3(28.3, 36.7, 9), Vector3(95, 36.7, 9)], "nordvik_lyn": [Vector3(17, 36.8, 9.4), Vector3(81.7, 36.8, 9.4)],
	"vortek_regent": [Vector3(35.4, 29.5, 9.3), Vector3(112.3, 29.5, 9.3)], "vortek_hopper": [Vector3(29, 35.3, 8.6), Vector3(102, 35.3, 8.6)], "vortek_rattler": [Vector3(18, 26.9, 8), Vector3(77.2, 26.9, 8)],
	"vortek_kestrel": [Vector3(26, 23.7, 8.3), Vector3(85.2, 23.7, 8.3)], "corvara_lancetta": [Vector3(18.8, 36.4, 9.3), Vector3(87.6, 36.4, 9.3)], "corvara_cuneo": [Vector3(23.2, 25.6, 9), Vector3(88.5, 25.6, 9)],
	"vortek_reaper": [Vector3(28.2, 17.9, 8), Vector3(83.5, 19.4, 6.5)], "corvara_tempesta": [Vector3(21.4, 24, 9.8), Vector3(86.2, 24, 9.8)],
	"nocturne": [Vector3(30.5, 35, 9.2), Vector3(96, 34.6, 9.6)],
	"vortek_interceptor": [Vector3(26, 41, 8.8), Vector3(91, 41, 8.8)], "ashdown_requiem": [Vector3(28, 39.3, 8.2), Vector3(99.3, 39.3, 8.2)],
	"brennwald_droschke": [Vector3(25.5, 35, 9), Vector3(92.5, 34.5, 9.5)], "vortek_bellaire": [Vector3(30, 38.5, 10.5), Vector3(104.5, 38.5, 10.5)],
	"brennwald_duene": [Vector3(19.5, 26.5, 8.5), Vector3(68.5, 26.5, 8.5)], "kanzai_bongo": [Vector3(16.5, 44.5, 7.5), Vector3(64.5, 44.5, 7.5)],
	"nordvik_kloss": [Vector3(27.5, 38, 8), Vector3(92, 38, 8)], "vortek_caravan": [Vector3(20.5, 38.5, 8.5), Vector3(86.5, 38.5, 8.5)],
	"vortek_vandal": [Vector3(24.5, 31, 9), Vector3(87.5, 31, 9)], "brennwald_baron": [Vector3(23.5, 35, 12), Vector3(95.5, 35, 12)],
	"vortek_behemoth": [Vector3(24, 44, 14), Vector3(90, 44, 14)], "kanzai_kamakiri": [Vector3(25, 32.5, 7.5), Vector3(76, 30, 11)],
	"vortek_longnose": [Vector3(27.5, 43.5, 11.5), Vector3(103, 45, 10)], "delorme_tonnerre": [Vector3(18.5, 38.5, 9.5), Vector3(68.5, 38.5, 9.5)],
	"nordvik_storm": [Vector3(22, 29, 9), Vector3(88.5, 29, 9)],
}


static func _dark(img: Image, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return false
	var c := img.get_pixel(x, y)
	return c.a > 0.5 and c.v < DARK_V


static func _glass(c: Color) -> bool:
	return c.a > 0.5 and c.h >= 0.5 and c.h <= 0.62 and c.s >= 0.15 and c.s <= 0.6 and c.v >= 0.75


## {"wheels": [Vector3(x, y, r)] rear first, "glass": Image (white where glass), "deck": Vector2,
##  "hood": Vector2, "rocker_y": float}
static func find(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var glass := Image.create(w, h, false, Image.FORMAT_RGBA8)
	glass.fill(Color(0, 0, 0, 0))
	# Dark pixels whose whole 3×3 block is dark: tyres, not 1-pixel outlines.
	var core := {}
	for y in h:
		for x in w:
			if _glass(img.get_pixel(x, y)):
				glass.set_pixel(x, y, Color.WHITE)
			var solid := true
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if not _dark(img, x + dx, y + dy):
						solid = false
			if solid:
				core[Vector2i(x, y)] = true
	var wheels := _wheels(core, h)
	if wheels.size() < 2:
		wheels = _ring_wheels(img)
	for i in wheels.size():  # a tyre with a lighter outer edge reads small: it still reaches the ground
		var gap: float = h - wheels[i].y - wheels[i].z
		if gap > 1.0 and gap <= WHEEL_GAP_MAX:
			wheels[i].z += gap
	var mid := w / 2
	if wheels.size() == 2:
		mid = int((wheels[0].x + wheels[1].x) / 2.0)
	return {"wheels": wheels, "glass": glass,
		"deck": Vector2(roundi(w * DECK_AT), _top(img, roundi(w * DECK_AT))),
		"hood": Vector2(roundi(w * HOOD_AT), _top(img, roundi(w * HOOD_AT))),
		"rocker_y": float(_bottom(img, mid))}


## Connected dark blobs that look like wheels (roughly round, in the lower half): the two biggest.
static func _wheels(core: Dictionary, h: int) -> Array:
	var seen := {}
	var blobs: Array = []
	for p in core:
		if seen.has(p):
			continue
		var stack: Array = [p]
		seen[p] = true
		var r := Rect2i(p, Vector2i.ONE)
		var n := 0
		while not stack.is_empty():
			var q: Vector2i = stack.pop_back()
			n += 1
			r = r.expand(q).expand(q + Vector2i.ONE)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
				var nb: Vector2i = q + d
				if core.has(nb) and not seen.has(nb):
					seen[nb] = true
					stack.append(nb)
		var aspect := float(r.size.x) / float(r.size.y)
		var centre := Vector2(r.position) + Vector2(r.size) / 2.0
		if r.size.y >= 5 and aspect >= 0.6 and aspect <= 1.6 and centre.y >= h * 0.5:
			blobs.append({"n": n, "r": r})
	blobs.sort_custom(func(a, b): return a.n > b.n)
	var out: Array = []
	for b in blobs.slice(0, 2):
		var rr: Rect2i = b.r
		var c := Vector2(rr.position) + Vector2(rr.size) / 2.0
		# Height, not width: the tyre merges sideways with arch and sill outlines.
		out.append(Vector3(c.x, c.y, rr.size.y / 2.0 + 1.0))
	out.sort_custom(func(a, b): return a.x < b.x)
	return out


## Fallback for low-profile tyres, too thin for _wheels(): dark rings round a light rim that stand on the
## picture's bottom edge. The two best that don't overlap, or [] when there aren't two.
static func _ring_wheels(img: Image) -> Array:
	var w := img.get_width()
	var h := img.get_height()
	var rings: Array = []
	for r2 in range(10, int(h * 0.7) + 1):  # radius in half pixels
		var r := r2 / 2.0
		for x2 in range(r2, w * 2 - r2 + 1):
			var c := Vector2(x2 / 2.0, h - r)
			var rim := _dark_share(img, c, r * 0.45, 12)
			if rim > 0.4:
				continue
			var tyre := (_dark_share(img, c, r - 0.75, 32) + _dark_share(img, c, r - 1.5, 32)) / 2.0
			if tyre >= RING_MIN:
				rings.append({"at": Vector3(c.x, c.y, r), "score": tyre - rim * 0.25})
	rings.sort_custom(func(a, b): return a.score > b.score if a.score != b.score else a.at.z > b.at.z)
	for i in rings.size():
		var a: Vector3 = rings[0].at
		var b: Vector3 = rings[i].at
		if absf(a.x - b.x) > (a.z + b.z) * 1.5:
			return [a, b] if a.x < b.x else [b, a]
	return []


## How much of the circle of radius `r` round `c` is dark (0..1), read at `n` points.
static func _dark_share(img: Image, c: Vector2, r: float, n: int) -> float:
	var hits := 0
	for i in n:
		var p := c + Vector2.from_angle(TAU * i / n) * r
		if _dark(img, floori(p.x), floori(p.y)):
			hits += 1
	return float(hits) / n


static func _top(img: Image, x: int) -> int:
	for y in img.get_height():
		if img.get_pixel(x, y).a > 0.5:
			return y
	return img.get_height() - 1


## The body's bottom edge at column x (nothing hangs below the car between the wheels).
static func _bottom(img: Image, x: int) -> int:
	var limit := img.get_height() - 1
	for y in range(limit, -1, -1):
		if img.get_pixel(x, y).a > 0.5:
			return y
	return limit
