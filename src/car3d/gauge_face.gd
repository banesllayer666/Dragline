class_name GaugeFace
extends Node2D
## The instruments of a car as one picture (SIZE), drawn anew every frame: round dials with needles, the half-round
## speedometer of the fifties or a display, in the car's own arrangement and colours or the ones the player chose.

const SIZE := Vector2(320, 112)
const TOP_MPH := 223.694  # 360 km/h, what the dial says
## Arrangements: [what, x, y, radius].
const LAYOUTS := {
	"twin": [["rpm", 88, 56, 47], ["mph", 232, 56, 47], ["boost", 160, 31, 21], ["nos", 160, 80, 21]],
	"twin_row": [["rpm", 122, 56, 46], ["mph", 222, 56, 46], ["boost", 44, 60, 25], ["nos", 291, 60, 25]],
	"single": [["mph", 160, 56, 52], ["rpm", 70, 60, 34], ["nos", 248, 60, 34]],
	"giant": [["rpm", 160, 56, 54], ["mph", 64, 62, 36], ["boost", 246, 34, 22], ["nos", 246, 82, 22]],
	"centre": [["rpm", 160, 56, 54], ["mph", 64, 60, 38], ["boost", 252, 33, 22], ["nos", 252, 81, 22]],
	"five": [["rpm", 160, 56, 52], ["mph", 246, 58, 35], ["boost", 78, 58, 35], ["nos", 20, 64, 19]],
	"many": [["mph", 78, 56, 44], ["rpm", 176, 56, 44], ["boost", 250, 33, 21], ["nos", 250, 80, 21]],
	"half": [["half", 160, 104, 96], ["rpm", 40, 66, 34], ["nos", 284, 66, 30]],
}
const KINDS := {"wide": "half", "twin": "twin", "twin_row": "twin_row", "single": "single", "pods": "many", "oval": "twin_row", "square": "twin", "many": "many",
	"five": "five", "centre": "centre", "giant": "giant", "mini": "single", "digital": "screen", "race": "race"}
## What the player can fit instead: [arrangement ("" = the car's own), face, figures, needle].
const STYLES := {"white": ["", "e8e8ec", "202028", "e0302a"], "black": ["twin", "0c0c10", "f0f0f0", "ff5a2a"], "cream": ["", "e8dcc0", "2a2018", "a01818"],
	"display": ["screen", "05070c", "e8f0ff", "ff4a3a"], "race": ["race", "0a0c0a", "f0f0f0", "ff3a2a"]}

var layout := "twin"
var face := Color("101014")
var ink := Color("e8e8e8")
var needle := Color("e0702a")
var accent := Color("4ad0ff")
var ring_c := Color("b8b8c0")
var run: DragRun = null
var needles := {"rpm": 0.0, "mph": 0.0, "boost": 0.0, "nos": 0.0}


## Takes the car's own instruments, or the ones its owner fitted.
func set_up(c: Dictionary, l: Livery) -> void:
	layout = KINDS.get(c.get("dials", "twin"), "twin")
	face = Color(c.dial_c)
	ink = Color(c.ink)
	needle = Color(c.needle)
	accent = Color(c.accent)
	ring_c = {"chrome": Color("c8ccd4"), "brass": Color("c8a050")}.get(c.get("ring", "flat"), Color("2c2e36"))
	if l != null and STYLES.has(l.cab_gauges):
		var s: Array = STYLES[l.cab_gauges]
		layout = layout if s[0] == "" else s[0]
		if s[0] == "" and layout in ["screen", "race"]:
			layout = "twin"
		face = Color(s[1])
		ink = Color(s[2])
		needle = Color(s[3])
	if l != null and l.cab_glow != "":
		accent = Color(l.cab_glow)


func set_needle(what: String, to: float, dt: float) -> void:
	needles[what] = lerpf(float(needles[what]), clampf(to, 0.0, 1.0), minf(1.0, dt * 14.0))


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("0b0b0f"))
	if layout == "screen":
		_screen(Rect2(14, 8, 292, 96))
	elif layout == "race":
		_dial("rpm", Vector2(104, 56), 53.0)
		_screen(Rect2(170, 14, 140, 84))
	else:
		for d in LAYOUTS[layout]:
			if d[0] == "half":
				_half(Vector2(d[1], d[2]), d[3])
			else:
				_dial(d[0], Vector2(d[1], d[2]), d[3])
	_lamps()


func redline() -> float:
	return maxf(run.car.spec.rev_limiter_rpm, 1.0) if run != null else 7000.0


## How far the rev counter goes: a thousand past the limiter.
func rpm_top() -> float:
	return ceilf(redline() / 1000.0) * 1000.0 + 1000.0


