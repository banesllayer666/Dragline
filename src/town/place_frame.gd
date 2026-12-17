class_name PlaceFrame
extends Control
## The names on the things of a place (PlaceView), and the frame and the line about the one pointed at.

const PAD := 4.0

var place: PlaceView
## Where the tags went at the last draw, for the tests.
var tags: Array[Rect2] = []


func _init() -> void:
	size = Vector2(480, 270)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	tags = layout()
	if place == null:
		return
	var on := place.chosen()
	for i in place.things.size():
		if i != on and not place.things[i].get("quiet", false):
			_tag(tags[i], place.things[i].name, "", false, place.things[i].get("mark", false))
	if on >= 0:
		_corners(place.things[on].at)
		var t: Dictionary = place.things[on]
		_tag(_around(t, true), t.name, t.get("hint", ""), true)


## A tag for every thing, over its top edge, moved down where two would cover each other.
func layout() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for t in (place.things if place != null else []):
		if t.get("quiet", false):
			out.append(Rect2(-100, -100, 0, 0))
			continue
		var r := _around(t, false)
		for k in 6:
			var hit := false
			for o in out:
				if o.intersects(r):
					r.position.y = o.end.y + 1.0
					hit = true
			if not hit:
				break
		out.append(r)
	return out


func _around(t: Dictionary, full: bool) -> Rect2:
	var strong := PixelSkin.font("strong")
	var w: float = strong.get_string_size(Lang.t(t.name), HORIZONTAL_ALIGNMENT_LEFT, -1, PixelSkin.FONT_SIZE).x
	var h := 12.0
	if full and t.get("hint", "") != "":
		w = maxf(w, PixelSkin.font().get_string_size(Lang.t(t.hint), HORIZONTAL_ALIGNMENT_LEFT, -1, PixelSkin.SMALL).x)
		h = 22.0
	var at: Rect2 = t.at
	if t.has("tag"):  # beside the head of whoever it belongs to
		var x: float = t.tag.x - (w + PAD * 2.0 if t.side < 0.0 else 0.0)
		return Rect2(clampf(x, 2.0, 478.0 - w - PAD * 2.0), clampf(t.tag.y - h, 23.0, 244.0 - h), w + PAD * 2.0, h)
	var y := at.position.y - h + 2.0
	if t.get("under", false):
		y = at.end.y + 3.0
	elif t.get("car", false):
		y = at.position.y - h - 1.0
	return Rect2(clampf(at.get_center().x - w / 2.0 - PAD, 2.0, 478.0 - w - PAD * 2.0), clampf(y, 23.0, 244.0 - h), w + PAD * 2.0, h)


## `mark`: somebody to look at, with a green edge on their name.
func _tag(r: Rect2, title: String, hint: String, on: bool, mark := false) -> void:
	draw_rect(r, Color(PixelSkin.C_ASPHALT, 0.95 if on else 0.78))
	if mark:
		draw_rect(Rect2(r.position, Vector2(1.5, r.size.y)), PixelSkin.C_GO)
	if on:
		draw_rect(Rect2(r.position.x, r.end.y - 1.0, r.size.x, 1.0), PixelSkin.C_ACCENT)
	draw_string(PixelSkin.font("strong"), r.position + Vector2(PAD, 9), Lang.t(title), HORIZONTAL_ALIGNMENT_LEFT, -1, PixelSkin.FONT_SIZE, PixelSkin.C_ACCENT if on else PixelSkin.C_TEXT)
	if hint != "":
		draw_string(PixelSkin.font(), r.position + Vector2(PAD, 18.5), Lang.t(hint), HORIZONTAL_ALIGNMENT_LEFT, -1, PixelSkin.SMALL, PixelSkin.C_TEXT)


func _corners(r: Rect2) -> void:
	var l := minf(9.0, minf(r.size.x, r.size.y) / 3.0)
	for c in [[r.position, 1, 1], [Vector2(r.end.x, r.position.y), -1, 1], [Vector2(r.position.x, r.end.y), 1, -1], [r.end, -1, -1]]:
		draw_rect(Rect2(c[0], Vector2(l * c[1], 1.5 * c[2])).abs(), PixelSkin.C_ACCENT)
		draw_rect(Rect2(c[0], Vector2(1.5 * c[1], l * c[2])).abs(), PixelSkin.C_ACCENT)
