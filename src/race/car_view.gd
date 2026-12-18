class_name CarView
extends Node2D
## Placeholder pixel car (~108×36 px), side-on, facing right, drawn from a Livery (paint zones,
## stripe, number, sponsors, wheels, wing, scoop, body kit, ride height, tint, exhaust).
## Origin = front bumper at ground level. Without a livery it's a plain car in `body_color`.

const C_OUTLINE := Color("141018")
const C_GLINT := Color("e8f6ff")
const C_TYRE := Color("1e1e22")
const C_SMOKE := Color(0.85, 0.85, 0.85, 0.7)
const C_NOS := Color("5ab4ff")
const C_FLAME := Color("ff9a3c")
const TINTS := {"clear": Color("9cd3f0"), "light": Color("5f8aa8"), "dark": Color("26323e")}
const WHEEL_R := 9.0
const FRONT_WHEEL_X := -22.0
const REAR_WHEEL_X := -86.0
## Roof position and size per model while it has no art (others: the fastback's).
const CABINS := {"vortek_hauler": Rect2(-62, -38, 32, 14), "brennwald_kurz": Rect2(-98, -36, 66, 12), "kanzai_shiro": Rect2(-80, -33, 46, 9)}

## Paint when there is no livery (AI lanes without a look); highlight and shadow come from it.
var body_color := Color("c8282d")
## How the car looks; null = plain car in body_color.
var livery: Livery = null
## Driver name drawn above the car (empty = none).
var label := ""
## How far it has rolled, as the angle a wheel of WHEEL_R would have turned: each wheel turns by its own radius.
var wheel_angle := 0.0
## wheel_angle starts again here, kilometres down the road (a wheel of another size may jump once then).
const ROLL_WRAP := TAU * 2520.0
## How fast the wheels turn, radians a second, and the tyres fitted (a part id; "" = the model's own).
var turn_rate := 0.0
var tyre_part := ""
## The wheels fitted (a part id; "" = the ones it came with): rims you can hold, and drag sets with skinny fronts.
var wheel_part := ""
## It stands with its nose to the left: what is written on it must not come out mirrored.
var mirrored := false
## Only the painted side, for the skin of the car in the round (Car3D): no wheels, nothing bolted on, no effects.
var bare := false
## The art as drawn, with its own wheels in it (tools that check where they are); else they are cut out
## (ArtLibrary.car_layers_open) and only the wheels fitted show.
var keep_art_wheels := false
var spinning := false
var nos_on := false
## Times _draw ran (tests check drawing works headless).
var draw_count := 0
## Which body art to use, and whether the last draw used imported sprite layers.
var model_id := "vortek_stinger_gt"
var using_sprites := false
## The last sprite draw put the livery number on the car.
var drew_number := false
## How many pieces of win marks the last draw put on it.
var drew_marks := 0
## Which STYLE options the last sprite draw put over the art ("wheels", "wing:gt", ...).
var drew_parts := PackedStringArray()
var _smoke_t := 0.0
## How the body sits on its springs: nose up in radians, and pixels up or down.
var pitch := 0.0
var heave := 0.0
## Tyre smoke drawn here; the race screen has its own (RaceFx).
var own_smoke := true
var _pitch_v := 0.0
## The springs' transform now: [offset, turn] (see _on_springs).
var _springs: Array = [Vector2.ZERO, 0.0]

const SQUAT_PER_MPS2 := 0.0055
const SQUAT_MAX := 0.05
const DIVE_MAX := -0.035
const WHEELIE_PITCH := 0.15
## The front wheels leave the road from this pitch on; below it the springs take it.
const WHEELS_UP_PITCH := 0.055