func _dial(what: String, p: Vector2, r: float) -> void:
	draw_circle(p, r, ring_c)
	draw_circle(p, r - 2.5, face)
	draw_circle(p, r * 0.8, Color(accent, 0.07))
	var small := r < 28.0
	var steps := int(rpm_top() / 1000.0) if what == "rpm" else (12 if what == "mph" else 4)
	var font := PixelSkin.font("strong")
	for i in steps + 1:
		var v := Vector2.from_angle(deg_to_rad(135.0 + 270.0 * i / steps))
		var hot := what == "rpm" and i * 1000.0 >= redline() - 250.0
		draw_line(p + v * r * 0.74, p + v * r * 0.9, Color("ff4434") if hot else ink, 2.0)
		if not small and (what == "rpm" or i % 2 == 0):
			var fs := 11 if r > 40.0 else 9
			draw_string(font, p + v * r * 0.55 + Vector2(-12, fs * 0.36), str(i if what == "rpm" else i * 30), HORIZONTAL_ALIGNMENT_CENTER, 24, fs, Color("ff6a5a") if hot else ink)
	if not small:
		for i in steps:
			var v := Vector2.from_angle(deg_to_rad(135.0 + 270.0 * (i + 0.5) / steps))
			draw_line(p + v * r * 0.82, p + v * r * 0.9, Color(ink, 0.6), 1.0)
	var title: String = {"rpm": "x1000", "mph": "km/h", "boost": "BAR", "nos": "NOS"}[what]
	draw_string(font, p + Vector2(-r, r * 0.74), title, HORIZONTAL_ALIGNMENT_CENTER, r * 2, 8 if not small else 7, Color(ink, 0.75))
	var a := deg_to_rad(135.0 + 270.0 * float(needles[what]))
	var v := Vector2.from_angle(a)
	draw_line(p - v * r * 0.2, p + v * r * 0.84, Color(0, 0, 0, 0.5), 5.0)
	draw_line(p - v * r * 0.2, p + v * r * 0.84, needle, 3.0)
	draw_circle(p, r * 0.12, Color("1a1a20"))
	draw_circle(p, r * 0.06, needle)


func _half(foot: Vector2, r: float) -> void:
	draw_circle(foot, r, ring_c)
	draw_circle(foot, r - 3.0, face)
	draw_rect(Rect2(foot.x - r, foot.y, r * 2, 120), Color("0b0b0f"))
	for i in 13:
		var v := Vector2.from_angle(PI + PI * (0.05 + 0.9 * i / 12.0))
		draw_line(foot + v * r * 0.84, foot + v * r * 0.94, ink, 2.0)
		if i % 2 == 0:
			draw_string(PixelSkin.font("strong"), foot + v * r * 0.68 + Vector2(-14, 4), str(i * 30), HORIZONTAL_ALIGNMENT_CENTER, 28, 11, ink)
	var b := Vector2.from_angle(PI + PI * (0.05 + 0.9 * float(needles.mph)))
	draw_line(foot, foot + b * r * 0.86, needle, 3.0)
	draw_circle(foot, 7.0, Color("2a2a30"))


func _screen(b: Rect2) -> void:
	draw_rect(b, Color("05070c"))
	draw_rect(b, Color(accent, 0.08))
	var revs := float(needles.rpm) * rpm_top() / redline()
	var n := 26
	for i in n:
		var k := i / float(n - 1)
		var col := Color("ff4434") if k > 0.88 else (Color("ffc23a") if k > 0.74 else accent)
		var tall := b.size.y * (0.16 + 0.12 * k)
		draw_rect(Rect2(b.position.x + 4 + i * (b.size.x - 8) / n, b.position.y + b.size.y * 0.32 - tall, (b.size.x - 8) / n - 1.5, tall), col if k <= revs else Color(1, 1, 1, 0.1))
	var head := PixelSkin.font("head")
	var fs := int(b.size.y * 0.46)
	var y := b.position.y + b.size.y * 0.78
	draw_string(head, Vector2(b.position.x, y), "%d" % roundi(Units.kmh(float(needles.mph) * TOP_MPH)), HORIZONTAL_ALIGNMENT_CENTER, b.size.x, fs, Color("f0f4ff"))
	draw_string(PixelSkin.font("strong"), Vector2(b.position.x + 6, y), "km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.6))
	if run != null:
		draw_string(head, Vector2(b.end.x - 44, y), "-" if run.car.is_shifting else str(run.car.gear), HORIZONTAL_ALIGNMENT_RIGHT, 38, int(fs * 0.8), accent)
	var half := b.size.x / 2.0 - 8.0
	for s in [["nos", b.position.x + 4, Color("5ab4ff")], ["boost", b.position.x + half + 12.0, accent]]:
		draw_rect(Rect2(s[1], b.end.y - 8, half, 5), Color(1, 1, 1, 0.12))
		draw_rect(Rect2(s[1], b.end.y - 8, half * float(needles[s[0]]), 5), s[2])


## The shift light, over everything.
func _lamps() -> void:
	if run == null or not run.car.shift_light_on():
		return
	draw_circle(Vector2(160, 9), 13.0, Color(1.0, 0.2, 0.15, 0.35))
	draw_circle(Vector2(160, 9), 8.0, Color("ff3030"))
