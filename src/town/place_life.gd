class_name PlaceLife
extends Node2D
## What moves in a place by itself: smoke from chimneys, sparks, steam, traffic, birds, blinking lamps, drops of water,
## flashes of cameras. For the eyes only.

## place -> [kind, where (a point, or from and to), how much]. Kinds that need an hour of the day say it last.
const ALL := {
	"town": [["traffic", Vector2(252, 274), Vector2(486, 160), 0.9], ["traffic", Vector2(486, 174), Vector2(288, 274), 0.9], ["smoke", Vector2(349, 92), 0.5], ["smoke", Vector2(112, 186), 0.35], ["birds", Vector2(-10, 40), Vector2(490, 70), 1.0, "light"]],
	"garage": [["tube", Rect2(60, 41, 79, 4)], ["tube", Rect2(322, 41, 88, 4)], ["fan", Vector2(384, 180), 12.0], ["dust", Rect2(140, 70, 120, 120)], ["steam", Vector2(96, 132), 0.3]],
	"office": [["glow", Rect2(160, 60, 168, 110), "4a78ff"], ["dust", Rect2(60, 40, 200, 120)]],
	"diner": [["glow", Rect2(420, 112, 52, 120), "ff9a3c"], ["steam", Vector2(358, 132), 0.6], ["steam", Vector2(372, 128), 0.5], ["passing", Rect2(118, 108, 44, 10)]],
	"speed_shop": [["sparks", Vector2(352, 128), 0.5], ["dust", Rect2(180, 60, 220, 130)], ["tube", Rect2(150, 22, 80, 3)]],
	"junkyard": [["sparks", Vector2(318, 146), 0.9], ["smoke", Vector2(100, 92), 0.6], ["birds", Vector2(-10, 60), Vector2(490, 36), 0.8, "light"], ["smoke", Vector2(392, 152), 0.4]],
	"car_lot": [["bulbs", Vector2(8, 46), Vector2(472, 30), 1.0], ["bulbs", Vector2(8, 66), Vector2(466, 24), 1.0], ["birds", Vector2(490, 30), Vector2(-10, 60), 0.7, "light"]],
	"dealership": [["dust", Rect2(120, 40, 240, 120)], ["passing", Rect2(6, 96, 110, 12)]],
	"under": [["drops", Vector2(214, 40), 0.7], ["drops", Vector2(296, 52), 0.5], ["sparks", Vector2(52, 168), 1.2], ["glow", Rect2(410, 66, 66, 100), "c070ff"], ["smoke", Vector2(330, 206), 0.3]],
	"meet": [["flashes", Rect2(20, 110, 440, 80), 0.6], ["birds", Vector2(-10, 30), Vector2(490, 44), 0.0]],
}

var place := ""
var phase := "day"
var _t := 0.0
var _dice := RandomNumberGenerator.new()
## {"k": kind, "at", "v", "life", "of", "c", "s"}
var _bits: Array[Dictionary] = []
var _owed := {}


func show_place(id: String, p_phase: String) -> void:
	if id != place:
		_bits.clear()
		_owed.clear()
	place = id
	phase = p_phase
	queue_redraw()


