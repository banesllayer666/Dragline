class_name Turntable
extends SubViewportContainer
## A car on a turning floor, to look at from every side: drag it round (also from above and below), the wheel comes closer.
## Or the same car from its driver's seat, to look round in. Left alone it turns by itself.

const TURN := 0.35

var car: Car3D = null
var cabin: Cabin3D = null
## True = you sit in it.
var inside := false
var yaw := 0.9
var tilt := 0.2
var near := 1.0
## Turns by itself until touched.
var turning := true

var _view := SubViewport.new()
var _cam := Camera3D.new()
var _floor := Solid3D.new()
var _drag := false
var _look := Vector2.ZERO
var _key := ""
var _t := 0.0


func _init(p_size := Vector2(240, 120)) -> void:
	size = p_size
	custom_minimum_size = p_size
	stretch = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	tooltip_text = "Drag to turn it, the mouse wheel comes closer"
	_view.own_world_3d = true
	_view.transparent_bg = true
	add_child(_view)
	_view.add_child(_floor)
	_view.add_child(_cam)
	_cam.fov = 28.0
	_cam.near = 0.04
	var disc := CarShape.Faces.new()
	for k in 28:
		var a := Vector2.from_angle(TAU * k / 28.0)
		var b := Vector2.from_angle(TAU * (k + 1) / 28.0)
		for ring in [[0.0, 3.0], [3.0, 3.12]]:
			disc.quad(Vector3(a.x * ring[0], -0.002, a.y * ring[0]), Vector3(a.x * ring[1], -0.002, a.y * ring[1]), Vector3(b.x * ring[1], -0.002, b.y * ring[1]), Vector3(b.x * ring[0], -0.002, b.y * ring[0]))
	_floor.faces(_floor, disc, _floor.material(null, Color("262a3a")))


## Puts a car on it. The same one in the same look stays as it is.
func show_car(model_id: String, livery: Livery, tyre := "", look: DriverLook = null, wheel := "") -> void:
	var l := livery if livery != null else CarThumb.factory_paint(model_id)
	var key := str([model_id, l.to_dict(), tyre, wheel, inside, look.to_dict() if look != null else {}])
	if key == _key:
		return
	_key = key
	for n in [car, cabin]:
		if n != null:
			n.queue_free()
	cabin = null
	car = Car3D.make(model_id, l, tyre, inside, wheel)
	car.set_light(1.05, Color.WHITE, 0.8)
	_view.add_child(car)
	if inside:
		cabin = Cabin3D.make(model_id, l, look, Solid3D.grey())
		cabin.set_light(1.2, Color.WHITE, 0.0)
		_view.add_child(cabin)
	_place()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or car == null:
		return
	_t += delta
	if turning and not inside and not Settings.calm:
		yaw += delta * TURN
	if cabin != null:
		cabin.advance(null, 0.0, 0.0, 0.0, sin(_t * 0.8) * 0.06, delta)
		if turning:
			_look = Vector2(sin(_t * 0.5) * 0.45, -0.05)
	_place()


func _place() -> void:
	if car == null:
		return
	_floor.visible = not inside
	if inside:
		_cam.fov = 62.0
		_cam.position = cabin.eye
		_cam.rotation = Vector3(-0.2 + _look.y, -PI / 2 - _look.x, 0)
		return
	_cam.fov = 28.0
	var s := car.shape
	var far := maxf(s.length * 1.02, s.height * 2.6) * (1.0 + 0.9 * size.y / maxf(size.x, 1.0)) * 1.08 * near
	var mid := Vector3(0, s.height * 0.45, 0)
	_cam.position = mid + Vector3(cos(yaw) * cos(tilt), sin(tilt), sin(yaw) * cos(tilt)) * far
	_cam.look_at(mid)
	_floor.visible = tilt > 0.0  # from below you see the car, not the floor


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_drag = event.pressed
				turning = false
				accept_event()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed and not inside:
					near = clampf(near * (0.9 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 0.45, 1.4)
					accept_event()
	elif event is InputEventMouseMotion and _drag:
		turn(event.relative * 0.012)
		accept_event()


## Turns it by hand (also the arrow buttons and a gamepad).
func turn(by: Vector2) -> void:
	turning = false
	if inside:
		_look = Vector2(clampf(_look.x - by.x, -2.4, 2.4), clampf(_look.y + by.y, -0.6, 0.5))
	else:
		yaw += by.x
		tilt = clampf(tilt + by.y, -0.9, 1.45)
	_place()
