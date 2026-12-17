class_name RaceSound
extends Node
## What you hear of a race: your engine at exactly the revs on the dial, the nearest rivals', gears, tyres, nitrous, wind,
## the starting lights and the people. It only listens to the race.

## So many rivals' engines at once, the nearest ones.
const RIVALS := 2
const HEAR_M := 60.0

var mine := EngineSound.new()
var others: Array[EngineSound] = []
var _lit: Array[String] = []
var _was := {}
var _started := ""


func _init() -> void:
	add_child(mine)
	mine.own_bus()
	for i in RIVALS:
		var e := EngineSound.new()
		e.simple = true
		others.append(e)
		add_child(e)


## How far the driver's foot is down, from what the car does (rivals and replays have no pedal to ask).
static func foot(lane: DragRun, revs: float) -> float:
	var car := lane.car
	if car.broken or car.is_shifting or lane.phase == DragRun.Phase.FINISHED:
		return 0.0
	if lane.phase == DragRun.Phase.RUNNING:
		return 1.0 if car.trouble == null else car.trouble.foot_left()
	return clampf((revs - car.spec.idle_rpm) / maxf(car.spec.launch_rpm - car.spec.idle_rpm, 1.0) * 1.5, 0.0, 1.0)


## `lanes`: {"run": DragRun, "view": CarView, "revs": as shown, "front": metres}; `h` is the one you hear from.
func advance(lanes: Array, h: int, speed_mps: float, lit: Array[String], from_seat: bool, dt: float) -> void:
	var me: Dictionary = lanes[h]
	var car: CarSim = me.run.car
	var v: CarView = me.view
	if _started != v.model_id:
		_started = v.model_id
		if not EngineVoice.layout(v.model_id) == "electric" and me.run.start_left_s <= 0.0:  # one that won't start is MishapShow's
			Sound.play("start", 1.0, -4.0)
	mine.set_car(v.model_id, v.livery, EngineSound.boost_kind(car.spec), car.spec.exhaust_open, from_seat)
	mine.gain = 0.8 if from_seat else 0.95
	mine.drive(me.revs if not car.broken and me.run.start_left_s <= 0.0 else 0.0, foot(me.run, me.revs), dt, _boost(car, me.revs), _on_limiter(car, me.run) or _misses(car, me.revs, v.model_id))
	var near := range(lanes.size()).filter(func(i): return i != h)
	near.sort_custom(func(a, b): return absf(lanes[a].front - me.front) < absf(lanes[b].front - me.front))
	for k in RIVALS:
		if k >= near.size():
			others[k].drive(0.0, 0.0, dt)
			continue
		var o: Dictionary = lanes[near[k]]
		others[k].set_car(o.view.model_id, o.view.livery, "", o.run.car.spec.exhaust_open)
		others[k].gain = 0.6 * pow(clampf(1.0 - absf(o.front - me.front) / HEAR_M, 0.0, 1.0), 1.5)
		others[k].drive(o.revs if not o.run.car.broken and o.run.start_left_s <= 0.0 and others[k].gain > 0.02 else 0.0, 1.0, dt)
	_happenings(me.run, car, speed_mps, lit)


static func _boost(car: CarSim, revs: float) -> float:
	return clampf(car.boost_now(revs) / maxf(car.spec.boost_psi, 1.0), 0.0, 1.0) if car.spec.boost_psi > 0.0 else 0.0


static func _on_limiter(car: CarSim, run: DragRun) -> bool:
	return run.phase == DragRun.Phase.RUNNING and car.engine_rpm >= car.spec.rev_limiter_rpm - 1.0 and fmod(car.time_s, 0.09) < 0.045


## A cylinder that doesn't fire leaves a hole in the beat: once in two turns of the crank, for as long as one of them takes.
static func _misses(car: CarSim, revs: float, model_id: String) -> bool:
	if car.trouble == null or car.trouble.kind != Trouble.PLUG or revs <= 0.0:
		return false
	var lap := 120.0 / maxf(revs, 300.0)
	# Faster than a picture is drawn it would only flicker: every few rounds then.
	lap *= ceilf(0.07 / lap)
	return fmod(car.time_s, lap) < lap / maxf(3.0, EngineVoice.cylinders(EngineVoice.layout(model_id)) * 0.6)


func _happenings(run: DragRun, car: CarSim, speed_mps: float, lit: Array[String]) -> void:
	var racing := run.phase == DragRun.Phase.RUNNING
	var burning := run.phase == DragRun.Phase.STAGING and car.wheel_speed_mps > 4.0
	var slip := clampf((car.wheel_speed_mps - car.speed_mps) / 8.0, 0.0, 1.0)
	var thrown := racing and car.trouble != null and car.trouble.foot_left() < 1.0  # it comes round, or swerves
	Sound.hold("squeal", 0.9 if burning or thrown else (0.35 + 0.65 * slip if racing and car.wheelspin else 0.0), 0.92 + 0.2 * slip)
	Sound.hold("nos", 1.0 if racing and car.nos_active else 0.0)
	Sound.hold("wind", clampf(speed_mps / 75.0, 0.0, 1.0) ** 1.5, 0.8 + speed_mps / 150.0)
	if car.is_shifting and not _was.get("shift", false):
		Sound.play("gear", randf_range(0.95, 1.08))
		if mine._boosted == "turbo" and _boost(car, car.engine_rpm) > 0.4:
			Sound.play("blowoff")
	if car.broken and not _was.get("broken", false):
		Sound.play("drop", 0.7, 4.0)
	_was = {"shift": car.is_shifting, "broken": car.broken}
	for id in lit:
		if not _lit.has(id):
			Sound.play("go" if id == "green" else ("error" if id == "red" else "lamp"), 1.0 if id != "stage" else 1.3)
	_lit = lit.duplicate()


## Another perfect shift: a short ring, a step higher for every one in the row.
func good_shift(n: int) -> void:
	Sound.play("row", row_pitch(n))


## Up a scale of five notes, so that any two in a row sound right together.
static func row_pitch(n: int) -> float:
	var k := clampi(n, 1, 12) - 1
	return pow(2.0, ([0, 2, 4, 7, 9][k % 5] + 12 * (k / 5)) / 12.0)


func hush() -> void:
	mine.stop()
	for o in others:
		o.stop()
	Sound.release_all()


func _exit_tree() -> void:
	hush()
