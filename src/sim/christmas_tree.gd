class_name ChristmasTree
extends RefCounted
## Start-light timing. PRO: all ambers together, green 0.4 s later.
## FULL: ambers one after another every 0.5 s, green 0.5 s after the last.

enum TreeType { PRO, FULL }

const PRO_DELAY_S := 0.4
const FULL_STEP_S := 0.5

var type: TreeType
var start_time_s: float


func _init(p_type: TreeType, p_start_time_s: float) -> void:
	type = p_type
	start_time_s = p_start_time_s


func green_time_s() -> float:
	if type == TreeType.PRO:
		return start_time_s + PRO_DELAY_S
	return start_time_s + 3.0 * FULL_STEP_S


## Reaction time is measured from here: first amber (PRO) or last amber (FULL).
func reference_time_s() -> float:
	if type == TreeType.PRO:
		return start_time_s
	return start_time_s + 2.0 * FULL_STEP_S


func lit_lights(t: float) -> Array[String]:
	var lit: Array[String] = []
	if t < start_time_s:
		return lit
	if t >= green_time_s():
		lit.append("green")
		return lit
	if type == TreeType.PRO:
		lit.append_array(["amber1", "amber2", "amber3"])
		return lit
	var step := int((t - start_time_s) / FULL_STEP_S)
	lit.append("amber%d" % (step + 1))
	return lit