func bit_count() -> int:
	return _bits.size()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not ALL.has(place):
		return
	_t += delta
	var i := 0
	for e in ALL[place]:
		i += 1
		if e[-1] is String and e[-1] == "light" and phase not in ["morning", "day"]:
			continue
		match e[0]:
			"smoke":
				if _due(i, e[2] * 5.0, delta):
					_bits.append({"k": "smoke", "at": e[1], "v": Vector2(_dice.randf_range(2, 6), -9), "life": 2.6, "of": 2.6, "s": 2.0})
			"steam":
				if _due(i, e[2] * 6.0, delta):
					_bits.append({"k": "steam", "at": e[1] + Vector2(_dice.randf_range(-2, 2), 0), "v": Vector2(_dice.randf_range(-2, 2), -11), "life": 1.3, "of": 1.3, "s": 1.0})
			"sparks":
				# In bursts, as somebody works.
				if fmod(_t + i * 1.7, 5.0) < 1.6 and _due(i, 34.0 * e[2], delta):
					_bits.append({"k": "spark", "at": e[1], "v": Vector2(_dice.randf_range(-34, 34), _dice.randf_range(-46, -8)), "life": 0.55, "of": 0.55})
			"traffic":
				if _due(i, 0.22 * e[3], delta):
					var way: Vector2 = e[2] - e[1]
					_bits.append({"k": "car", "at": e[1], "v": way.normalized() * _dice.randf_range(34, 58), "life": 12.0, "of": 12.0, "to": e[2], "c": [Color("c8282d"), Color("f0f0f0"), Color("2d6ac8"), Color("e0b020"), Color("3a3a44")][_dice.randi() % 5]})
			"passing":
				if _due(i, 0.25, delta):
					_bits.append({"k": "pass", "at": Vector2(e[1].position.x, e[1].end.y), "v": Vector2(40, 0), "life": e[1].size.x / 40.0, "of": 1.0, "c": [Color("c8282d"), Color("e8e8e8"), Color("2d6ac8")][_dice.randi() % 3]})
			"birds":
				if _due(i, 0.07 * e[3], delta):
					for k in 5:
						_bits.append({"k": "bird", "at": e[1] - (e[2] - e[1]).normalized() * k * 9.0 + Vector2(0, _dice.randf_range(-8, 8)), "v": (e[2] - e[1]).normalized() * 34.0, "life": 16.0, "of": 16.0, "s": _dice.randf_range(0, 6)})
			"drops":
				if _due(i, e[2], delta):
					_bits.append({"k": "drop", "at": e[1], "v": Vector2(0, 30), "life": 1.1, "of": 1.1})
			"flashes":
				if not Settings.calm and _due(i, e[2], delta):
					_bits.append({"k": "flash", "at": e[1].position + Vector2(_dice.randf(), _dice.randf()) * e[1].size, "v": Vector2.ZERO, "life": 0.12, "of": 0.12})
			"dust":
				if _bits.size() < 60 and _due(i, 2.2, delta):
					_bits.append({"k": "dust", "at": e[1].position + Vector2(_dice.randf(), _dice.randf()) * e[1].size, "v": Vector2(_dice.randf_range(-2, 3), _dice.randf_range(-2, 1.5)), "life": 5.0, "of": 5.0})
	var left: Array[Dictionary] = []
	for b in _bits:
		b.life -= delta
		if b.k in ["spark", "drop"]:
			b.v.y += 160.0 * delta
		b.at += b.v * delta
		if b.k == "car" and b.at.distance_to(b.to) < 3.0:
			b.life = 0.0
		if b.life > 0.0:
			left.append(b)
	_bits = left
	queue_redraw()


func _due(id: int, a_second: float, delta: float) -> bool:
	_owed[id] = float(_owed.get(id, _dice.randf())) + delta * a_second
	if _owed[id] < 1.0:
		return false
	_owed[id] = 0.0
	return true


