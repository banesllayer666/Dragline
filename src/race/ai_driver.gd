class_name AiDriver
extends RefCounted
## Drives one DragRun from an AiProfile: creeps in, stages, holds the transbrake, releases at its
## (randomised) moment relative to green, shifts around the shift light, uses NOS from a gear.
## Seeded, so a race replays identically.

## From seeing the flag fall to letting go, for somebody quick.
const FLAG_REACTION_S := 0.21
## Green comes at a random moment after the ambers, so nobody can time it: from seeing green to letting go.
const LIGHT_REACTION_S := 0.17
## From something going wrong to the foot coming off, and the foot they keep on with a burst tyre.
const FRIGHT_S := 0.35
const LAME_FOOT := 0.35
## They wait until it is this close: an animal is in sight for longer than anybody has to be off the throttle.
const ANIMAL_LIFT_S := 1.25

var profile: AiProfile
var _rng := RandomNumberGenerator.new()
var _release_at := INF
var _armed_tree: ChristmasTree = null
var _shift_target := -1.0
var _target_gear := -1
var _rollout_s := -1.0
## The pit's plan: shift earlier by this much, and the gear NOS comes on (-1 = their own call).
var shift_offset_rpm := 0.0
var nos_from := -1
var _fright_s := 0.0


func _init(p: AiProfile, seed: int) -> void:
	profile = p
	_rng.seed = seed


func input_for(run: DragRun) -> RunInput:
	match run.phase:
		DragRun.Phase.STAGING:
			return RunInput.make(1.0, false)  # creep in
		DragRun.Phase.STAGED, DragRun.Phase.TREE:
			if run.tree != null and run.tree != _armed_tree:
				_armed_tree = run.tree
				var reaction := _rng.randfn(profile.reaction_mean_s, profile.reaction_spread_s)
				# Green can't be timed (ChristmasTree.wait_s), so they let go after seeing it, like the player.
				_release_at = run.tree.green_time_s() + LIGHT_REACTION_S + reaction
				if reaction < 0.0:  # a guess: gone before green, and that is a red light
					_release_at = run.tree.green_time_s() - rollout_time(run.car.spec) + reaction
				if run.tree.type == ChristmasTree.TreeType.FLAG:  # nobody can see it coming: eyes first, then the foot
					_release_at = run.tree.green_time_s() + FLAG_REACTION_S + maxf(0.0, reaction)
			var hold := run.tree == null or run.time_s < _release_at
			return RunInput.make(1.0, hold)
		DragRun.Phase.RUNNING:
			return _drive(run.car)
	return RunInput.make(0.0, false)


func _drive(car: CarSim) -> RunInput:
	if car.gear != _target_gear:
		_target_gear = car.gear
		var err := clampf(_rng.randfn(0.0, profile.shift_error_rpm), -3.0 * profile.shift_error_rpm,
			3.0 * profile.shift_error_rpm)
		# A late shifter bangs the limiter, then shifts (the engine can never exceed the limiter).
		_shift_target = minf(car.spec.shift_light_rpm + err + shift_offset_rpm, car.spec.rev_limiter_rpm - 1.0)
	var up := not car.is_shifting and car.gear < car.spec.gear_count() and car.engine_rpm >= _shift_target
	var from := profile.nos_from_gear if nos_from < 0 else nos_from
	var nos := from > 0 and car.gear >= from
	var foot := 1.0 if car.trouble == null else _foot(car)
	return RunInput.make(foot, false, up, false, nos and foot >= 1.0)


## What a good driver does about trouble: off for an animal, gently home on a burst tyre, a short lift for a clutch that slips in
## the last gear. Everything else is driven through.
func _foot(car: CarSim) -> float:
	var t := car.trouble
	var off := (t.animal_left_s > 0.0 and t.animal_left_s <= ANIMAL_LIFT_S) or (t.kind == Trouble.TYRE and t.on) or (t.slipping and car.gear >= car.spec.gear_count())
	_fright_s = _fright_s + 1.0 / 120.0 if off else 0.0
	if _fright_s < FRIGHT_S:
		return 1.0
	return LAME_FOOT if t.kind == Trouble.TYRE else 0.0


## Seconds this car needs from transbrake release to leaving the stage beam (cached per driver).
func rollout_time(spec: CarSpec) -> float:
	if _rollout_s >= 0.0:
		return _rollout_s
	var car := CarSim.new(Trouble.without(spec))
	for i in 120:
		car.step(RunInput.make(1.0, true), 1.0 / 120.0)
	var t := 0.0
	while car.distance_m < Timeslip.ROLLOUT_M and t < 2.0:
		car.step(RunInput.make(1.0, false), 1.0 / 120.0)
		t += 1.0 / 120.0
	_rollout_s = t
	return t


## Runs AI drivers on `specs` (one lane each) on a shared tree until the race is over. Driver k is
## seeded race_seed * 8 + k, or race_seed * 8 + seed_lanes[k] when the AI cars are lanes of a bigger
## race — online clients use the same seeds to show the same AI runs.
static func simulate(specs: Array[CarSpec], profiles: Array[AiProfile], race_seed: int,
		tree_type: ChristmasTree.TreeType, seed_lanes: Array = [], finish_m := Timeslip.QUARTER_M,
		delays: Array = [], dials: Array = [], plan := {}) -> MultiRace:
	var drivers: Array[AiDriver] = []
	for k in specs.size():
		var lane: int = int(seed_lanes[k]) if k < seed_lanes.size() else k
		drivers.append(AiDriver.new(profiles[k], race_seed * 8 + lane))
		drivers[-1].set_plan(plan)
	var race := MultiRace.new(specs, tree_type, race_seed, finish_m, delays, dials)
	var guard := 0
	while not race.is_finished() and guard < 120 * 60:
		var inputs: Array[RunInput] = []
		for k in drivers.size():
			inputs.append(drivers[k].input_for(race.lanes[k]))
		race.step(inputs, 1.0 / 120.0)
		guard += 1
	return race


## What this driver usually runs in this car (their dial-in): a seeded solo run's ET.
static func typical_et(p: AiProfile, spec: CarSpec, finish_m := Timeslip.QUARTER_M) -> float:
	var race := simulate([spec] as Array[CarSpec], [p] as Array[AiProfile], 7, ChristmasTree.TreeType.PRO, [], finish_m)
	var slip := race.lanes[0].timeslip
	return slip.et_s() if slip != null and slip.is_complete() else 20.0


## Applies a pit plan: {"short_shift": bool, "nos_from": int (-1 = own call, 0 = never), ...}.
func set_plan(plan: Dictionary) -> void:
	shift_offset_rpm = -300.0 if plan.get("short_shift", false) else 0.0
	nos_from = int(plan.get("nos_from", -1))
