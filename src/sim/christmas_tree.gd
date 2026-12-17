class_name ChristmasTree
extends RefCounted
## Start-light timing. PRO: all ambers together, green 0.4 s later.
## FULL: ambers one after another every 0.5 s, green 0.5 s after the last.
## FLAG: no lights. Somebody holds up a flag and drops it when they like: nothing to count down to.

enum TreeType { PRO, FULL, FLAG }

const PRO_DELAY_S := 0.4
const FULL_STEP_S := 0.5
## The flag drops this long after the cars are set.
const FLAG_MIN_S := 1.2
const FLAG_MAX_S := 4.0

## The wait before the start for a tree of this type.
static func roll_delay(t: TreeType, rng: RandomNumberGenerator) -> float:
	return rng.randf_range(FLAG_MIN_S, FLAG_MAX_S) if t == TreeType.FLAG else rng.randf_range(DragRun.TREE_DELAY_MIN_S, DragRun.TREE_DELAY_MAX_S)


var type: TreeType
var start_time_s: float


func _init(p_type: TreeType, p_start_time_s: float) -> void:
	type = p_type
	start_time_s = p_start_time_s


func green_time_s() -> float:
	if type != TreeType.FULL:
		return start_time_s + PRO_DELAY_S
	return start_time_s + 3.0 * FULL_STEP_S


## Reaction time is measured from here: first amber (PRO) or last amber (FULL).
func reference_time_s() -> float:
	if type != TreeType.FULL:
		return start_time_s
	return start_time_s + 2.0 * FULL_STEP_S


func lit_lights(t: float) -> Array[String]:
	var lit: Array[String] = []
	if t < start_time_s and not (type == TreeType.FLAG and t >= green_time_s()):
		return lit
	if t >= green_time_s():
		lit.append("green")
		return lit
	if type == TreeType.FLAG:
		return [] as Array[String]
	if type == TreeType.PRO:
		lit.append_array(["amber1", "amber2", "amber3"])
		return lit
	var step := int((t - start_time_s) / FULL_STEP_S)
	lit.append("amber%d" % (step + 1))
	return lit
