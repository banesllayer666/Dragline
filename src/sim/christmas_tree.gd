class_name ChristmasTree
extends RefCounted
## Start-light timing. PRO: all ambers together, then green.
## FULL: ambers one after another every 0.5 s, then green after the last.
## Green never comes on the same beat: the wait between the last amber and green is
## the old wait + SLOWER_S + a random `wait_s` rolled for each start, so nobody can count it.
## FLAG: no lights. Somebody holds up a flag and drops it when they like: nothing to count down to.

enum TreeType { PRO, FULL, FLAG }

## A perfect reaction still reads .400 (pro) or .500 (full): reaction is timed from this long before green.
const PRO_DELAY_S := 0.4
const FULL_STEP_S := 0.5
## Every start waits this much longer between the last amber and green than a real tree...
const SLOWER_S := 0.5
## ...plus a random part between 0 and this, new for every start.
const WAIT_SPREAD_S := 0.6
## The flag drops this long after the cars are set.
const FLAG_MIN_S := 1.2
const FLAG_MAX_S := 4.0

## The wait before the start for a tree of this type.
static func roll_delay(t: TreeType, rng: RandomNumberGenerator) -> float:
	return rng.randf_range(FLAG_MIN_S, FLAG_MAX_S) if t == TreeType.FLAG else rng.randf_range(DragRun.TREE_DELAY_MIN_S, DragRun.TREE_DELAY_MAX_S)


## The random part of the wait between the last amber and green.
static func roll_wait(t: TreeType, rng: RandomNumberGenerator) -> float:
	return 0.0 if t == TreeType.FLAG else rng.randf_range(0.0, WAIT_SPREAD_S)


var type: TreeType
var start_time_s: float
## Random extra seconds between the last amber and green, 0..WAIT_SPREAD_S.
var wait_s := 0.0


func _init(p_type: TreeType, p_start_time_s: float, p_wait_s := 0.0) -> void:
	type = p_type
	start_time_s = p_start_time_s
	wait_s = clampf(p_wait_s, 0.0, WAIT_SPREAD_S) if p_type != TreeType.FLAG else 0.0


## When the last amber comes on.
func last_amber_s() -> float:
	return start_time_s + (2.0 * FULL_STEP_S if type == TreeType.FULL else 0.0)


func green_time_s() -> float:
	match type:
		TreeType.FLAG:
			return start_time_s + PRO_DELAY_S
		TreeType.PRO:
			return start_time_s + PRO_DELAY_S + SLOWER_S + wait_s
		_:
			return last_amber_s() + FULL_STEP_S + SLOWER_S + wait_s


## Reaction time is measured from here, so a perfect light still reads .400 (pro) or .500 (full).
func reference_time_s() -> float:
	return green_time_s() - (FULL_STEP_S if type == TreeType.FULL else PRO_DELAY_S)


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
	var step := mini(int((t - start_time_s) / FULL_STEP_S), 2)
	lit.append("amber%d" % (step + 1))
	return lit