## Moves the body: it squats under power, dips while shifting, dives under the brakes, lifts in a wheelie and shakes
## with the engine when it stands. `s` may have "rpm", "wheelie", "shifting".
func animate(wheel_speed_mps: float, accel_mps2: float, s: Dictionary, dt: float, px_per_m: float) -> void:
	dt = minf(dt, 1.0 / 30.0)
	turn_rate = absf(wheel_speed_mps) * px_per_m / WHEEL_R
	wheel_angle = fmod(wheel_angle + wheel_speed_mps * px_per_m / WHEEL_R * dt, ROLL_WRAP)
	var want := clampf(accel_mps2 * SQUAT_PER_MPS2, DIVE_MAX, SQUAT_MAX)
	if s.get("shifting", false):
		want = DIVE_MAX * 0.5
	if s.get("wheelie", false):
		want = WHEELIE_PITCH
	var twist := float(s.get("twist", 0.0))  # a twisting body picks up a front wheel and shivers
	if twist > 1.04:
		want += minf(0.05, (twist - 1.0) * 0.12) + sin(_smoke_t * 31.0) * 0.012
	_pitch_v += ((want - pitch) * 150.0 - _pitch_v * 15.0) * dt
	pitch = clampf(pitch + _pitch_v * dt, -0.06, 0.2)
	_smoke_t += dt
	var revs := clampf((float(s.get("rpm", 0.0)) - 700.0) / 6000.0, 0.0, 1.0)
	heave = sin(_smoke_t * (38.0 + 50.0 * revs)) * (0.25 + 0.55 * revs) if absf(wheel_speed_mps) < 1.5 and revs > 0.0 else 0.0
	queue_redraw()


## Puts what is drawn next on the body's springs (the wheels stay on the road): it turns about the rear wheel.
func _on_springs(wheels: Array) -> void:
	var pivot := Vector2(wheels[0].x, wheels[0].y) if wheels.size() == 2 else Vector2(REAR_WHEEL_X, -WHEEL_R)
	_springs = [pivot - pivot.rotated(-pitch) + Vector2(0, heave), -pitch]
	draw_set_transform(_springs[0], _springs[1], Vector2.ONE)


## What is drawn next is mirrored about the line x = `x` (in the car's space, on its springs if they are on).
func _mirror_about(x: float) -> void:
	draw_set_transform(_springs[0] + Vector2(2.0 * x, 0.0).rotated(_springs[1]), _springs[1], Vector2(-1, 1))


## Back to the car's space as it was before _mirror_about.
func _unmirror() -> void:
	draw_set_transform(_springs[0], _springs[1], Vector2.ONE)


## Where wheel `i` (0 = rear) is now: the front one lifts with a wheelie.
func wheel_at(i: int, wheels: Array) -> Vector2:
	var at := Vector2(wheels[i].x, wheels[i].y)
	if i == 0 or pitch <= WHEELS_UP_PITCH:
		return at
	var pivot := Vector2(wheels[0].x, wheels[0].y)
	return pivot + (at - pivot).rotated(-(pitch - WHEELS_UP_PITCH))


## The car's tail in its own space, for smoke and flames.
func tail_x() -> float:
	var r := sprite_rect()
	return r.position.x if r.size.x > 0.0 else -108.0


func update_state(wheel_speed_mps: float, p_spinning: bool, p_nos: bool, dt: float, px_per_m: float) -> void:
	wheel_angle = fmod(wheel_angle + wheel_speed_mps * px_per_m / WHEEL_R * dt, ROLL_WRAP)
	spinning = p_spinning
	nos_on = p_nos
	_smoke_t += dt
	queue_redraw()


func paint() -> Color:
	return livery.colour("body") if livery != null else body_color


func _look() -> Livery:
	return livery if livery != null else Livery.new()


## Body, cabin, then wing and scoop rectangles (before outlining), with the ride height applied.
func silhouette() -> Array[Rect2]:
	var l := _look()
	var lift := Vector2(0, -l.ride)
	var out: Array[Rect2] = []
	match l.kit:
		"widebody":
			out.append(Rect2(-110, -25, 112, 16))
			out.append(Rect2(-78, -35, 48, 11))
		"drag_lite":
			out.append(Rect2(-108, -22, 108, 13))
			out.append(Rect2(-76, -33, 44, 11))
		_:
			out.append(Rect2(-108, -24, 108, 15))
			out.append(Rect2(-78, -35, 48, 11))
	match l.wing:
		"lip":
			out.append(Rect2(-112, -27, 10, 3))
		"gt":
			out.append(Rect2(-116, -32, 16, 3))
		"drag":
			out.append(Rect2(-120, -40, 20, 4))
	match l.scoop:
		"small":
			out.append(Rect2(-32, -27, 10, 3))
		"cowl":
			out.append(Rect2(-44, -29, 24, 5))
	if CABINS.has(model_id):
		out[1] = CABINS[model_id]
	for i in out.size():
		out[i].position += lift
	return out


