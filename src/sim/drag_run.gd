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
## Seconds spent doing a burnout before staging.
var burnout_s := 0.0
## How warm the driven tyres were when the car left (they cool on the way).
var launch_tyre_c := 0.0
## Finish line for this run (set before the tree arms).
var finish_m := Timeslip.QUARTER_M
## false when a MultiRace arms a shared tree for every lane.
var auto_arm := true
## A car that won't start: how long the starter still has to turn, and whether it turns now.
var start_left_s := 0.0
var cranking := false

var tree_type: ChristmasTree.TreeType
var _rng := RandomNumberGenerator.new()
var _launch_front_m := 0.0
var _launch_time_s := 0.0
var _holding := false


func _init(car_spec: CarSpec, p_tree_type: ChristmasTree.TreeType, seed: int) -> void:
	car = CarSim.new(car_spec)
	data_log.events = car.events  # fault clues land in the log
	tree_type = p_tree_type
	_rng.seed = seed
	start_left_s = Trouble.crank_s(car_spec)


## Staged and holding the transbrake on the last tick.
func is_ready_to_arm() -> bool:
	return phase == Phase.STAGED and _holding


## Starts this lane on `t` (a tree shared with other lanes).
func arm(t: ChristmasTree) -> void:
	tree = t
	timeslip = Timeslip.new(tree.reference_time_s(), tree.green_time_s(), finish_m)
	phase = Phase.TREE


func disqualify(reason: String) -> void:
	disqualified_reason = reason
	phase = Phase.FINISHED


## When the transbrake was released, and where the front of the car was then.
func launch_time_s() -> float:
	return _launch_time_s


func launch_front_m() -> float:
	return _launch_front_m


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
				launch_tyre_c = car.tyre_c
				phase = Phase.RUNNING
		Phase.RUNNING:
			var running := RunInput.make(input.throttle, false, input.shift_up,
				input.shift_down, input.nos)
			car.step(running, dt)
			front_m = _launch_front_m + car.distance_m
			data_log.record(time_s - _launch_time_s - dt, car)
			if car.broken:
				disqualify("Broke: %s" % car.broke_what)
	if timeslip != null:
		timeslip.record(prev_time, prev_front, time_s, front_m)
		if timeslip.is_complete():
			phase = Phase.FINISHED


func _step_staging(input: RunInput, dt: float) -> void:
	_holding = input.transbrake
	if start_left_s > 0.0:
		_start_engine(input, dt)
		return
	# Before the beams, both pedals = burnout (line lock on, rear tyres spinning).
	if front_m < PRE_STAGE_M and input.throttle > 0.5 and input.transbrake:
		car.burnout(dt)
		burnout_s += dt
		return
	car.step(RunInput.make(input.throttle, true), dt)
	if input.throttle > 0.1 and not input.transbrake:
		front_m += CREEP_SPEED_MPS * dt
	if front_m >= DEEP_LIMIT_M:
		disqualified_reason = "Rolled through the beams"
		phase = Phase.FINISHED
		return
	if stage_lit():
		phase = Phase.STAGED
	if auto_arm and phase == Phase.STAGED and input.transbrake and time_s >= Trouble.start_waits_s(car.spec):
		tree = ChristmasTree.new(tree_type, time_s + ChristmasTree.roll_delay(tree_type, _rng), ChristmasTree.roll_wait(tree_type, _rng))
		timeslip = Timeslip.new(tree.reference_time_s(), tree.green_time_s(), finish_m)
		phase = Phase.TREE


## The engine is dead until the starter has turned it long enough: any throttle turns it.
func _start_engine(input: RunInput, dt: float) -> void:
	cranking = input.throttle > 0.05
	car.crank(cranking, dt)
	_holding = false
	if not cranking:
		return
	start_left_s -= dt
	if start_left_s <= 0.0:
		start_left_s = 0.0
		cranking = false
		car.engine_rpm = car.spec.idle_rpm
		car.trouble.on = true
		car._log("mishap", "It wouldn't start at first")
