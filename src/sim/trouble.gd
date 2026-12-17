class_name Trouble
extends RefCounted
## What goes wrong on one run, as the simulation plays it. What, where and how badly was rolled before the run (Mishap) and is in
## CarSpec, so this has no dice of its own and every machine sees the same. A car with nothing coming has none of this
## (CarSim.trouble is null).

enum {NONE, TYRE, ENGINE, STUCK, TURBO, PLUG, NO_START, CLUTCH, AXLE, ANIMAL}

## A tyre that burst: the grip that is left, the extra drag (share of the car's weight), and how long and how far down the foot
## may stay before the car comes round.
const BURST_GRIP := 0.4
const BURST_DRAG := 0.035
const BURST_FOOT := 0.5
const BURST_PATIENCE_S := 1.0
const SPIN_S := 1.6
const SPIN_DECEL := 9.0
## A tyre that only bursts when it was overheated, an engine that only goes on the limiter: strength 1 = in any case, 0 = only this
## far over (°C over what the tyre likes, seconds on the limiter).
const OVERHEAT_MOST_C := 60.0
const LIMITER_MOST_S := 3.0
## A slipping clutch: what it still passes on (mild, bad), how far the revs run ahead, and how fast. A lifted foot lets it bite again.
const SLIP_PASSES_MILD := 0.75
const SLIP_PASSES_BAD := 0.5
const SLIP_AHEAD_MILD := 900.0
const SLIP_AHEAD_BAD := 2300.0
const SLIP_RPM_S := 6000.0
const SLIP_FOOT := 0.3
const SLIP_LIFT_S := 0.25
## An animal: how long it is on the road, the time nobody can be blamed for, how long the foot may be down after it, and what
## swerving costs. Below SWERVE_FROM it gets out of the way by itself.
const CROSS_S := 1.25
const SEE_S := 0.6
const FOOT_DOWN := 0.25
const FOOT_S := 0.3
const SWERVE_FROM := 0.35
const SWERVE_S := 0.55
const SWERVE_DECEL := 7.0
## On a strip the crew chases it first: the start waits this long (least, most).
const HOLD_LEAST_S := 7.0
const HOLD_MOST_S := 10.0
## The starter has to turn this long (least, most), and a rival waits this much longer for it.
const CRANK_LEAST_S := 1.5
const CRANK_MOST_S := 6.0
const CRANK_RPM := 220.0
const RIVAL_WAITS_S := 4.0

const ANIMALS: PackedStringArray = ["dog", "cat", "fox", "deer"]
## What is left of the car's drive when these happen: none.
const STOPS := {ENGINE: "engine", AXLE: "axle"}

var kind := NONE
var at_m := -1.0
var strength := 0.0
## It has happened.
var on := false
## A clutch that slips now; a car that comes round; a car that swerves (seconds left).
var slipping := false
var spin_s := 0.0
var swerve_s := 0.0
var spins := 0
## The animal: seconds until it is off the road (0 = not there), how long you have seen it, and where it crosses (metres from the launch).
var animal_left_s := 0.0
var animal_seen_s := 0.0
var animal_x_m := 0.0
var _foot_s := 0.0
var _lift_s := 0.0
var _limiter_s := 0.0
var _overheat_c := -INF


func _init(s: CarSpec) -> void:
	kind = int(s.mishap)
	at_m = s.mishap_at_m
	strength = s.mishap_strength


## The same car without what is coming, for everybody who only wants to know what it can do.
static func without(s: CarSpec) -> CarSpec:
	if s.mishap == 0.0:
		return s
	var out: CarSpec = s.duplicate()
	out.mishap = 0.0
	return out


## Which animal it is.
static func animal(p_at_m: float) -> String:
	return ANIMALS[int(absf(p_at_m) * 10.0) % ANIMALS.size()]


## How long the start waits because there is an animal on the strip (0 = it doesn't).
static func start_waits_s(s: CarSpec) -> float:
	return lerpf(HOLD_LEAST_S, HOLD_MOST_S, s.mishap_strength) if int(s.mishap) == ANIMAL and s.mishap_at_m < 0.0 else 0.0


## How long the starter has to turn before this car runs (0 = it starts at once).
static func crank_s(s: CarSpec) -> float:
	return lerpf(CRANK_LEAST_S, CRANK_MOST_S, s.mishap_strength) if int(s.mishap) == NO_START else 0.0


## Once a tick while the car runs, before anything moves.
func watch(car: CarSim, foot: float, dt: float) -> void:
	if _overheat_c == -INF:
		_overheat_c = car.tyre_c - car.spec.tyre_opt_c - car.spec.tyre_window_c
	if kind == ENGINE and car.engine_rpm >= car.spec.rev_limiter_rpm:
		_limiter_s += dt
	if not on and _is_time(car):
		_happen(car)
	match kind:
		TYRE:
			_watch_tyre(car, foot, dt)
		CLUTCH:
			_lift_s = _lift_s + dt if foot < SLIP_FOOT else 0.0
			if slipping and (car.is_shifting or _lift_s >= SLIP_LIFT_S):
				slipping = false
		ANIMAL:
			_watch_animal(car, foot, dt)


