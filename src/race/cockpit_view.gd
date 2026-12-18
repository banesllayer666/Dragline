class_name CockpitView
extends Control
## The race from the driver's seat, in the round: your car's inside (Cabin3D) and its nose (Car3D), the strip with its
## lights, boards, people and finish (SeatStrip), the others as whole cars (Car3D) beside you, and a mirror that shows what
## is behind. Moving the mouse to the sides (or the right stick) looks round. It only looks at the race.
## The strip: x = metres from the start, z = metres to the right of your lane's middle.

const LANE_M := 3.7
const SIZE := Vector2i(480, 270)
const MIRROR := Vector2i(188, 46)
## Own car and inside are on a layer of their own: the mirror doesn't see them.
const OWN := 2
const FOV := 58.0
const LOOK_MAX := 1.25

var model_id := ""
var livery: Livery = null
var driver_look: DriverLook = null
var tyre_part := ""
var wheel_part := ""
var frame_part := ""
var venue_id := ""
var run: DragRun = null
## The others: {"run": DragRun, "model", "livery": Livery, "tyre", "wheel", "front": metres (it keeps rolling after the line), "pitch", "side": lanes to the right}.
var others: Array[Dictionary] = []
## Where your front is, as drawn, and how fast.
var front_m := 0.0
var speed_mps := 0.0
## Engine revs as shown; negative = the car's own.
var revs := -1.0
## How the body sits (CarView.pitch), the kick of the moment (0..1) and the lit lamps.
var pitch := 0.0
var trauma := 0.0
## A car that hangs to one side (0..1) or comes round (radians); see MishapShow.
var pull := 0.0
var yaw := 0.0
var lit: Array[String] = []
## How dark the rubber is in your lane (x) and the others (y), and where each has a bump (0 = none): see Lanes.
var lane_ink := Vector2.ONE
var lane_bump := Vector2.ZERO
## The line when it isn't the run's own (a head start), and somebody with a flag instead of lights.
var finish_m := 0.0
var flag_start := false
## Pictures made (tests check that it works headless).
var draw_count := 0

var world := Node3D.new()
var strip: SeatStrip = null
var cabin: Cabin3D = null
var nose: Car3D = null
var rivals: Array[Car3D] = []
var camera := Camera3D.new()

var _view := SubViewport.new()
var _mirror_view := SubViewport.new()
var _mirror_cam := Camera3D.new()
var _own := Node3D.new()
var _built := ""
var _strip_built := ""
var _rivals_built := ""
var _t := 0.0
var _rush := 0.0
var _last_speed := 0.0
var _push := 0.0
var _head := Vector3.ZERO
var _look := Vector2.ZERO


static func has_art(id: String) -> bool:
	return CockpitData.CARS.has(id)


func _init() -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.size = SIZE * 2
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_view.add_child(world)
	_mirror_view.size = MIRROR
	_mirror_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.add_child(_mirror_view)
	_mirror_view.add_child(_mirror_cam)
	_mirror_cam.cull_mask = 1
	_mirror_cam.fov = 18.0
	_mirror_cam.far = 900.0
	camera.near = 0.04
	camera.far = 1200.0
	camera.fov = FOV
	world.add_child(camera)
	world.add_child(_own)
	var pic := TextureRect.new()
	pic.texture = _view.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.size = SIZE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)


func _ready() -> void:
	visibility_changed.connect(_wake)
	_wake()


## It costs nothing while nobody looks through it.
func _wake() -> void:
	var on := is_visible_in_tree()
	for v in [_view, _mirror_view]:
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on:
		camera.make_current()
		_mirror_cam.make_current()


func advance(dt: float) -> void:
	if model_id == "":
		return
	draw_count += 1
	_t += dt
	_build()
	var push := clampf((speed_mps - _last_speed) / maxf(dt, 0.001), -30.0, 45.0)
	_last_speed = speed_mps
	_push = lerpf(_push, push, minf(1.0, dt * 8.0))
	var racing := run != null and run.phase == DragRun.Phase.RUNNING
	_rush = move_toward(_rush, 1.0 if racing and run.car.nos_active else 0.0, dt * 3.0)
	var slides := racing and run.car.wheelspin
	var sway := sin(_t * 5.3) * 0.16 + sin(_t * 13.0) * 0.06 if slides else 0.0
	sway += pull * 0.5
	cabin.advance(run, revs if revs >= 0.0 or run == null else run.car.engine_rpm, speed_mps, _push, sway, dt)
	_own.position = Vector3(front_m - cabin.shape.length / 2.0, 0, pull * 0.45)
	_own.rotation.y = -yaw
	nose.settle(pitch)
	cabin.transform = nose.body.transform
	nose.advance(speed_mps, dt)
	nose.steer(sway * 0.5)
	_place_camera(sway, dt)
	_place_rivals(dt)
	strip.light_up(lit)
	if slides or (run != null and run.phase == DragRun.Phase.STAGING and run.car.wheel_speed_mps > 4.0):
		var w := cabin.shape.wheels[0]
		strip.puff(-1, _own.position + Vector3(w.x - 0.3, 0.2, cabin.shape.width * randf_range(-0.5, 0.5)), dt)
	strip.advance(front_m, camera.position.x, dt)
	queue_redraw()


func _draw() -> void:
	if _rush > 0.0 and not Settings.calm:
		for i in 4:
			draw_rect(Rect2(0, 0, SIZE.x, SIZE.y).grow(-i * 5.0), Color(0.35, 0.7, 1.0, 0.07 * _rush), false, 5.0)


