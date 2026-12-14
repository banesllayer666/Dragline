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
## Clickable race buttons: "restart", "tree", "garage".
var buttons := {}

var _pending_shift_up := false
var _pending_shift_down := false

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
	_build_buttons(ui)
	start_new_run(Time.get_ticks_usec())


func start_new_run(seed: int) -> void:
	run = DragRun.new(spec, tree_type, seed)
	_view_front_m = run.front_m
	_coast_speed = 0.0
	hud.run = run
	timeslip_panel.visible = false
	_update_views()


func read_input() -> RunInput:
	var i := RunInput.make(
		Input.get_action_strength("throttle"),
		Input.is_action_pressed("transbrake"),
		Input.is_action_just_pressed("shift_up") or _pending_shift_up,
		Input.is_action_just_pressed("shift_down") or _pending_shift_down,
		Input.is_action_pressed("nos"))
	_pending_shift_up = false
	_pending_shift_down = false
	return i


## Mouse wheel notches press and release in one frame, so they are latched here for read_input.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_pending_shift_up = true
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_pending_shift_down = true


func restart() -> void:
	start_new_run(Time.get_ticks_usec())


func toggle_tree() -> void:
	tree_type = ChristmasTree.TreeType.FULL if tree_type == ChristmasTree.TreeType.PRO \
		else ChristmasTree.TreeType.PRO
	restart()


func go_to_garage() -> void:
	scene_changer.call(GARAGE_SCENE)


func _build_buttons(ui: CanvasLayer) -> void:
	var box := HBoxContainer.new()
	box.position = Vector2(326, 4)
	ui.add_child(box)
	for spec in [["restart", "R restart", restart], ["tree", "T tree", toggle_tree], ["garage", "G garage", go_to_garage]]:
		var b := Button.new()
		b.text = spec[1]
		b.focus_mode = Control.FOCUS_NONE  # Space is the transbrake; never let it click a button
		b.add_theme_font_size_override("font_size", 8)
		b.pressed.connect(spec[2])
		box.add_child(b)
		buttons[spec[0]] = b


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_tree"):
		toggle_tree()
		return
	if Input.is_action_just_pressed("garage"):
		go_to_garage()
		return
	if Input.is_action_just_pressed("restart"):
		restart()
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
