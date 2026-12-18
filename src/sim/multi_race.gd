class_name MultiRace
extends RefCounted
## 2–8 DragRun lanes started by one shared Christmas tree. The tree arms when every lane is staged
## and holding the transbrake, or ARM_TIMEOUT_S after the first lane was ready (lanes that haven't
## staged by then are out). Deterministic for a given seed and inputs.

const ARM_TIMEOUT_S := 10.0
const RACE_TIMEOUT_S := 30.0

var lanes: Array[DragRun] = []
var tree: ChristmasTree = null
var time_s := 0.0
var delays: Array = []
var dials: Array = []

## An animal on the strip: nobody starts before this. And how long the others wait for you, longer for a car that won't start.
var start_waits_s := 0.0
var arm_timeout_s := ARM_TIMEOUT_S

var _tree_type: ChristmasTree.TreeType
var _rng := RandomNumberGenerator.new()
var _first_ready_s := -1.0


## `delays` (per-lane tree start offsets) and `dials` make it a dial-in (handicap) race.
func _init(specs: Array[CarSpec], tree_type: ChristmasTree.TreeType, seed: int, finish_m := Timeslip.QUARTER_M,
		p_delays: Array = [], p_dials: Array = []) -> void:
	delays = p_delays.duplicate()
	dials = p_dials.duplicate()
	_tree_type = tree_type
	_rng.seed = seed
	for i in specs.size():
		var lane := DragRun.new(specs[i], tree_type, seed * 31 + i)
		lane.auto_arm = false
		lane.finish_m = finish_m
		lanes.append(lane)
	start_waits_s = waits_for_animal(specs)
	arm_timeout_s = waits_for_rival(specs)


static func waits_for_animal(specs: Array) -> float:
	var out := 0.0
	for s in specs:
		out = maxf(out, Trouble.start_waits_s(s))
	return out


static func waits_for_rival(specs: Array) -> float:
	return ARM_TIMEOUT_S + (Trouble.RIVAL_WAITS_S if specs.any(func(s): return Trouble.crank_s(s) > 0.0) else 0.0)


func step(inputs: Array[RunInput], dt: float) -> void:
	time_s += dt
	for i in lanes.size():
		lanes[i].step(inputs[i], dt)
	if tree == null:
		_maybe_arm()


func is_finished() -> bool:
	for l in lanes:
		if l.phase != DragRun.Phase.FINISHED:
			return tree != null and time_s > tree.green_time_s() + _max_delay() + RACE_TIMEOUT_S
	return true


func results() -> Array[Dictionary]:
	if not dials.is_empty():
		return RaceRules.rank_dial_in(lanes, dials, delays)
	return RaceRules.rank(lanes)


func _max_delay() -> float:
	var m := 0.0
	for d in delays:
		m = maxf(m, float(d))
	return m


func _maybe_arm() -> void:
	if time_s < start_waits_s:
		return
	var all_ready := true
	var any_ready := false
	for l in lanes:
		if l.is_ready_to_arm():
			any_ready = true
		elif l.disqualified_reason == "":
			all_ready = false
	if any_ready and _first_ready_s < 0.0:
		_first_ready_s = time_s
	var timed_out := _first_ready_s >= 0.0 and time_s - _first_ready_s >= arm_timeout_s
	if not ((all_ready and any_ready) or timed_out):
		return
	tree = ChristmasTree.new(_tree_type, time_s + ChristmasTree.roll_delay(_tree_type, _rng), ChristmasTree.roll_wait(_tree_type, _rng))
	for k in lanes.size():
		var l := lanes[k]
		if l.phase == DragRun.Phase.STAGED:
			var d := float(delays[k]) if k < delays.size() else 0.0
			l.arm(tree if d == 0.0 else ChristmasTree.new(_tree_type, tree.start_time_s + d, tree.wait_s))
		elif l.phase == DragRun.Phase.STAGING:
			l.disqualify("Didn't stage")
