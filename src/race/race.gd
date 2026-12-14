extends Node2D
## Playable solo pass: reads the input map, steps the DragRun at 120 Hz, drives the views.

const DT := 1.0 / 120.0
const GARAGE_SCENE := "res://src/garage/garage.tscn"
const PX_PER_M := 24.0
const GROUND_Y := 214.0
const CAMERA_LEAD_PX := 80.0
const CHUTE_DECEL_MPS2 := 8.0
const SKY_COLOR := Color("1b1f3a")

var run: DragRun
var tree_type := ChristmasTree.TreeType.PRO
var spec: CarSpec
var track_view: TrackView
var car_view: CarView
var camera: Camera2D
var hud: Hud
var timeslip_panel: TimeslipPanel
## Replaced in tests; switches scenes in the game.
var scene_changer: Callable = func(path: String): get_tree().change_scene_to_file(path)

var _view_front_m := 0.0
var _coast_speed := 0.0


func _ready() -> void:
	RenderingServer.set_default_clear_color(SKY_COLOR)
	spec = Session.build.to_spec()
	track_view = TrackView.new()
	track_view.px_per_m = PX_PER_M
	track_view.ground_y = GROUND_Y
	add_child(track_view)
	car_view = CarView.new()
	add_child(car_view)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()
	var ui := CanvasLayer.new()
	add_child(ui)
	hud = Hud.new()
	ui.add_child(hud)
	timeslip_panel = TimeslipPanel.new()
	ui.add_child(timeslip_panel)
	start_new_run(Time.get_ticks_usec())


func start_new_run(seed: int) -> void:
	run = DragRun.new(spec, tree_type, seed)
	_view_front_m = run.front_m
	_coast_speed = 0.0
	hud.run = run
	timeslip_panel.visible = false
	_update_views()


func read_input() -> RunInput:
	return RunInput.make(
		Input.get_action_strength("throttle"),
		Input.is_action_pressed("transbrake"),
		Input.is_action_just_pressed("shift_up"),
		Input.is_action_just_pressed("shift_down"),
		Input.is_action_pressed("nos"))


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_tree"):
		tree_type = ChristmasTree.TreeType.FULL if tree_type == ChristmasTree.TreeType.PRO \
			else ChristmasTree.TreeType.PRO
		start_new_run(Time.get_ticks_usec())
		return
	if Input.is_action_just_pressed("garage"):
		scene_changer.call(GARAGE_SCENE)
		return
	if Input.is_action_just_pressed("restart"):
		start_new_run(Time.get_ticks_usec())
		return
	var was_finished := run.phase == DragRun.Phase.FINISHED
	run.step(read_input(), DT)
	if run.phase == DragRun.Phase.FINISHED:
		if not was_finished:
			_coast_speed = run.car.speed_mps
			timeslip_panel.show_slip(run)
			Session.last_log = run.data_log
			Session.last_slip_lines = timeslip_panel.lines().duplicate()
		_coast_speed = maxf(0.0, _coast_speed - CHUTE_DECEL_MPS2 * DT)
		_view_front_m += _coast_speed * DT
	else:
		_view_front_m = run.front_m
	_update_views()


func _update_views() -> void:
	var x := _view_front_m * PX_PER_M
	car_view.position = Vector2(x, GROUND_Y)
	var wheel_speed := run.car.wheel_speed_mps
	if run.phase == DragRun.Phase.FINISHED:
		wheel_speed = _coast_speed
	hud.display_speed_mps = _coast_speed if run.phase == DragRun.Phase.FINISHED else run.car.speed_mps
	car_view.update_state(wheel_speed, run.car.wheelspin and run.phase == DragRun.Phase.RUNNING,
		run.car.nos_active, DT, PX_PER_M)
	camera.position = Vector2(x + CAMERA_LEAD_PX, 135.0)
	hud.queue_redraw()