func _draw() -> void:
	draw_count += 1
	_springs = [Vector2.ZERO, 0.0]
	var layers := ArtLibrary.car_layers(model_id) if keep_art_wheels else ArtLibrary.car_layers_open(model_id)
	using_sprites = not layers.is_empty()
	if using_sprites:
		_draw_sprites(layers)
		return
	var l := _look()
	var base := paint()
	var roof := l.colour("roof") if livery != null else base
	var parts := silhouette()
	var body := parts[0]
	var cabin := parts[1]
	for r in parts:
		draw_rect(r.grow(1), C_OUTLINE)
	if l.wing == "gt" or l.wing == "drag":
		var w := parts[2]
		draw_rect(Rect2(w.position.x + 3, w.end.y, 2, body.position.y - w.end.y), C_OUTLINE)
		draw_rect(Rect2(w.end.x - 5, w.end.y, 2, body.position.y - w.end.y), C_OUTLINE)
	draw_rect(body, base)
	draw_rect(Rect2(body.position, Vector2(body.size.x, 3)), base.lightened(0.25))
	draw_rect(Rect2(body.position.x, body.end.y - 3, body.size.x, 3), base.darkened(0.3))
	draw_rect(cabin, roof)
	for i in range(2, parts.size()):
		draw_rect(parts[i], base.darkened(0.15))
	_draw_stripe(l, body, cabin)
	var tint: Color = TINTS.get(l.tint, TINTS.clear)
	draw_rect(Rect2(cabin.position.x + 4, cabin.position.y + 2, 18, cabin.size.y - 3), tint)
	draw_rect(Rect2(cabin.position.x + 24, cabin.position.y + 2, cabin.size.x - 28, cabin.size.y - 3), tint)
	draw_line(Vector2(cabin.position.x + 8, cabin.end.y - 2), Vector2(cabin.position.x + 14, cabin.position.y + 3), C_GLINT)
	draw_rect(Rect2(body.end.x - 2, body.position.y + 4, 3, 4), Color("ffe08a"))  # headlight
	var font := PixelSkin.font("strong")
	if livery != null and l.number >= 0:
		var txt := str(l.number)
		var at := Vector2(-66, body.end.y - 3)
		_write(font, at, txt, 10, l.colour("number_color"), true)
	if livery != null and not l.sponsors.is_empty():
		draw_string(font, Vector2(-104, body.end.y - 4), " ".join(l.sponsors).left(18), HORIZONTAL_ALIGNMENT_LEFT, 40, 4, C_OUTLINE)
	if livery != null:
		_draw_marks(l, Rect2(-108, -36, 108, 36), [Vector3(REAR_WHEEL_X, -WHEEL_R, WHEEL_R), Vector3(FRONT_WHEEL_X, -WHEEL_R, WHEEL_R)])
	var looks := wheel_looks()
	for wx in [FRONT_WHEEL_X, REAR_WHEEL_X]:
		_draw_wheel(Vector2(wx, -WHEEL_R), l, WHEEL_R, looks[0 if wx == REAR_WHEEL_X else 1])
	_draw_exhaust(l, body)
	if spinning:
		for i in 3:
			var off := fmod(_smoke_t * 40.0 + i * 7.0, 21.0)
			draw_circle(Vector2(REAR_WHEEL_X - 10 - off, -6 - off * 0.4), 4 + off * 0.2, C_SMOKE)
	if label != "":
		# Keep the tag ~8 px on screen whatever the car scale.
		var fs := int(round(8.0 / maxf(scale.y, 0.01)))
		draw_string(font, Vector2(-108, -44), Lang.t(label), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


func _draw_stripe(l: Livery, body: Rect2, cabin: Rect2) -> void:
	if livery == null:
		return
	var c := l.colour("stripe_color")
	match l.stripe:
		"racing":
			draw_rect(Rect2(body.position.x, body.position.y, body.size.x, 2), c)
			draw_rect(Rect2(cabin.position.x, cabin.position.y, cabin.size.x, 2), c)
		"side":
			draw_rect(Rect2(body.position.x + 2, body.position.y + 7, body.size.x - 4, 2), c)
		"flames":
			for i in 4:
				var x := body.end.x - 6 - i * 9
				draw_colored_polygon(PackedVector2Array([Vector2(x, body.position.y + 4), Vector2(x - 12, body.position.y + 7),
					Vector2(x, body.position.y + 10)]), c)


## How far a wheel of radius `r` has turned: the road rolled over its own size, so a small wheel turns faster.
func wheel_turn(r: float) -> float:
	return wheel_angle * WHEEL_R / maxf(r, 1.0)


## How the rear and front wheels look with the tyres and wheels fitted, in the livery's rim (WheelArt.look).
func wheel_looks() -> Array:
	var l := _look()
	return WheelArt.look(model_id, tyre_part, wheel_part, l.wheel_style, l.colour("rim_color") if livery != null else Color("b8b8c0"))


## A wheel of radius "r" looking as `w` says (WheelArt.look): the tyre, the rim turned by wheel_angle, and the shadow
## of the arch on both.
func _draw_wheel(c: Vector2, _l: Livery, r: float, w: Dictionary) -> void:
	var tyre: String = w.tyre
	var box := Rect2(-Vector2.ONE * r, Vector2.ONE * r * 2.0)
	draw_circle(c, r + 0.8, C_OUTLINE)
	draw_texture_rect(WheelArt.back(tyre), Rect2(c + box.position, box.size), false)
	draw_set_transform(c, wheel_turn(r), Vector2.ONE)
	draw_texture_rect(WheelArt.front(w.style, tyre, w.colour, turn_rate * WHEEL_R / maxf(r, 1.0) > WheelArt.BLUR_FROM, w.bolts), box, false)
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(WheelArt.shade(), Rect2(c + box.position, box.size), false)


func _draw_exhaust(l: Livery, body: Rect2) -> void:
	match l.exhaust:
		"side":
			draw_rect(Rect2(-80, body.end.y - 1, 30, 2), Color("b8b8c0"))
			if nos_on:
				draw_rect(Rect2(-86, body.end.y - 2, 6, 3), C_FLAME)
		"zoomies":
			for k in 2:
				var x := -34.0 - k * 5.0
				draw_line(Vector2(x, body.position.y + 6), Vector2(x - 4, body.position.y - 1), Color("b8b8c0"), 2.0)
				if nos_on:
					draw_circle(Vector2(x - 5, body.position.y - 3), 2.0, C_FLAME)
	if nos_on:
		draw_rect(Rect2(body.position.x - 10, body.end.y - 5, 8, 3), C_NOS)
		draw_rect(Rect2(body.position.x - 6, body.end.y - 6, 4, 5), Color.WHITE)


## Where the sprite art is drawn: its bottom-right corner on the origin (front bumper, ground).
## (Ride height isn't applied: the art includes the wheels, which stay on the ground.)
func sprite_rect() -> Rect2:
	var layers := ArtLibrary.car_layers(model_id)
	if layers.is_empty():
		return Rect2()
	var t: Texture2D = layers.detail
	return Rect2(-t.get_width(), -t.get_height(), t.get_width(), t.get_height())


## The wheels over the art in car space (Vector3: x, y, radius), rear first: where the art has
## them, else where the placeholder car has them, scaled to the art. [] without art.
func sprite_wheels(looks: Array = []) -> Array:
	var rect := sprite_rect()
	if rect.size == Vector2.ZERO:
		return []
	var found: Array = ArtLibrary.car_anchors(model_id).get("wheels", [])
	var out: Array = []
	if found.size() == 2:
		for wh in WheelArt.fitted(found, looks if not looks.is_empty() else wheel_looks()):
			out.append(Vector3(rect.position.x + wh.x, rect.position.y + wh.y, wh.z))
		return out
	var r := rect.size.y * 0.25
	for fx in [0.2, 0.8]:
		out.append(Vector3(rect.position.x + rect.size.x * fx, -r, r))
	return out


## Imported art: paint masks tinted by the livery's zones, the detail layer, then the STYLE options
## drawn over it where CarAnchors found the wheels, glass, deck, hood and rocker (tint, kit, wing,
## scoop, exhaust, wheels), the number and sponsor decals, then effects.
## (Ride height isn't applied: the art's wheels stay on the ground.)
func _draw_sprites(layers: Dictionary) -> void:
	var l := _look()
	var detail: Texture2D = layers.detail
	var rect := sprite_rect()
	var at := rect.position
	var base := paint()
	var zones := {"body": base, "stripe": l.colour("stripe_color") if livery != null else base,
		"roof": l.colour("roof") if livery != null else base}
	var a := ArtLibrary.car_anchors(model_id)
	var looks := wheel_looks()
	var wheels := sprite_wheels(looks)
	if not bare:
		_on_springs(wheels)
	for z in zones:
		if layers.has(z):
			draw_texture(layers[z], at, zones[z])
	draw_texture(detail, at)
	drew_parts = PackedStringArray()
	if l.tint != "clear" and a.has("glass_tex"):
		draw_texture(a.glass_tex, at, TINTS.get(l.tint, TINTS.clear))
		drew_parts.append("tint:" + l.tint)
	if bare:
		_draw_side_writing(l, at, rect, wheels)
		return
	_draw_sprite_kit(l, at, wheels, a, base)
	if a.has("deck") and l.wing != "none":
		_draw_sprite_wing(l.wing, at + a.deck, base)
		drew_parts.append("wing:" + l.wing)
	if a.has("hood") and l.scoop != "none":
		var hood: Vector2 = at + a.hood
		var s := Rect2(hood.x - 5, hood.y - 3, 10, 3) if l.scoop == "small" else Rect2(hood.x - 12, hood.y - 5, 24, 5)
		draw_rect(s.grow(1), C_OUTLINE)
		draw_rect(s, base.darkened(0.15))
		drew_parts.append("scoop:" + l.scoop)
	_draw_sprite_exhaust(l, at, wheels, a)
	draw_set_transform(Vector2.ZERO)
	for i in wheels.size():
		_draw_wheel(wheel_at(i, wheels), l, wheels[i].z, looks[i])
	if not wheels.is_empty():
		drew_parts.append("wheels")
	_on_springs(wheels)
	_draw_side_writing(l, at, rect, wheels)
	draw_set_transform(Vector2.ZERO)
	if spinning and own_smoke:
		var rear := Vector2(wheels[0].x, wheels[0].y + wheels[0].z) if wheels.size() == 2 else Vector2(at.x + 20, 0)
		for i in 3:
			var off := fmod(_smoke_t * 40.0 + i * 7.0, 21.0)
			draw_circle(Vector2(rear.x - 10 - off, rear.y - 6 - off * 0.4), 4 + off * 0.2, C_SMOKE)
	if nos_on:
		draw_rect(Rect2(at.x - 8, -14, 8, 3), C_NOS)
	if label != "":
		var fs := int(round(8.0 / maxf(scale.y, 0.01)))
		draw_string(PixelSkin.font("strong"), Vector2(at.x, at.y - 4), Lang.t(label), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


## The number, the stickers and the marks that count its wins.
func _draw_side_writing(l: Livery, at: Vector2, rect: Rect2, wheels: Array) -> void:
	drew_number = false
	if livery != null:
		_draw_marks(l, rect, wheels)
	var font := PixelSkin.font("strong")
	if livery != null and l.number >= 0:
		_write(font, at + Vector2(rect.size.x * 0.42, rect.size.y * 0.72), str(l.number), 10, l.colour("number_color"), true)
		drew_number = true
	if livery != null and not l.sponsors.is_empty():
		_write(font, at + Vector2(rect.size.x * 0.34, rect.size.y * 0.84), " ".join(l.sponsors).left(18), 4, C_OUTLINE)


## The win marks (WinMarks) over the art in `rect`. On a car standing mirrored they are laid out the other way round
## first, so that what the screen shows reads as on a car facing right: pictures and strokes not mirrored, the
## number after them.
func _draw_marks(l: Livery, rect: Rect2, wheels: Array) -> void:
	drew_marks = 0
	var shapes := WinMarks.shapes(l, rect, wheels)
	if mirrored:
		shapes = WinMarks.mirrored(shapes)
	for m in shapes:
		drew_marks += 1
		if m.has("tex"):
			if m.get("flip", false):
				_mirror_about(m.rect.get_center().x)
			draw_texture_rect(m.tex, m.rect, false)
			if m.get("flip", false):
				_unmirror()
		elif m.has("text"):
			_write(PixelSkin.font("strong"), m.at, m.text, m.size, m.color, m.color.get_luminance() > 0.5)
		else:
			draw_rect(m.rect, m.color)


## Writing on the body, the right way round also when the car stands mirrored.
func _write(font: Font, at: Vector2, text: String, fs: int, colour: Color, edge := false) -> void:
	if mirrored:
		_mirror_about(at.x + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2.0)
	if edge:
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 2, C_OUTLINE)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, colour)
	if mirrored:
		_unmirror()


