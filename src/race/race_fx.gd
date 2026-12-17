class_name RaceFx
extends Node2D
## Smoke, flames and sparks as square pixels, in the world beside the cars. For the eyes only: it has its own dice and
## nothing in a race reads it.

const MAX_PUFFS := 280

## Where the ground is: smoke rolls along it instead of sinking in.
var ground_y := 214.0
## The starting lights by the track: the top of their box, and the lamps lit now.
var lights_at := Vector2.INF
var lit: Array[String] = []

## {"at", "v", "t", "life", "size", "grow", "c", "g"} (g = pull down, px/s²)
var _puffs: Array[Dictionary] = []
var _dice := RandomNumberGenerator.new()
var _owed := {}


func puff_count() -> int:
	return _puffs.size()


func clear() -> void:
	_puffs.clear()
	_owed.clear()
	queue_redraw()


## How many to make this tick at `per_s`, carrying the fraction over (per kind and car).
func _due(key: String, per_s: float, dt: float) -> int:
	_owed[key] = float(_owed.get(key, 0.0)) + per_s * dt
	var n := int(_owed[key])
	_owed[key] -= n
	return n


func _puff(at: Vector2, v: Vector2, life: float, size: float, grow: float, c: Color, g := 0.0) -> void:
	if _puffs.size() >= MAX_PUFFS:
		_puffs.remove_at(0)
	_puffs.append({"at": at, "v": v, "t": 0.0, "life": life, "size": size, "grow": grow, "c": c, "g": g})


## White smoke off a spinning tyre; `power` 0..1. `lane` keeps each car's count apart.
func tyre_smoke(lane: int, at: Vector2, power: float, scale_by: float, dt: float) -> void:
	for i in _due("tyre%d" % lane, 70.0 * power, dt):
		var grey := _dice.randf_range(0.72, 0.95)
		_puff(at + Vector2(_dice.randf_range(-4, 2), _dice.randf_range(-3, 0)) * scale_by,
			Vector2(_dice.randf_range(-60, -8), _dice.randf_range(-26, -4)) * scale_by, _dice.randf_range(0.5, 1.2),
			_dice.randf_range(2, 4) * scale_by, 11.0 * scale_by, Color(grey, grey, grey, 0.5))


## The blue-white jet of the nitrous.
func nos_flame(lane: int, at: Vector2, car_v: float, scale_by: float, dt: float) -> void:
	for i in _due("nos%d" % lane, 150.0, dt):
		_puff(at, Vector2(car_v - _dice.randf_range(60, 190) * scale_by, _dice.randf_range(-9, 9)), _dice.randf_range(0.08, 0.2),
			_dice.randf_range(3, 6) * scale_by, -10.0, [Color("eaf8ff"), Color("8fd4ff"), Color("5ab4ff"), Color("6a7aff")][_dice.randi_range(0, 3)])


## One pop of flame from the exhaust, as on a hard shift.
func shift_flame(at: Vector2, car_v: float, scale_by: float) -> void:
	for i in 9:
		_puff(at, Vector2(car_v - _dice.randf_range(20, 130) * scale_by, _dice.randf_range(-14, 8)), _dice.randf_range(0.08, 0.24),
			_dice.randf_range(2, 4) * scale_by, -6.0, [Color("fff3c0"), Color("ffb84a"), Color("ff7a2a")][_dice.randi_range(0, 2)])


## Black smoke and oil from a car that broke.
func breakdown(lane: int, at: Vector2, car_v: float, dt: float) -> void:
	for i in _due("broke%d" % lane, 45.0, dt):
		var g := _dice.randf_range(0.1, 0.3)
		_puff(at, Vector2(car_v * 0.5 + _dice.randf_range(-30, 8), _dice.randf_range(-48, -18)), _dice.randf_range(0.7, 1.6), 3.0, 10.0, Color(g, g, g + 0.03, 0.62))


