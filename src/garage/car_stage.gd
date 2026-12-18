class_name CarStage
extends Control
## Your car on the garage floor, with everything fitted to it: another car drives in from the left, then idles with
## its engine running.

const FLOOR_Y := 52.0
const DRIVE_IN_S := 0.9

var view := CarView.new()
var _shown := ""
var _t := DRIVE_IN_S
var _dust := RaceFx.new()


func _init() -> void:
	custom_minimum_size = Vector2(384, 58)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	add_child(_dust)


## Shows the car; a different one than before drives in.
func show_car(build: CarBuild, livery: Livery) -> void:
	view.model_id = build.model.id
	view.livery = livery
	view.tyre_part = build.parts.tyres.id if build.parts.has("tyres") else ""
	view.wheel_part = build.parts.wheels.id if build.parts.has("wheels") else ""
	var key := "%s %d" % [build.model.id, build.km]
	if _shown != "" and key != _shown:
		_t = 0.0
	_shown = key
	_place()
	view.queue_redraw()


func is_driving_in() -> bool:
	return _t < DRIVE_IN_S


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var was := view.position.x
	_t = minf(_t + delta, DRIVE_IN_S)
	_place()
	var speed := (view.position.x - was) / maxf(delta, 0.001)
	view.animate(speed, -speed / 60.0 if is_driving_in() else 0.0, {"rpm": 900.0 if speed < 1.0 else 2500.0}, delta, 1.0)
	_dust.ground_y = FLOOR_Y
	if speed < 1.0:
		_dust.idle_exhaust(view.position + Vector2(view.tail_x(), -7), delta)
	_dust.advance(delta)


func _place() -> void:
	var w := view.sprite_rect().size.x if view.sprite_rect().size.x > 0.0 else 108.0
	var stop := roundf((custom_minimum_size.x + w) / 2.0)
	var k := _t / DRIVE_IN_S
	view.position = Vector2(lerpf(-10.0, stop, 1.0 - pow(1.0 - k, 3.0)), FLOOR_Y)


func _draw() -> void:
	draw_rect(Rect2(60, FLOOR_Y - 1, 264, 1), Color("3a4056"))
	draw_rect(Rect2(60, FLOOR_Y, 264, 3), Color(0, 0, 0, 0.35))
