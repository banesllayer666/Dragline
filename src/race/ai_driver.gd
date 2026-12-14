class_name AiDriver
extends RefCounted
## Drives one DragRun from an AiProfile: creeps in, stages, holds the transbrake, releases at its
## (randomised) moment relative to green, shifts around the shift light, uses NOS from a gear.
## Seeded, so a race replays identically.

var profile: AiProfile
var _rng := RandomNumberGenerator.new()
var _release_at := INF
var _armed_tree: ChristmasTree = null
var _shift_target := -1.0
var _target_gear := -1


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
				_release_at = run.tree.green_time_s() + reaction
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
		_shift_target = minf(car.spec.shift_light_rpm + err, car.spec.rev_limiter_rpm - 1.0)
	var up := not car.is_shifting and car.gear < car.spec.gear_count() and car.engine_rpm >= _shift_target
	var nos := profile.nos_from_gear > 0 and car.gear >= profile.nos_from_gear
	return RunInput.make(1.0, false, up, false, nos)
