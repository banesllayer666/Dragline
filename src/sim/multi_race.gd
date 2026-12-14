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

var _tree_type: ChristmasTree.TreeType
var _rng := RandomNumberGenerator.new()
var _first_ready_s := -1.0


func _init(specs: Array[CarSpec], tree_type: ChristmasTree.TreeType, seed: int, finish_m := Timeslip.QUARTER_M) -> void:
	_tree_type = tree_type
	_rng.seed = seed
	for i in specs.size():
		var lane := DragRun.new(specs[i], tree_type, seed * 31 + i)
		lane.auto_arm = false
		lane.finish_m = finish_m
		lanes.append(lane)


func step(inputs: Array[RunInput], dt: float) -> void:
	time_s += dt
	for i in lanes.size():
		lanes[i].step(inputs[i], dt)
	if tree == null:
		_maybe_arm()


func is_finished() -> bool:
	for l in lanes:
		if l.phase != DragRun.Phase.FINISHED:
			return tree != null and time_s > tree.green_time_s() + RACE_TIMEOUT_S
	return true


func results() -> Array[Dictionary]:
	return RaceRules.rank(lanes)


func _maybe_arm() -> void:
	var all_ready := true
	var any_ready := false
	for l in lanes:
		if l.is_ready_to_arm():
			any_ready = true
		elif l.disqualified_reason == "":
			all_ready = false
	if any_ready and _first_ready_s < 0.0:
		_first_ready_s = time_s
	var timed_out := _first_ready_s >= 0.0 and time_s - _first_ready_s >= ARM_TIMEOUT_S
	if not ((all_ready and any_ready) or timed_out):
		return
	tree = ChristmasTree.new(_tree_type, time_s + _rng.randf_range(DragRun.TREE_DELAY_MIN_S, DragRun.TREE_DELAY_MAX_S))
	for l in lanes:
		if l.phase == DragRun.Phase.STAGED:
			l.arm(tree)
		elif l.phase == DragRun.Phase.STAGING:
			l.disqualify("Didn't stage")
