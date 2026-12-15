class_name BackdropView
extends CanvasLayer
## The venue's night scene behind the strip, in screen space: the imported backdrop scaled to the
## screen width, its ground line on the track's far edge, scrolled at a fraction of the camera's
## speed, every other tile mirrored so the edges always meet. Without art: a night sky with hills.

const SCREEN := Vector2(480, 270)
## How much of the camera's movement the backdrop follows.
const FACTOR := 0.05
## Where the ground starts in the pictures, from the top (the brief asks for the bottom quarter).
const GROUND_AT := 0.72
const SKY_TOP := Color("0b1026")
const SKY_LOW := Color("2a3466")
const HILLS := Color("141a2e")

var venue_id := "":
	set(v):
		venue_id = v
		_tex = ArtLibrary.backdrop(v)
		_ground_colour = HILLS
		if _tex != null:
			var img := _tex.get_image()
			if img != null:
				_ground_colour = img.get_pixel(img.get_width() / 2, img.get_height() - 1)
		_canvas.queue_redraw()
## The camera's x in world pixels.
var scroll_x := 0.0:
	set(v):
		scroll_x = v
		_canvas.queue_redraw()
## Screen y of the track's far edge.
var ground_y := 174.0:
	set(v):
		ground_y = v
		_canvas.queue_redraw()
## Times the backdrop was drawn (tests check drawing works headless).
var draw_count := 0
var _tex: Texture2D = null
var _ground_colour := HILLS
var _canvas := Node2D.new()


func _init() -> void:
	layer = -10
	add_child(_canvas)
	_canvas.draw.connect(_draw_backdrop)


func has_art() -> bool:
	return _tex != null


## Where the backdrop tiles go on screen, left to right. A negative width is a mirrored tile: Godot
## flips it in place, so it still covers x .. x + |width|.
func tiles() -> Array:
	if _tex == null:
		return []
	var s := maxf(SCREEN.x / _tex.get_width(), SCREEN.y / _tex.get_height())
	var w := roundf(_tex.get_width() * s)
	var h := roundf(_tex.get_height() * s)
	var y := minf(0.0, roundf(ground_y - h * GROUND_AT))
	var x := -roundf(fposmod(scroll_x * FACTOR, 2.0 * w))
	var out: Array = []
	var k := 0
	while x < SCREEN.x:
		out.append(Rect2(x, y, w if k % 2 == 0 else -w, h))
		x += w
		k += 1
	return out


func _draw_backdrop() -> void:
	draw_count += 1
	if _tex != null:
		_canvas.draw_rect(Rect2(Vector2.ZERO, SCREEN), _ground_colour)
		for r in tiles():
			_canvas.draw_texture_rect(_tex, r, false)
		return
	var bands := 12
	for i in bands:
		var y := SCREEN.y * i / bands
		_canvas.draw_rect(Rect2(0, y, SCREEN.x, SCREEN.y / bands + 1), SKY_TOP.lerp(SKY_LOW, float(i) / bands))
	var rng := RandomNumberGenerator.new()
	rng.seed = venue_id.hash()
	for i in 40:
		_canvas.draw_rect(Rect2(rng.randf() * SCREEN.x, rng.randf() * SCREEN.y * 0.5, 1, 1), Color(1, 1, 1, rng.randf_range(0.4, 0.9)))
	var shift := fposmod(scroll_x * FACTOR, 80.0)
	var pts := PackedVector2Array([Vector2(-shift, SCREEN.y)])
	var x := -shift
	while x <= SCREEN.x + 80.0:
		pts.append(Vector2(x, ground_y - 18.0 + sin((x + scroll_x * FACTOR) * 0.02) * 10.0))
		x += 16.0
	pts.append(Vector2(x - 16.0, SCREEN.y))
	_canvas.draw_colored_polygon(pts, HILLS)