## Oil that burns in a turbo: thick and blue.
func blue_smoke(lane: int, at: Vector2, car_v: float, scale_by: float, dt: float) -> void:
	for i in _due("blue%d" % lane, 55.0, dt):
		var g := _dice.randf_range(0.5, 0.72)
		_puff(at, Vector2(car_v * 0.45 + _dice.randf_range(-40, 4), _dice.randf_range(-22, -2)), _dice.randf_range(0.7, 1.7), _dice.randf_range(2, 4) * scale_by, 10.0 * scale_by, Color(g * 0.78, g * 0.88, g * 1.2, 0.5))


## Puffs of soot from an engine that doesn't burn all its fuel.
func sooty(lane: int, at: Vector2, car_v: float, scale_by: float, dt: float) -> void:
	for i in _due("soot%d" % lane, 40.0, dt):
		var g := _dice.randf_range(0.12, 0.26)
		_puff(at, Vector2(car_v * 0.6 + _dice.randf_range(-30, -4), _dice.randf_range(-12, 0)), _dice.randf_range(0.3, 0.8), 2.0 * scale_by, 7.0 * scale_by, Color(g, g, g, 0.5))


## Bits of rubber or metal that fly off and fall.
func pieces(at: Vector2, car_v: float, scale_by: float, c: Color) -> void:
	for i in 18:
		_puff(at, Vector2(car_v * _dice.randf_range(0.35, 0.95), _dice.randf_range(-150, -20)), _dice.randf_range(0.5, 1.2), _dice.randf_range(1.5, 4.0) * scale_by, 0.0, c.lightened(_dice.randf_range(0.0, 0.25)), 300.0)


## A dark trail on the road behind an engine with a hole in it.
func oil(lane: int, at: Vector2, scale_by: float, speed: float, dt: float) -> void:
	for i in _due("oil%d" % lane, minf(60.0, speed * 3.0), dt):
		_puff(at + Vector2(_dice.randf_range(-6, 6), _dice.randf_range(-1, 3)) * scale_by, Vector2.ZERO, 3.0, _dice.randf_range(2, 4) * scale_by, 0.6, Color(0.03, 0.03, 0.05, 0.8))


func sparks(at: Vector2, car_v: float) -> void:
	for i in 14:
		_puff(at, Vector2(car_v - _dice.randf_range(10, 120), _dice.randf_range(-90, -10)), _dice.randf_range(0.2, 0.6), 1.5, 0.0, Color("ffd27a"), 260.0)


## Faint puffs behind a car standing with its engine on.
func idle_exhaust(at: Vector2, dt: float) -> void:
	for i in _due("idle", 5.0, dt):
		_puff(at, Vector2(_dice.randf_range(-14, -6), _dice.randf_range(-7, -2)), _dice.randf_range(0.6, 1.1), 1.5, 4.0, Color(0.7, 0.72, 0.8, 0.28))


func advance(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for p in _puffs:
		p.t += dt
		if p.t >= p.life:
			continue
		p.v.y += p.g * dt
		p.v.x *= 1.0 - minf(1.0, dt * 1.2)
		p.at += p.v * dt
		p.size = maxf(0.5, p.size + p.grow * dt)
		p.at.y = minf(p.at.y, ground_y + 4.0)
		keep.append(p)
	if not keep.is_empty() or not _puffs.is_empty() or lights_at != Vector2.INF:
		queue_redraw()
	_puffs = keep


func _draw() -> void:
	if lights_at != Vector2.INF:
		_draw_lights()
	for p in _puffs:
		var fade := 1.0 - float(p.t) / float(p.life)
		var s := roundf(p.size)
		draw_rect(Rect2((p.at - Vector2(s, s) / 2.0).round(), Vector2(s, s)), Color(p.c, p.c.a * fade))


## The lamps of the lights standing by the track (TrackView draws them dark).
func _draw_lights() -> void:
	var rows := [["stage", Color("fff3c0")], ["amber1", Color("ffb020")], ["amber2", Color("ffb020")], ["amber3", Color("ffb020")],
		["green", Color("3cff6a")], ["red", Color("ff3030")]]
	for i in rows.size():
		if lit.has(rows[i][0]):
			for dx in [-3, 2]:
				var r := Rect2(lights_at + Vector2(dx, 3 + i * 6), Vector2(3, 4))
				draw_rect(r.grow(2), Color(rows[i][1], 0.25))
				draw_rect(r, rows[i][1])