func _draw() -> void:
	var dark := phase in ["evening", "night"]
	for e in ALL.get(place, []):
		match e[0]:
			"tube":  # an old lamp that stutters now and then
				var off := not Settings.calm and fmod(_t + e[1].position.x * 0.03, 11.0) < 0.5 and fmod(_t * 13.0, 1.0) < 0.5
				draw_rect(e[1], Color(1, 1, 0.92, 0.0 if off else 0.55 + 0.05 * sin(_t * 9.0)))
				if off:
					draw_rect(e[1], Color(0.1, 0.1, 0.14, 0.55))
			"glow":
				var c := Color(e[2])
				var k := 0.5 + 0.5 * sin(_t * 1.6) if not Settings.calm else 0.5
				for n in 3:
					draw_rect(e[1].grow(float(-n * 4)), Color(c, (0.018 + 0.022 * k) * (1.6 if dark else 1.0)))
			"fan":
				for n in 4:
					var v := Vector2.from_angle(_t * 9.0 + n * PI / 2.0) * float(e[2])
					draw_line(e[1], e[1] + v, Color(0.75, 0.8, 0.88, 0.35), 1.5)
			"bulbs":
				if dark:
					for n in 18:
						var p: Vector2 = e[1].lerp(e[2], n / 17.0) + Vector2(0, sin(n * 0.37) * 5.0)
						var on := 0.55 + 0.45 * sin(_t * 2.0 + n * 1.9)
						draw_circle(p, 3.0, Color(1.0, 0.85, 0.45, 0.10 * on))
						draw_rect(Rect2(p.round(), Vector2.ONE), Color(1.0, 0.92, 0.6, 0.5 + 0.5 * on))
	for b in _bits:
		var k: float = b.life / b.of
		var at: Vector2 = b.at.round()
		match b.k:
			"smoke":
				var s: float = b.s + (1.0 - k) * 6.0
				draw_rect(Rect2(at - Vector2.ONE * s / 2.0, Vector2.ONE * s), Color(0.75, 0.75, 0.8, 0.28 * k))
			"steam":
				draw_rect(Rect2(at, Vector2(1, 2)), Color(1, 1, 1, 0.5 * k))
			"spark":
				draw_rect(Rect2(at, Vector2.ONE), Color(1.0, 0.9, 0.5, k) if k > 0.4 else Color(1.0, 0.55, 0.2, k * 2.0))
			"dust":
				draw_rect(Rect2(at, Vector2.ONE), Color(1, 1, 0.9, 0.28 * sin(k * PI)))
			"drop":
				draw_rect(Rect2(at, Vector2(1, 3)), Color(0.6, 0.8, 1.0, 0.7))
			"flash":
				draw_circle(at, 4.0, Color(1, 1, 1, 0.35))
				draw_rect(Rect2(at - Vector2.ONE, Vector2(3, 3)), Color.WHITE)
			"bird":
				var up := sin(_t * 11.0 + b.s) > 0.0
				draw_rect(Rect2(at + Vector2(-2, -1 if up else 0), Vector2(2, 1)), Color(0.1, 0.1, 0.16, 0.8))
				draw_rect(Rect2(at + Vector2(1, -1 if up else 0), Vector2(2, 1)), Color(0.1, 0.1, 0.16, 0.8))
				draw_rect(Rect2(at, Vector2.ONE), Color(0.1, 0.1, 0.16, 0.9))
			"car":
				var way: Vector2 = b.v.normalized()
				var flip := Vector2(way.x, way.y)
				draw_colored_polygon(PackedVector2Array([at - flip * 4 + Vector2(0, -3), at + flip * 4 + Vector2(0, -3), at + flip * 5, at - flip * 5]), b.c)
				draw_colored_polygon(PackedVector2Array([at - flip * 2.5 + Vector2(0, -5), at + flip * 1.5 + Vector2(0, -5), at + flip * 2.5 + Vector2(0, -3), at - flip * 3 + Vector2(0, -3)]), Color(0.16, 0.2, 0.28))
				if dark:
					draw_colored_polygon(PackedVector2Array([at + flip * 5 + Vector2(0, -2), at + flip * 22 + Vector2(0, -6), at + flip * 22 + Vector2(0, 5)]), Color(1.0, 0.95, 0.7, 0.16))
					draw_rect(Rect2((at - flip * 5 + Vector2(0, -2)).round(), Vector2.ONE), Color("ff4030"))
			"pass":
				draw_rect(Rect2(at + Vector2(0, -4), Vector2(9, 3)), b.c)
				draw_rect(Rect2(at + Vector2(2, -6), Vector2(5, 2)), b.c.darkened(0.3))
