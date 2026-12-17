class_name Trip
extends Control
## The drive from one place to the next: your car on the road for a moment while the clock goes on. A click skips it.

const LASTS_S := 1.15

var _t := 0.0
var _from_h := 0.0
var _to_h := 0.0
var _where := ""
var _minutes := 0
var _car := CarView.new()
var _ground := ColorRect.new()


static func show_over(parent: Node, where: String, minutes: int, from_h: float, to_h: float, model_id: String, livery: Livery) -> Trip:
	var t := Trip.new()
	t._where = where
	t._minutes = minutes
	t._from_h = from_h
	t._to_h = to_h
	t._car.model_id = model_id
	t._car.livery = livery
	parent.add_child(t)
	return t


func _init() -> void:
	size = Vector2(480, 270)
	z_index = 50
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ground.size = size
	_ground.color = Color("0c0e16")
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ground)
	add_child(_car)
	_car.own_smoke = false


func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / LASTS_S, 0.0, 1.0)
	_car.position = Vector2(lerpf(130.0, 420.0, k), 170)
	_car.animate(26.0, 2.0 if k < 0.5 else -2.0, {"rpm": 3200.0}, delta, 24.0)
	modulate.a = 1.0 - smoothstep(0.86, 1.0, k)
	queue_redraw()
	if k >= 1.0:
		queue_free()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		queue_free()


func _draw() -> void:
	pass


func _ready() -> void:
	var over := Control.new()
	over.size = size
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(over)
	move_child(over, 1)
	over.draw.connect(_road.bind(over))
	set_meta("over", over)
	var text := Control.new()
	text.size = size
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(text)
	text.draw.connect(_words.bind(text))
	set_meta("text", text)
	get_tree().process_frame.connect(_redraw)


func _redraw() -> void:
	if is_inside_tree():
		(get_meta("over") as Control).queue_redraw()
		(get_meta("text") as Control).queue_redraw()


func _road(c: Control) -> void:
	var day := _from_h < 18.0
	c.draw_rect(Rect2(0, 60, 480, 112), Color("5a86b8") if day else Color("1a2040"))
	for i in 12:  # hills and houses going by at two speeds
		var x := fposmod(i * 52.0 - _t * 60.0, 600.0) - 60.0
		c.draw_rect(Rect2(roundf(x), 118 - (i * 37) % 22, 40, 60), Color("3c5a6a") if day else Color("141a30"))
	for i in 9:
		var x := fposmod(i * 70.0 - _t * 230.0, 620.0) - 60.0
		c.draw_rect(Rect2(roundf(x), 96, 2, 72), Color("2a2c34"))
		c.draw_rect(Rect2(roundf(x) - 3, 95, 9, 2), Color("3a3c44") if day else Color("ffe08a"))
	c.draw_rect(Rect2(0, 164, 480, 26), Color("34343e"))
	for i in 12:
		var x := fposmod(i * 48.0 - _t * 420.0, 576.0) - 48.0
		c.draw_rect(Rect2(roundf(x), 180, 24, 2), Color("d8d0a0"))
	c.draw_rect(Rect2(0, 190, 480, 3), Color("22222a"))


func _words(c: Control) -> void:
	var k := clampf(_t / LASTS_S * 1.2, 0.0, 1.0)
	var m := int(lerpf(_from_h, _to_h, k) * 60.0)
	var head := PixelSkin.font("head")
	c.draw_string(head, Vector2(0, 44), Lang.t("On the way to: %s") % Lang.t(_where), HORIZONTAL_ALIGNMENT_CENTER, 480, 16, PixelSkin.C_TEXT)
	c.draw_string(head, Vector2(0, 222), "%02d:%02d" % [m / 60 % 24, m % 60], HORIZONTAL_ALIGNMENT_CENTER, 480, 24, PixelSkin.C_ACCENT)
	c.draw_string(PixelSkin.font(), Vector2(0, 238), Lang.t("%d minutes on the road") % _minutes, HORIZONTAL_ALIGNMENT_CENTER, 480, PixelSkin.FONT_SIZE, PixelSkin.C_DIM)
