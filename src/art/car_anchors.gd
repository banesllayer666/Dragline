class_name CarAnchors
extends RefCounted
## Finds where things sit on a car's detail art (one pixel per art pixel, facing right) so STYLE
## options can be drawn over it: the wheels (big dark discs), the glass (light-blue pixels), the
## deck and hood tops (for wing and scoop) and the rocker line (for side pipes).

const DARK_V := 0.22
const DECK_AT := 0.08
const HOOD_AT := 0.75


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
