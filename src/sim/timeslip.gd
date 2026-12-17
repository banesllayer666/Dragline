class_name Timeslip
extends RefCounted
## Records when the car's front crosses each timing mark (interpolated between ticks)
## and turns that into a drag timeslip. Distances in metres from the start line.
## Unreached values are -1.0.

const ROLLOUT_M := 0.292
const FT60_M := 18.288
const FT330_M := 100.584
const EIGHTH_M := 201.168
const FT1000_M := 304.8
const QUARTER_M := 402.336
const HALF_M := 804.672
const MILE_M := 1609.344
const TRAP_M := 20.1168
const MPS_TO_MPH := 2.236936

const MARKS: Array[float] = [ROLLOUT_M, FT60_M, FT330_M, EIGHTH_M - TRAP_M, EIGHTH_M,
	FT1000_M, QUARTER_M - TRAP_M, QUARTER_M, HALF_M - TRAP_M, HALF_M, MILE_M - TRAP_M, MILE_M]

var reference_time_s: float
var green_time_s: float
## Where this race finishes (1/8, 1/4 or 1/2 mile, or a whole one on a test drive).
var finish_m := QUARTER_M
var _crossings := {}  ## mark (float) -> time (float)
var _marks: Array = MARKS


func _init(p_reference_time_s: float, p_green_time_s: float, p_finish_m := QUARTER_M) -> void:
	reference_time_s = p_reference_time_s
	green_time_s = p_green_time_s
	finish_m = p_finish_m
	if not MARKS.has(finish_m):  # a head start makes the way to the line shorter
		_marks = MARKS + ([finish_m - TRAP_M, finish_m] as Array[float])


func record(t_prev: float, front_prev: float, t_now: float, front_now: float) -> void:
	if front_now <= front_prev:
		return
	for mark in _marks:
		if not _crossings.has(mark) and front_prev < mark and mark <= front_now:
			_crossings[mark] = t_prev + (mark - front_prev) / (front_now - front_prev) * (t_now - t_prev)


func reaction_time_s() -> float:
	if not _crossings.has(ROLLOUT_M):
		return -1.0
	return _crossings[ROLLOUT_M] - reference_time_s


func has_left() -> bool:
	return _crossings.has(ROLLOUT_M)


func red_light() -> bool:
	return _crossings.has(ROLLOUT_M) and _crossings[ROLLOUT_M] < green_time_s


func sixty_ft_s() -> float:
	return _et(FT60_M)


func three_thirty_ft_s() -> float:
	return _et(FT330_M)


func eighth_et_s() -> float:
	return _et(EIGHTH_M)


func eighth_mph() -> float:
	return _trap_mph(EIGHTH_M)


func thousand_ft_s() -> float:
	return _et(FT1000_M)


func quarter_et_s() -> float:
	return _et(QUARTER_M)


func quarter_mph() -> float:
	return _trap_mph(QUARTER_M)


func half_et_s() -> float:
	return _et(HALF_M)


func half_mph() -> float:
	return _trap_mph(HALF_M)


## Elapsed time and trap speed at the finish (whatever the distance).
func et_s() -> float:
	return _et(finish_m)


func mph() -> float:
	return _trap_mph(finish_m)


func is_complete() -> bool:
	return _crossings.has(finish_m)


func _et(mark: float) -> float:
	if not (_crossings.has(ROLLOUT_M) and _crossings.has(mark)):
		return -1.0
	return _crossings[mark] - _crossings[ROLLOUT_M]


func _trap_mph(mark: float) -> float:
	var start := mark - TRAP_M
	if not (_crossings.has(start) and _crossings.has(mark)):
		return -1.0
	return TRAP_M / (_crossings[mark] - _crossings[start]) * MPS_TO_MPH
