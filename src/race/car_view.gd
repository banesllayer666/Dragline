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

## Paint when there is no livery (AI lanes without a look); highlight and shadow come from it.
var body_color := Color("c8282d")
## How the car looks; null = plain car in body_color.
var livery: Livery = null
## Driver name drawn above the car (empty = none).
var label := ""
var wheel_angle := 0.0
var spinning := false
var nos_on := false
## Times _draw ran (tests check drawing works headless).
var draw_count := 0
## Which body art to use, and whether the last draw used imported sprite layers.
var model_id := "vortek_stinger_gt"
var using_sprites := false
## The last sprite draw put the livery number on the car.
var drew_number := false
var _smoke_t := 0.0


func update_state(wheel_speed_mps: float, p_spinning: bool, p_nos: bool, dt: float, px_per_m: float) -> void:
	wheel_angle = fmod(wheel_angle + wheel_speed_mps * px_per_m / WHEEL_R * dt, TAU)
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
	for i in out.size():
		out[i].position += lift
	return out


func _draw() -> void:
	draw_count += 1
	var layers := ArtLibrary.car_layers(model_id)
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
	var font := ThemeDB.fallback_font
	if livery != null and l.number >= 0:
		var txt := str(l.number)
		var at := Vector2(-66, body.end.y - 3)
		draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 2, C_OUTLINE)
		draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, l.colour("number_color"))
	if livery != null and not l.sponsors.is_empty():
		draw_string(font, Vector2(-104, body.end.y - 4), " ".join(l.sponsors).left(18), HORIZONTAL_ALIGNMENT_LEFT, 40, 4, C_OUTLINE)
	for wx in [FRONT_WHEEL_X, REAR_WHEEL_X]:
		_draw_wheel(Vector2(wx, -WHEEL_R), l)
	_draw_exhaust(l, body)
	if spinning:
		for i in 3:
			var off := fmod(_smoke_t * 40.0 + i * 7.0, 21.0)
			draw_circle(Vector2(REAR_WHEEL_X - 10 - off, -6 - off * 0.4), 4 + off * 0.2, C_SMOKE)
	if label != "":
		# Keep the tag ~8 px on screen whatever the car scale.
		var fs := int(round(8.0 / maxf(scale.y, 0.01)))
		draw_string(font, Vector2(-108, -44), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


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


func _draw_wheel(c: Vector2, l: Livery) -> void:
	var rim := l.colour("rim_color") if livery != null else Color("8a6a4a")
	draw_circle(c, WHEEL_R + 1, C_OUTLINE)
	draw_circle(c, WHEEL_R, C_TYRE)
	match l.wheel_style:
		"dish":
			draw_circle(c, 6.0, rim)
			draw_circle(c, 1.5, C_OUTLINE)
		"mesh":
			draw_circle(c, 5.5, rim)
			for k in 4:
				var a := wheel_angle + k * PI / 4.0
				draw_line(c - Vector2(cos(a), sin(a)) * 5.0, c + Vector2(cos(a), sin(a)) * 5.0, C_OUTLINE, 1.0)
		"drag_star":
			draw_circle(c, 4.0, rim)
			for k in 5:
				var a := wheel_angle + k * TAU / 5.0
				draw_line(c, c + Vector2(cos(a), sin(a)) * 6.5, rim, 1.0)
		_:
			draw_circle(c, 4.5, rim)
			for k in 5:
				var a := wheel_angle + k * TAU / 5.0
				draw_line(c, c + Vector2(cos(a), sin(a)) * 4.5, C_OUTLINE, 1.0)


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


## Imported art: paint masks tinted by the livery's zones, the detail layer, the number and
## sponsor decals on top, then effects. Wheels, wing, scoop, kit, tint and exhaust need their own art
## layers (art pass 9b); until then the art shows them as drawn.
func _draw_sprites(layers: Dictionary) -> void:
	var l := _look()
	var detail: Texture2D = layers.detail
	var rect := sprite_rect()
	var at := rect.position
	var zones := {"body": paint(), "stripe": l.colour("stripe_color") if livery != null else paint(),
		"roof": l.colour("roof") if livery != null else paint()}
	for z in zones:
		if layers.has(z):
			draw_texture(layers[z], at, zones[z])
	draw_texture(detail, at)
	drew_number = false
	var font := ThemeDB.fallback_font
	if livery != null and l.number >= 0:
		var np := at + Vector2(rect.size.x * 0.42, rect.size.y * 0.72)
		draw_string_outline(font, np, str(l.number), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 2, C_OUTLINE)
		draw_string(font, np, str(l.number), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, l.colour("number_color"))
		drew_number = true
	if livery != null and not l.sponsors.is_empty():
		draw_string(font, at + Vector2(rect.size.x * 0.06, rect.size.y * 0.78), " ".join(l.sponsors).left(18),
			HORIZONTAL_ALIGNMENT_LEFT, 40, 4, C_OUTLINE)
	if spinning:
		for i in 3:
			var off := fmod(_smoke_t * 40.0 + i * 7.0, 21.0)
			draw_circle(Vector2(at.x + 20 - off, -6 - off * 0.4), 4 + off * 0.2, C_SMOKE)
	if nos_on:
		draw_rect(Rect2(at.x - 8, -14, 8, 3), C_NOS)
	if label != "":
		var fs := int(round(8.0 / maxf(scale.y, 0.01)))
		draw_string(ThemeDB.fallback_font, Vector2(at.x, at.y - 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