func _is_time(car: CarSim) -> bool:
	match kind:
		TYRE:
			return car.distance_m >= at_m and (strength >= 1.0 or _overheat_c >= (1.0 - strength) * OVERHEAT_MOST_C)
		ENGINE:
			return car.distance_m >= at_m if strength >= 1.0 else _limiter_s >= (1.0 - strength) * LIMITER_MOST_S
		STUCK:
			return false  # when somebody wants to shift (jams)
		TURBO, AXLE, PLUG:
			return car.distance_m >= at_m
		CLUTCH:
			return car.distance_m >= at_m and not car.is_shifting
		ANIMAL:
			return at_m >= 0.0 and car.distance_m >= at_m
	return false


func _happen(car: CarSim) -> void:
	on = true
	match kind:
		TYRE:
			car._log("mishap", "A tyre burst")
		ENGINE:
			car._log("mishap", "The engine let go")
		TURBO:
			car._log("mishap", "The turbo failed: no boost" if car.spec.spool_rpm > 0.0 else "The blower failed: no boost")
		PLUG:
			car._log("mishap", "A fouled plug: one cylinder missing")
		AXLE:
			car._log("mishap", "An axle snapped")
		CLUTCH:
			slipping = true
			car._log("mishap", "The clutch slipped in gear %d" % car.gear)
		ANIMAL:
			animal_left_s = CROSS_S
			animal_x_m = car.distance_m + car.speed_mps * CROSS_S + 6.0
			car._log("mishap", "A %s ran across the road" % animal(at_m))
	if STOPS.has(kind):
		car.stop_driving(STOPS[kind])


func _watch_tyre(car: CarSim, foot: float, dt: float) -> void:
	if not on:
		return
	if spin_s > 0.0:
		spin_s = maxf(0.0, spin_s - dt)
		return
	_foot_s = _foot_s + dt if foot > BURST_FOOT else 0.0
	if _foot_s >= BURST_PATIENCE_S and car.speed_mps > 8.0:
		spin_s = SPIN_S
		spins += 1
		_foot_s = 0.0
		car._log("spin", "The car came round: foot off next time")


func _watch_animal(car: CarSim, foot: float, dt: float) -> void:
	swerve_s = maxf(0.0, swerve_s - dt)
	if animal_left_s <= 0.0:
		return
	animal_seen_s += dt
	if animal_seen_s > SEE_S and foot > FOOT_DOWN:
		_foot_s += dt
	animal_left_s -= dt
	if animal_left_s <= 0.0:
		animal_left_s = 0.0
		if _foot_s > FOOT_S and strength >= SWERVE_FROM:
			swerve_s = SWERVE_S
			car._log("swerve", "You had to swerve")


## Whether the gearbox refuses to change now. The first time somebody tries past `at_m` it sticks for good.
func jams(car: CarSim) -> bool:
	if kind != STUCK or car.distance_m < at_m:
		return false
	if not on:
		on = true
		car._log("mishap", "Stuck in gear %d" % car.gear)
	return true


## What the engine makes now at full throttle.
func torque(s: CarSpec, rpm: float, gear: int) -> float:
	if no_boost():
		return s.torque_at(rpm) * CarSpec._share(s.torque_by_gear, gear)
	return s.engine_torque_in(rpm, gear) * (1.0 - strength if kind == PLUG and on else 1.0)


func no_boost() -> bool:
	return kind == TURBO and on


## × throttle: nobody drives while the car comes round or swerves.
func foot_left() -> float:
	return 0.0 if spin_s > 0.0 or swerve_s > 0.0 else 1.0


## × what a slipping clutch passes on.
func clutch_passes() -> float:
	return lerpf(SLIP_PASSES_MILD, SLIP_PASSES_BAD, strength)


## The engine's speed while the clutch slips: away from the wheels, up to just under the limiter.
func slip_rpm(car: CarSim, wheels_rpm: float, dt: float) -> float:
	var to := minf(maxf(wheels_rpm, car.spec.idle_rpm) + lerpf(SLIP_AHEAD_MILD, SLIP_AHEAD_BAD, strength), car.spec.rev_limiter_rpm - 1.0)
	return move_toward(car.engine_rpm, to, SLIP_RPM_S * dt)


## × grip of the driven tyres.
func grip() -> float:
	return BURST_GRIP if kind == TYRE and on else 1.0


## What holds the car back besides air and wheels, in m/s².
func holds_back() -> float:
	if spin_s > 0.0:
		return SPIN_DECEL
	if swerve_s > 0.0:
		return SWERVE_DECEL
	return BURST_DRAG * CarSim.G if kind == TYRE and on else 0.0