## Widebody: flares over both wheel arches. Drag-lite: a low skirt between the wheels.
func _draw_sprite_kit(l: Livery, at: Vector2, wheels: Array, a: Dictionary, base: Color) -> void:
	match l.kit:
		"widebody":
			for wh in wheels:
				var c := Vector2(wh.x, wh.y)
				draw_arc(c, wh.z + 3.0, PI, TAU, 12, C_OUTLINE, 4.0)
				draw_arc(c, wh.z + 3.0, PI, TAU, 12, base.darkened(0.15), 2.0)
			if not wheels.is_empty():
				drew_parts.append("kit:widebody")
		"drag_lite":
			if wheels.size() == 2 and a.has("rocker_y"):
				var x0: float = wheels[0].x + wheels[0].z + 1.0
				var x1: float = wheels[1].x - wheels[1].z - 1.0
				var y: float = at.y + a.rocker_y
				draw_rect(Rect2(x0, y - 1, x1 - x0, 3).grow(1), C_OUTLINE)
				draw_rect(Rect2(x0, y - 1, x1 - x0, 3), base.darkened(0.3))
				drew_parts.append("kit:drag_lite")


## Wing shapes as on the placeholder car, standing on the rear deck point `deck`.
func _draw_sprite_wing(wing: String, deck: Vector2, base: Color) -> void:
	var r: Rect2
	match wing:
		"lip":
			r = Rect2(deck.x - 4, deck.y - 3, 10, 3)
		"gt":
			r = Rect2(deck.x - 6, deck.y - 9, 16, 3)
		_:
			r = Rect2(deck.x - 8, deck.y - 16, 20, 4)
	if wing != "lip":
		draw_rect(Rect2(r.position.x + 3, r.end.y, 2, deck.y - r.end.y), C_OUTLINE)
		draw_rect(Rect2(r.end.x - 5, r.end.y, 2, deck.y - r.end.y), C_OUTLINE)
	draw_rect(r.grow(1), C_OUTLINE)
	draw_rect(r, base.darkened(0.15))


## Side pipes along the rocker between the wheels; zoomies rising behind the front wheel.
func _draw_sprite_exhaust(l: Livery, at: Vector2, wheels: Array, a: Dictionary) -> void:
	if wheels.size() < 2 or l.exhaust == "stock":
		return
	var chrome := Color("b8b8c0")
	if l.exhaust == "side":
		var x0: float = wheels[0].x + wheels[0].z + 1.0
		var x1: float = wheels[1].x - wheels[1].z - 1.0
		var y: float = at.y + a.rocker_y if a.has("rocker_y") else wheels[0].y
		draw_rect(Rect2(x0, y, x1 - x0, 2), chrome)
		if nos_on:
			draw_rect(Rect2(x0 - 6, y - 1, 6, 3), C_FLAME)
	else:
		var front := Vector2(wheels[1].x, wheels[1].y)
		for k in 2:
			var x: float = front.x - wheels[1].z - 3.0 - k * 4.0
			var y0: float = front.y - wheels[1].z
			draw_line(Vector2(x, y0), Vector2(x - 4, y0 - 7), chrome, 2.0)
			if nos_on:
				draw_circle(Vector2(x - 5, y0 - 9), 2.0, C_FLAME)
	drew_parts.append("exhaust:" + l.exhaust)
