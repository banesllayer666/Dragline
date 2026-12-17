class_name Tuner
extends RefCounted
## Finds what a car can do at best: a faultless driver and, step by step, the best setting of everything the player can
## adjust. Used to measure parts, to play careers in tests, and by rivals who build their car to match yours (New Game+).

const DT := 1.0 / 120.0
## What is tried, with the first step of each; every round halves them.
const STEPS := {"shift_light_rpm": 400.0, "launch_rpm": 800.0, "final_drive": 0.3, "boost_psi": 4.0, "shocks": 3.0, "nos_from": 1.0, "jets": 40.0, "gears": 0.08,
	"stall_rpm": 500.0, "first_boost": 0.2, "first_timing": 5.0, "traction": 0.4}


## A pass by somebody who does everything right: {"et", "mph", "sixty" (first 60 feet), "eighth", "zero60", "spin_s", "top_mph", "log"}.
## `shift_error`: rpm past (+) or before (-) the shift light at every change.
static func pass_of(spec: CarSpec, finish_m := Timeslip.QUARTER_M, nos_from := 1, shift_error := 0.0, with_log := false) -> Dictionary:
	var car := CarSim.new(spec)
	var hold := RunInput.make(1.0, true)
	for i in 120:
		car.step(hold, DT)
	var go := RunInput.make(1.0, false)
	var t := 0.0
	var left := -1.0
	var out := {"et": 30.0, "mph": 0.0, "sixty": 0.0, "eighth": 0.0, "zero60": 0.0, "spin_s": 0.0}
	var log := DataLog.new() if with_log else null
	while t < 30.0:
		go.nos = nos_from > 0 and car.gear >= nos_from
		go.shift_up = not car.is_shifting and car.gear < spec.gear_count() and car.engine_rpm >= minf(spec.shift_light_rpm + shift_error, spec.rev_limiter_rpm - 1.0)
		var was := car.distance_m
		car.step(go, DT)
		t += DT
		if log != null:
			log.record(t, car)
		if car.wheelspin:
			out.spin_s += DT
		var d := car.distance_m
		var step := maxf(d - was, 1e-9)
		if left < 0.0 and d >= Timeslip.ROLLOUT_M:
			left = t - DT * (d - Timeslip.ROLLOUT_M) / step
		if out.zero60 == 0.0 and left >= 0.0 and car.speed_mps >= 26.82:
			out.zero60 = t - left
		for mark in [["sixty", 18.288], ["eighth", Timeslip.EIGHTH_M]]:
			var at: float = mark[1] + Timeslip.ROLLOUT_M
			if out[mark[0]] == 0.0 and left >= 0.0 and d >= at:
				out[mark[0]] = t - DT * (d - at) / step - left
		if d >= finish_m + Timeslip.ROLLOUT_M:
			out.et = t - DT * (d - finish_m - Timeslip.ROLLOUT_M) / step - left
			out.mph = car.speed_mps * Timeslip.MPS_TO_MPH
			break
	if log != null:
		out["log"] = log
	return out


## What the car runs when the driver isn't exact to the last rev: the mean of launches a little below, at and above the mark. A tune on the
## very edge of spinning looks quick in one pass and loses in the next.
static func steady_et(spec: CarSpec, finish_m := Timeslip.QUARTER_M, nos_from := 1) -> float:
	var launch := spec.launch_rpm
	var sum := 0.0
	for by in [-90.0, 0.0, 90.0]:
		spec.launch_rpm = launch + by
		sum += float(pass_of(spec, finish_m, nos_from).et)
	spec.launch_rpm = launch
	return sum / 3.0


## Where power and air meet: the speed the car would reach with all the road in the world.
static func top_mph(spec: CarSpec) -> float:
	var best := 0.0
	for g in spec.gear_count():
		var ratio: float = spec.gear_ratios[g] * spec.final_drive
		for i in 60:
			var rpm := lerpf(spec.idle_rpm, spec.rev_limiter_rpm, i / 59.0)
			var v := rpm * TAU / 60.0 / ratio * spec.tyre_radius_m
			var engine := rpm
			if spec.is_automatic():  # `rpm` is what the gearbox gets; the engine runs ahead of it
				engine = spec.converter_rpm(rpm)
				if engine > spec.rev_limiter_rpm:
					break
			var push := spec.engine_torque_in(engine, g + 1) * ratio * spec.drivetrain_efficiency / spec.tyre_radius_m
			var pull := 0.5 * spec.air_density * spec.drag_area_m2 * v * v + spec.rolling_resistance * spec.mass_kg * CarSim.G
			if push >= pull:
				best = maxf(best, v)
	return best * Timeslip.MPS_TO_MPH


