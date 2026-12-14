class_name DragRun
extends RefCounted
## One solo pass: creep into the beams, arm the tree with the transbrake, launch, finish.
## Positions are the car's front in metres from the start line (stage beam at 0).

enum Phase { STAGING, STAGED, TREE, RUNNING, FINISHED }

const START_FRONT_M := -1.5
const PRE_STAGE_M := -0.178
const STAGE_M := 0.0
## Rolling past the rollout point while staging means the car has left the beam.
const DEEP_LIMIT_M := Timeslip.ROLLOUT_M
const CREEP_SPEED_MPS := 0.5
const TREE_DELAY_MIN_S := 0.6
const TREE_DELAY_MAX_S := 1.2

var phase := Phase.STAGING
var time_s := 0.0
var front_m := START_FRONT_M
var car: CarSim
var tree: ChristmasTree = null
var timeslip: Timeslip = null
var disqualified_reason := ""
var data_log := DataLog.new()

var tree_type: ChristmasTree.TreeType
var _rng := RandomNumberGenerator.new()
var _launch_front_m := 0.0
var _launch_time_s := 0.0


func _init(car_spec: CarSpec, p_tree_type: ChristmasTree.TreeType, seed: int) -> void:
	car = CarSim.new(car_spec)
	tree_type = p_tree_type
	_rng.seed = seed


func pre_stage_lit() -> bool:
	return front_m >= PRE_STAGE_M


func stage_lit() -> bool:
	return front_m >= STAGE_M


func step(input: RunInput, dt: float) -> void:
	if phase == Phase.FINISHED:
		return
	var prev_time := time_s
	var prev_front := front_m
	time_s += dt
	match phase:
		Phase.STAGING, Phase.STAGED:
			_step_staging(input, dt)
		Phase.TREE:
			car.step(input, dt)
			if not input.transbrake:
				_launch_front_m = front_m
				_launch_time_s = time_s
				phase = Phase.RUNNING
		Phase.RUNNING:
			var running := RunInput.make(input.throttle, false, input.shift_up,
				input.shift_down, input.nos)
			car.step(running, dt)
			front_m = _launch_front_m + car.distance_m
			data_log.record(time_s - _launch_time_s - dt, car)
	if timeslip != null:
		timeslip.record(prev_time, prev_front, time_s, front_m)
		if timeslip.is_complete():
			phase = Phase.FINISHED


func _step_staging(input: RunInput, dt: float) -> void:
	car.step(RunInput.make(input.throttle, true), dt)
	if input.throttle > 0.1 and not input.transbrake:
		front_m += CREEP_SPEED_MPS * dt
	if front_m >= DEEP_LIMIT_M:
		disqualified_reason = "Rolled through the beams"
		phase = Phase.FINISHED
		return
	if stage_lit():
		phase = Phase.STAGED
	if phase == Phase.STAGED and input.transbrake:
		tree = ChristmasTree.new(tree_type, time_s + _rng.randf_range(TREE_DELAY_MIN_S, TREE_DELAY_MAX_S))
		timeslip = Timeslip.new(tree.reference_time_s(), tree.green_time_s())
		phase = Phase.TREE
