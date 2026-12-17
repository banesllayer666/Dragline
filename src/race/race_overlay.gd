class_name RaceOverlay
extends Node2D
## Over the track, under the dashboard: speed streaks, the banner that swings in (won, lost, a surprise tonight) and
## confetti for a winner.

const SLIDE_S := 0.28

var speed_mps := 0.0
var _t := 0.0
var _dice := RandomNumberGenerator.new()
var _streaks: Array[Vector3] = []  ## x, y, length
var _banner := ""
var _banner_colour := Color.WHITE
var _banner_t := 0.0
var _banner_s := 0.0
var _banner_y := 92.0
## How far left a banner may begin: not over the thermometer while it is up.
var left := 8.0
var _confetti: Array[Dictionary] = []


func banner() -> String:
	return _banner


func confetti_count() -> int:
	return _confetti.size()


## Shows `text` for `seconds` (0 = until cleared).
func show_banner(text: String, colour: Color, seconds := 0.0, y := 92.0) -> void:
	_banner = text
	_banner_colour = colour
	_banner_t = 0.0
	_banner_s = seconds
	_banner_y = y
	queue_redraw()


func celebrate() -> void:
	if Settings.calm:
		return
	for i in 70:
		_confetti.append({"at": Vector2(_dice.randf_range(10, 290), _dice.randf_range(-120, -4)), "v": _dice.randf_range(45, 95), "w": _dice.randf_range(0, TAU),
			"c": [Color("ff9a3c"), Color("4ad0ff"), Color("7aff8a"), Color("ff6a6a"), Color("ffe08a"), Color("c08aff")][i % 6]})


func clear() -> void:
	_banner = ""
	_confetti.clear()
	queue_redraw()


func advance(dt: float) -> void:
	_t += dt
	_banner_t += dt
	if _banner != "" and _banner_s > 0.0 and _banner_t >= _banner_s:
		_banner = ""
	var want := int(clampf((speed_mps - 25.0) / 55.0, 0.0, 1.0) * 16.0) if not Settings.calm else 0
	while _streaks.size() < want:
		_streaks.append(Vector3(_dice.randf_range(480, 640), _dice.randf_range(70, 228), _dice.randf_range(14, 46)))
	var next: Array[Vector3] = []
	for s in _streaks:
		s.x -= (340.0 + speed_mps * 9.0) * dt
		if s.x + s.z > 0.0:
			next.append(s)
	_streaks = next
	var falling: Array[Dictionary] = []
	for c in _confetti:
		c.at.y += c.v * dt
		if c.at.y < 236.0:
			falling.append(c)
	_confetti = falling
	queue_redraw()


func _draw() -> void:
	var glow := clampf((speed_mps - 25.0) / 55.0, 0.0, 1.0)
	for s in _streaks:
		draw_rect(Rect2(roundf(s.x), roundf(s.y), s.z, 1), Color(0.85, 0.92, 1.0, 0.22 * glow))
	for c in _confetti:
		var wide := 1.0 + 2.0 * absf(sin(_t * 7.0 + c.w))
		draw_rect(Rect2((c.at + Vector2(sin(_t * 3.0 + c.w) * 5.0, 0)).round(), Vector2(roundf(wide), 3)), c.c)
	if _banner == "":
		return
	var font := PixelSkin.font("strong")
	var words := Lang.t(_banner)
	var fs := 20 if words.length() < 14 else 10
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 24.0
	var k := clampf(_banner_t / SLIDE_S, 0.0, 1.0)
	if _banner_s > 0.0:
		k = minf(k, clampf((_banner_s - _banner_t) / SLIDE_S, 0.0, 1.0))
	var x := lerpf(-w - 4.0, maxf(left, 152.0 - w / 2.0), 1.0 - pow(1.0 - k, 3.0))
	var h := fs + 10.0
	draw_rect(Rect2(x - 2, _banner_y - 2, w + 4, h + 4), Color("0c0c14"))
	draw_rect(Rect2(x, _banner_y, w, h), Color("1a1c26"))
	draw_rect(Rect2(x, _banner_y, 4, h), _banner_colour)
	draw_rect(Rect2(x, _banner_y + h - 2, w, 2), _banner_colour)
	draw_string(font, Vector2(x + 13, _banner_y + fs + 1), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _banner_colour.lightened(0.35))