## The best tune found for this car over `finish_m` in `cond` (the car keeps its own tune): {"tune", "et", "nos_from"}.
## More `rounds` look closer.
static func best(b: CarBuild, finish_m := Timeslip.QUARTER_M, cond: Conditions = null, rounds := 4) -> Dictionary:
	var was := b.tune
	b.tune = b.clamped_tune()
	b.tune.tyre_pressure_psi = 0.0
	b.tune.ballast_kg = 0.0
	b.tune.rev_limiter_rpm = 9000.0  # what the cams allow
	b.apply_clamp()
	b.tune.shift_light_rpm = b.tune.rev_limiter_rpm - 300.0
	var top := Knock.safe_boost(b, cond)  # more than that knocks, and loses more than it gives
	if top > 0.0:
		b.tune.boost_psi = top
	b.tune.afr = b.best_afr()
	b.tune.ignition_adv_deg = b.best_adv()
	var automatic := b.effects().has("automatic")
	# Launch, gearing and boost decide between spinning and bogging: look everywhere first, then closer from the two best places.
	var start: Tune = b.tune
	var lim := b.effects()
	var tries := []
	var held := []
	var ways := [[1.0, 0.0], [0.75, 0.0], [0.5, 0.0]] if top > 0.0 else [[1.0, 0.0]]  # [share of the boost, how much first gear is held back]
	if not start.boost_by_gear.is_empty() or not start.timing_by_gear.is_empty():
		ways.append_array([[1.0, 0.25], [1.0, 0.5]])
	for way in ways:
		var boost: float = way[0]
		for launch in [0.25, 0.45, 0.65, 0.85]:
			for fd in [0.05, 0.5, 0.95]:
				b.tune = start.copy()
				b.tune.boost_psi = top * boost
				if way[1] > 0.0:
					_hold_back(b.tune, way[1])
				b.tune.afr = b.best_afr()
				b.tune.ignition_adv_deg = b.best_adv()
				if automatic:
					b.tune.stall_rpm = lerpf(float(lim.stall_min), float(lim.stall_max), launch)
				else:
					b.tune.launch_rpm = lerpf(1500.0, start.rev_limiter_rpm, launch)
				b.tune.final_drive = lerpf(float(lim.get("final_drive_min", start.final_drive)), float(lim.get("final_drive_max", start.final_drive)), fd)
				b.apply_clamp()
				(tries if way[1] == 0.0 else held).append({"tune": b.tune, "nos_from": 1, "et": _try(b, finish_m, cond, 1)})
	var found := _closer(b, _steadiest(b, tries, finish_m, cond), finish_m, cond, rounds)
	if not held.is_empty():  # a search of its own, so that a box that could help never makes the result worse
		var other := _closer(b, _steadiest(b, held, finish_m, cond), finish_m, cond, rounds)
		if other.et < found.et:
			found = other
	b.tune = was
	return found


## The quickest few, looked at again with an unsteady hand: the best of them.
static func _steadiest(b: CarBuild, tries: Array, finish_m: float, cond: Conditions) -> Dictionary:
	tries.sort_custom(func(x, y): return x.et < y.et)
	tries = tries.slice(0, 6)
	for t in tries:
		b.tune = t.tune
		t.et = _steady(b, finish_m, cond, 1)
	tries.sort_custom(func(x, y): return x.et < y.et)
	return tries[0]


## Less in first gear and half as much less in second, with whatever the car has for it: boost before ignition.
static func _hold_back(t: Tune, share: float) -> void:
	for g in 2:
		var by := share / (g + 1.0)
		if g < t.boost_by_gear.size():
			t.boost_by_gear[g] = 1.0 - by
		elif g < t.timing_by_gear.size():
			t.timing_by_gear[g] = by / CarBuild.PER_DEGREE