func _place_camera(sway: float, dt: float) -> void:
	# Your head is pushed back when it pulls, and your eyes go where you point.
	var lean := Vector3(clampf(-_push * 0.0034, -0.09, 0.07), 0.0, sway * 0.03)
	if Settings.shake:
		var rough := clampf(speed_mps / 70.0, 0.0, 1.0) * 0.0022 + trauma * trauma * 0.016
		if run != null and speed_mps < 1.5:
			rough += 0.0016 * clampf(run.car.engine_rpm / 7000.0, 0.0, 1.0)
		lean += Vector3(sin(_t * 61.0), cos(_t * 73.0), sin(_t * 47.0)) * rough
	_head = _head.lerp(lean, minf(1.0, dt * 12.0))
	_look = _look.lerp(_wanted_look(), minf(1.0, dt * 8.0))
	var eye: Vector3 = _own.transform * (cabin.transform * (cabin.eye + _head))
	camera.position = eye
	camera.rotation = Vector3(-0.13 + _look.y + pitch * 0.6, -PI / 2 - _look.x - yaw, sway * 0.03)
	camera.fov = FOV + clampf(speed_mps / 90.0, 0.0, 1.0) * 9.0 * (0.0 if Settings.calm else 1.0) + _rush * 5.0
	_mirror_cam.position = eye + Vector3(-cabin.eye.x - cabin.shape.length / 2.0 - 0.1, 0.25, -cabin.eye.z)
	_mirror_cam.rotation = Vector3(-0.05, PI / 2, 0)


## Left and right (and a little up and down), in radians: the mouse near the sides of the screen, or the right stick.
func _wanted_look() -> Vector2:
	var out := Vector2.ZERO
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return out
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.2:
		return Vector2(stick.x * LOOK_MAX, -stick.y * 0.3)
	var m := (get_global_mouse_position() - Vector2(SIZE) / 2.0) / (Vector2(SIZE) / 2.0)
	if absf(m.x) > 0.45 and absf(m.x) <= 1.0 and absf(m.y) < 0.62:
		out.x = signf(m.x) * smoothstep(0.45, 1.0, absf(m.x)) * LOOK_MAX
	return out


func _build() -> void:
	var finish := finish_m if finish_m > 0.0 else (run.finish_m if run != null else Timeslip.QUARTER_M)
	var key := str([venue_id, finish, _sides(), lane_ink, lane_bump, flag_start])
	if key != _strip_built:
		_strip_built = key
		if strip != null:
			strip.free()
		strip = SeatStrip.make(venue_id, finish, _sides(), flag_start)
		strip.set_lanes(lane_ink, lane_bump)
		world.add_child(strip)
	key = str([model_id, livery.to_dict() if livery != null else {}, tyre_part, wheel_part, frame_part, driver_look.to_dict() if driver_look != null else {}])
	if key != _built:
		_built = key
		for n in [cabin, nose]:
			if n != null:
				n.free()
		nose = Car3D.make(model_id, livery, tyre_part, true, wheel_part)
		_own.add_child(nose)
		cabin = Cabin3D.make(model_id, livery, driver_look, _mirror_view.get_texture(), frame_part)
		_own.add_child(cabin)
		nose.set_light(0.78, Color(0.94, 0.95, 1.0), 0.0)
		cabin.set_light(0.98, Color(0.96, 0.96, 1.0), 0.0)
		_to_layer(_own, OWN)
	key = str(others.map(func(o): return [o.model, o.livery.to_dict() if o.get("livery") != null else {}, o.get("tyre", ""), o.get("wheel", "")]))
	if key != _rivals_built:
		_rivals_built = key
		for r in rivals:
			r.free()
		rivals.clear()
		for o in others:
			var r := Car3D.make(o.model, o.get("livery"), o.get("tyre", ""), false, o.get("wheel", ""))
			r.set_light(0.86, Color(0.95, 0.96, 1.0), 1.0)
			world.add_child(r)
			rivals.append(r)


static func _to_layer(n: Node, layer: int) -> void:
	if n is VisualInstance3D:
		n.layers = layer
	for c in n.get_children():
		if not c is Viewport:
			_to_layer(c, layer)


## How many lanes there are to your left (negative) and right.
func _sides() -> Vector2:
	var out := Vector2.ZERO
	for o in others:
		out.x = minf(out.x, float(o.side))
		out.y = maxf(out.y, float(o.side))
	if out == Vector2.ZERO:  # a strip has two lanes, and alone you are in the right one
		out.x = -1.0
	return out


func _place_rivals(dt: float) -> void:
	for i in rivals.size():
		var o := others[i]
		var r := rivals[i]
		var was := r.position.x
		r.position = Vector3(float(o.front) - r.shape.length / 2.0, 0, float(o.side) * LANE_M)
		r.settle(float(o.get("pitch", 0.0)))
		var theirs: DragRun = o.run
		var racing := theirs != null and theirs.phase == DragRun.Phase.RUNNING
		r.nos_on = racing and theirs.car.nos_active
		r.advance(theirs.car.wheel_speed_mps if theirs != null and theirs.phase != DragRun.Phase.FINISHED else clampf((r.position.x - was) / maxf(dt, 0.001), 0.0, 130.0), dt)
		if racing and theirs.car.wheelspin:
			strip.puff(i, r.position + Vector3(r.shape.wheels[0].x - 0.3, 0.2, r.shape.width * randf_range(-0.45, 0.45)), dt)
