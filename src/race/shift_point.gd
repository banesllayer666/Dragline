class_name ShiftPoint
extends RefCounted
## Whether another moment to shift would have been quicker than the lamp's. The lamp is where you set it, and "perfect" only means
## that you followed it. A few simulated passes of the same car on the same night tell, done bit by bit while you are still
## driving, so that the picture never stops for it.

## Less than this isn't worth a word (s).
const WORTH_S := 0.03
## How far from the lamp it looks, and how close it looks again around the best of them (rpm).
const LOOK: Array[float] = [-1200.0, -600.0, 600.0, 1200.0, 1800.0]
const CLOSER := 300.0
## It stays this far from the limiter: nobody hits a point closer to it every time.
const ROOM_RPM := 150.0
## Coarser than the race: it only compares passes with each other.
const DT := 1.0 / 60.0
const LONGEST_S := 40.0

var _spec: CarSpec
var _finish_m: float
var _nos := 0
## rpm past the lamp -> the time it makes, and what is still to be tried.
var _times := {}
var _todo: Array[float] = [0.0]
var _looked := 0
var _by := 0.0
var _car: CarSim = null
var _t := 0.0
var _left := -1.0


func _init(run: DragRun) -> void:
	_spec = Trouble.without(run.car.spec)
	_finish_m = run.finish_m
	_nos = nos_from(run)


## Whether it was made for this run as it has gone so far.
func suits(run: DragRun) -> bool:
	return _nos == nos_from(run)


func is_done() -> bool:
	return _car == null and _todo.is_empty() and _looked > 1


## Goes on for this long (µs; below 0 = to the end).
func work(budget_us := -1) -> void:
	var until := Time.get_ticks_usec() + budget_us
	while not is_done():
		if _car == null and not _begin():
			continue
		for i in 8:
			_drive()
			if _car == null:
				break
		if budget_us >= 0 and Time.get_ticks_usec() >= until:
			return


## The next pass to the line; false when there was none, and what to look at next has been decided.
func _begin() -> bool:
	if _todo.is_empty():
		var around := LOOK if _looked == 0 else ([_best() - CLOSER, _best() + CLOSER] as Array[float])
		_looked += 1
		for by in around:
			by = minf(by, _spec.rev_limiter_rpm - ROOM_RPM - _spec.shift_light_rpm)
			if not _times.has(by) and not _todo.has(by) and _spec.shift_light_rpm + by > _spec.idle_rpm + 1000.0:
				_todo.append(by)
		return false
	_by = _todo.pop_front()
	_car = CarSim.new(_spec)
	for i in 60:
		_car.step(RunInput.make(1.0, true), DT)
	_t = 0.0
	_left = -1.0
	return true


func _drive() -> void:
	var up := not _car.is_shifting and _car.gear < _spec.gear_count() and _car.engine_rpm >= minf(_spec.shift_light_rpm + _by, _spec.rev_limiter_rpm - 1.0)
	var was := _car.distance_m
	_car.step(RunInput.make(1.0, false, up, false, _nos > 0 and _car.gear >= _nos), DT)
	_t += DT
	var d := _car.distance_m
	if _left < 0.0 and d >= Timeslip.ROLLOUT_M:
		_left = _t - DT * (d - Timeslip.ROLLOUT_M) / maxf(d - was, 1e-9)
	if d >= _finish_m + Timeslip.ROLLOUT_M:
		_times[_by] = _t - DT * (d - _finish_m - Timeslip.ROLLOUT_M) / maxf(d - was, 1e-9) - _left
		_car = null
	elif _t > LONGEST_S:
		_times[_by] = LONGEST_S
		_car = null


func _best() -> float:
	var out := 0.0
	for by in _times:
		if _times[by] < _times[out]:
			out = by
	return out


## {"rpm", "gain" (s)} of a quicker shift point, or {} when the lamp is about right. Finishes what is left to do.
func better() -> Dictionary:
	work()
	var by := _best()
	var gain: float = _times[0.0] - _times[by]
	return {"rpm": snappedf(_spec.shift_light_rpm + by, 50.0), "gain": gain} if gain >= WORTH_S else {}


## The gear the nitrous came on in, 0 = it didn't (yet).
static func nos_from(run: DragRun) -> int:
	var at := run.data_log.nos.find(true)
	return run.data_log.gear[at] if at >= 0 else 0


## Only somebody who followed the lamp all the way wants to know about the lamp.
static func asked_for(run: DragRun) -> bool:
	if run == null:
		return false
	var r := ShiftRow.of(run.car.shift_log)
	return r.of > 0 and r.good == r.of


## For the slip, "" when there is nothing to say. `begun`: the work done on the way, if any.
static func words(run: DragRun, begun: ShiftPoint = null) -> String:
	if not asked_for(run) or run.timeslip == null or not run.timeslip.is_complete():
		return ""
	var b := (begun if begun != null and begun.suits(run) else ShiftPoint.new(run)).better()
	return "Shifting at %d rpm: %.2f s quicker" % [int(b.rpm), b.gain] if not b.is_empty() else ""