## One thing at a time while it helps, in smaller and smaller steps; then a few steps of several things at once.
static func _closer(b: CarBuild, from: Dictionary, finish_m: float, cond: Conditions, rounds: int) -> Dictionary:
	var now := from
	b.tune = now.tune
	var scale := 1.0
	for r in rounds:
		for what in STEPS:
			for way in [1.0, -1.0]:
				for k in 3:  # keep going while it helps
					var next := _moved(b, what, way * float(STEPS[what]) * scale, int(now.nos_from))
					if next.is_empty():
						break
					b.tune = next.tune
					b.apply_clamp()
					var et := _steady(b, finish_m, cond, int(next.nos_from))
					if et < float(now.et) - 0.0004:
						now = {"tune": b.tune, "nos_from": next.nos_from, "et": et}
					else:
						b.tune = now.tune
						break
		scale *= 0.5
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for k in rounds * 5:
		var tune: Tune = now.tune
		for what in ["stall_rpm" if b.effects().has("automatic") else "launch_rpm", "final_drive", "boost_psi", "gears", "jets"]:
			b.tune = tune
			var next := _moved(b, what, dice.randfn(0.0, float(STEPS[what]) * 0.6), int(now.nos_from))
			if not next.is_empty():
				b.tune = next.tune
				b.apply_clamp()
				tune = b.tune
		b.tune = tune
		var et := _steady(b, finish_m, cond, int(now.nos_from))
		if et < float(now.et) - 0.0004:
			now = {"tune": tune, "nos_from": now.nos_from, "et": et}
	return now


static func _try(b: CarBuild, finish_m: float, cond: Conditions, nos_from: int) -> float:
	var s := b.to_spec()
	return float(pass_of(cond.apply(s) if cond != null else s, finish_m, nos_from).et)


static func _steady(b: CarBuild, finish_m: float, cond: Conditions, nos_from: int) -> float:
	var s := b.to_spec()
	return steady_et(cond.apply(s) if cond != null else s, finish_m, nos_from)


## The tune with one thing moved, or {} when that isn't there to move.
static func _moved(b: CarBuild, what: String, by: float, nos_from: int) -> Dictionary:
	var t := b.tune.copy()
	match what:
		"shift_light_rpm", "launch_rpm", "final_drive":
			if what == "launch_rpm" and t.stall_rpm > 0.0:
				return {}  # an automatic leaves at its stall speed
			t.set(what, float(t.get(what)) + by)
		"stall_rpm":
			if t.stall_rpm <= 0.0:
				return {}
			t.stall_rpm += by
		"first_boost":  # less in first gear, when something on the car can do that
			if t.boost_by_gear.is_empty():
				return {}
			t.boost_by_gear[0] += by
		"first_timing":
			if t.timing_by_gear.is_empty():
				return {}
			t.timing_by_gear[0] += by
		"traction":
			if not b.parts.has("electronics") or not b.parts.electronics.effects.has("traction_control"):
				return {}
			t.traction_control += by
		"boost_psi":
			if not b.parts.has("power_adder"):
				return {}
			t.boost_psi += by
			var was := b.tune
			b.tune = t
			t.afr = b.best_afr()
			t.ignition_adv_deg = b.best_adv()
			b.tune = was
		"shocks":
			t.front_shock = clampi(t.front_shock + roundi(by), 0, 10)
			t.rear_shock = clampi(t.rear_shock + roundi(by), 0, 10)
			if roundi(by) == 0:
				return {}
		"nos_from":
			if t.nos_jets_hp.is_empty() or absf(by) < 1.0:
				return {}
			nos_from = clampi(nos_from + int(signf(by)), 1, 4)
		"jets":
			if t.nos_jets_hp.is_empty():
				return {}
			for i in t.nos_jets_hp.size():
				t.nos_jets_hp[i] += by
		"gears":
			for i in t.gear_ratios.size():
				t.gear_ratios[i] *= 1.0 + by * (0.5 - i / maxf(1.0, t.gear_ratios.size() - 1.0))
	return {"tune": t, "nos_from": nos_from}
