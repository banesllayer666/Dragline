class_name CarSim
extends RefCounted
## Deterministic 1D drag car physics: engine, clutch, gearbox, rear-tyre traction, aero.
## Step at a fixed dt (1/120 s). See the stage-1 plan for the model.

const G := 9.81
const REV_UP_RPM_S := 9000.0
const REV_DOWN_RPM_S := 6000.0
const CLUTCH_SLIP_EPS_RPM := 30.0
const SLIP_PEAK_MPS := 1.0
const CLUTCH_SLIP_PASSES := 0.3
const SPIN_GRIP_FACTOR := 0.8
const HP_TO_W := 745.7
const SHIFT_WINDOW_RPM := 250.0
const TRACTION_SUBSTEPS := 4
## Throttle the driver can keep while the front wheels are up (no wheelie bars): they pedal it.
const WHEELIE_THROTTLE_FACTOR := 0.6
## Once the front is up it stays up at least this long (no tick-to-tick flicker).
const WHEELIE_MIN_S := 0.25
## How much of what a good rear suspension shifts back, the same work keeps in front on a front-wheel drive.
const FRONT_HOLD := 1.7
## Burnout: the tyres get this much hotter every second, and cool back towards the track afterwards.
const BURNOUT_C_PER_S := 16.0
const TYRE_COOL_S := 70.0
## Tyres inside their window hold this much more than cold ones; every degree over it costs, down to the floor.
const WARM_GRIP := 0.06
const HOT_LOSS_PER_C := 0.0065
const HOT_FLOOR := 0.84
const TYRE_MAX_C := 190.0
## Grip lost for every 100% of torque beyond what the body takes, and the most it can cost.
const TWIST_LOSS := 0.5
const TWIST_LOSS_MAX := 0.4
const BURNOUT_WHEEL_MPS := 12.0
## Springs (see _spring_share): the weight arrives in the first metres, and stays or goes in the ones after. What they are
## worth at most, as a share of the weight that moves.
const HIT_M := 6.0
const HOLD_M := 28.0
const HIT_GAIN := 0.1
const HOLD_GAIN := 0.08
## Wheelie bars touch when nearly all the weight is on the rear tyres. Over BAR_LIGHT the nose flies, and a low bar is better.
const BAR_FROM := 0.75
const BAR_LIGHT := 0.9
const BAR_GAIN := 0.03
## Misfire: power drops to MISFIRE_POWER for MISFIRE_ON_S of every MISFIRE_CYCLE_S above the rpm.
const MISFIRE_CYCLE_S := 0.12
const MISFIRE_ON_S := 0.04
const MISFIRE_POWER := 0.3
const CUTOUT_S := 0.6
## Traction control. Near the limit it trims the drive to a little less than the tyres hold. A short spin it lets go, as a good
## launch has one; when it lasts (this many seconds, gentlest and sharpest setting) it takes out enough to make them grip again.
## Then the most it takes, and how fast it takes and gives back (per second): always a little late.
const TC_NEAR := 0.85
const TC_WAIT_SOFT := 0.6
const TC_WAIT_SHARP := 0.2
const TC_HOLDING := 0.95
const TC_SPINNING := 0.6
const TC_MAX_CUT := 0.75
const TC_TAKE_PER_S := 9.0
const TC_GIVE_PER_S := 3.0

var spec: CarSpec
var time_s := 0.0
var speed_mps := 0.0
var wheel_speed_mps := 0.0
var distance_m := 0.0
var accel_mps2 := 0.0
var engine_rpm := 0.0
var gear := 1
var is_shifting := false
var wheelspin := false
var wheelie := false
var limiter_hit := false
var nos_active := false
var nos_remaining_s := 0.0
## Temperature of the driven tyres, in °C: the track's until a burnout.
var tyre_c := 0.0
## Torque on the ground against what the body takes: now, and the most of this run. Over 1 it twists.
var twist := 0.0
var peak_twist := 0.0
## Fault symptoms seen this run, each kind once: {"t": seconds, "text"} (the data log shares it).
var events: Array[Dictionary] = []
## A part broke: no more drive. What it was, in a word.
var broken := false
var broke_what := ""
## What goes wrong on this run, or null: nothing does.
var trouble: Trouble = null
## {"time_s", "from_gear", "to_gear", "rpm", "quality"}; quality: early|perfect|late|over_rev|down
var shift_log: Array[Dictionary] = []

var _shift_timer := 0.0
var _pending_gear := 1
var _wheelie_hold_s := 0.0
var _cut_left_s := 0.0
var _cut_done := false
var _logged := {}
## Share of the torque traction control is holding back.
var _tc_cut := 0.0
var _tc_on := false
var _spun_s := 0.0
## What the driven tyres could hold a moment ago, in N.
var _tyres_hold := 0.0


func _init(car_spec: CarSpec) -> void:
	spec = car_spec
	engine_rpm = spec.idle_rpm
	nos_remaining_s = spec.nos_capacity_s
	tyre_c = spec.track_c
	if spec.mishap > 0.0:
		trouble = Trouble.new(spec)


## × grip at the tyres' temperature: 1 as cold as the track, best inside the window, worse and worse over it.
func tyre_temp_grip() -> float:
	var low := spec.tyre_opt_c - spec.tyre_window_c
	var high := spec.tyre_opt_c + spec.tyre_window_c
	if tyre_c > high:
		return maxf(HOT_FLOOR, 1.0 + WARM_GRIP - (tyre_c - high) * HOT_LOSS_PER_C)
	if tyre_c >= low:
		return 1.0 + WARM_GRIP
	return 1.0 + WARM_GRIP * clampf((tyre_c - spec.track_c) / maxf(1.0, low - spec.track_c), 0.0, 1.0)


## -1 too cold, 0 right, 1 too hot.
func tyre_state() -> int:
	if tyre_c > spec.tyre_opt_c + spec.tyre_window_c:
		return 1
	return 0 if tyre_c >= spec.tyre_opt_c - spec.tyre_window_c else -1


func shift_light_on() -> bool:
	return engine_rpm >= spec.shift_light_rpm - SHIFT_WINDOW_RPM


func step(input: RunInput, dt: float) -> void:
	time_s += dt
	tyre_c -= (tyre_c - spec.track_c) * dt / TYRE_COOL_S
	var driver_thr := clampf(input.throttle, 0.0, 1.0)
	# Front wheels up: the driver pedals it. NOS still follows the driver's foot.
	var thr := driver_thr * (WHEELIE_THROTTLE_FACTOR + (spec.handling - 0.5) * 0.3 if wheelie else 1.0)

	if input.transbrake:
		# Held by the brake, an engine can't turn its converter faster than the stall speed.
		var leave_at := minf(spec.launch_rpm, spec.stall_rpm) if spec.is_automatic() else spec.launch_rpm
		var target := spec.idle_rpm + thr * (leave_at - spec.idle_rpm)
		var rate := REV_UP_RPM_S if target > engine_rpm else REV_DOWN_RPM_S
		engine_rpm = move_toward(engine_rpm, target, rate * dt)
		speed_mps = 0.0
		wheel_speed_mps = 0.0
		accel_mps2 = 0.0
		wheelspin = false
		nos_active = false
		wheelie = false
		_wheelie_hold_s = 0.0
		twist = 0.0
		_tc_cut = 0.0
		_tc_on = false
		_spun_s = 0.0
		return

	if trouble != null:
		trouble.watch(self, driver_thr, dt)
		thr *= trouble.foot_left()
	_update_shifting(input, dt)

	var ratio := _ratio(gear)
	var wheel_equiv_rpm := _rpm_for(gear)
	var nos_ready := input.nos and nos_remaining_s > 0.0 and driver_thr >= 0.9 and spec.nos_hp_for_gear(gear) > 0.0 \
		and engine_rpm >= spec.nos_min_rpm and engine_rpm < spec.rev_limiter_rpm and not is_shifting
	nos_active = nos_ready and not spec.nos_disabled
	if nos_ready and spec.nos_disabled:
		_log("nos", "NOS didn't fire")
	var nos_torque := 0.0
	if nos_active:
		nos_torque = spec.nos_hp_for_gear(gear) * HP_TO_W / (engine_rpm * TAU / 60.0)
		nos_remaining_s = maxf(0.0, nos_remaining_s - dt)
	var eng_t := thr * (spec.engine_torque_in(engine_rpm, gear) if trouble == null else trouble.torque(spec, engine_rpm, gear)) + nos_torque
	if engine_rpm >= spec.rev_limiter_rpm:
		eng_t = 0.0
		limiter_hit = true
	eng_t = _fault_torque(eng_t, dt)
	if broken:
		nos_active = false

	if eng_t > spec.clutch_nm and not spec.is_automatic():
		eng_t = spec.clutch_nm + (eng_t - spec.clutch_nm) * CLUTCH_SLIP_PASSES
	var drive_t := 0.0
	if spec.is_automatic():
		if not is_shifting:
			drive_t = eng_t * spec.converter_gain(wheel_equiv_rpm, engine_rpm) * ratio * spec.drivetrain_efficiency
		_turn_converter(_rpm_for(_pending_gear) if is_shifting else wheel_equiv_rpm, thr, dt)
	elif is_shifting:
		engine_rpm = move_toward(engine_rpm, maxf(_rpm_for(_pending_gear), spec.idle_rpm),
				REV_DOWN_RPM_S * dt)
	elif trouble != null and trouble.slipping:
		drive_t = eng_t * ratio * spec.drivetrain_efficiency * trouble.clutch_passes()
		engine_rpm = trouble.slip_rpm(self, wheel_equiv_rpm, dt)
	elif engine_rpm > wheel_equiv_rpm + CLUTCH_SLIP_EPS_RPM:
		drive_t = eng_t * ratio * spec.drivetrain_efficiency
		engine_rpm = maxf(maxf(wheel_equiv_rpm, spec.idle_rpm), engine_rpm - spec.clutch_lock_rpm_s * dt)
	else:
		drive_t = eng_t * ratio * spec.drivetrain_efficiency
		engine_rpm = maxf(wheel_equiv_rpm, spec.idle_rpm)

	var drive_f := drive_t / spec.tyre_radius_m
	if spec.traction_control > 0.0:
		drive_f *= 1.0 - _traction_cut(drive_f, dt)
	# Tyre/body integration is stiff at high grip: sub-step it so it stays stable.
	var h := dt / TRACTION_SUBSTEPS
	var spun := false
	var lifted := false
	for i in TRACTION_SUBSTEPS:
		_integrate_traction(drive_f, h)
		spun = spun or wheelspin
		lifted = lifted or wheelie
	wheelspin = spun
	wheelie = lifted


## The engine goes to the speed its converter lets it have, never slower than the gearbox side and never past the limiter.
func _turn_converter(out_rpm: float, thr: float, dt: float) -> void:
	var target := minf(spec.converter_rpm(out_rpm, thr), spec.rev_limiter_rpm + 1.0)
	var rate := REV_UP_RPM_S if target > engine_rpm else REV_DOWN_RPM_S
	engine_rpm = maxf(move_toward(engine_rpm, target, rate * dt), minf(out_rpm, spec.rev_limiter_rpm + 1.0))


## Traction control: the share of the drive it holds back. Once the tyres slip it lets through a little less than they hold.
func _traction_cut(drive_f: float, dt: float) -> float:
	var slip := wheel_speed_mps - speed_mps
	_spun_s = _spun_s + dt if slip > SLIP_PEAK_MPS else 0.0
	var lasts := _spun_s > lerpf(TC_WAIT_SOFT, TC_WAIT_SHARP, spec.traction_control)
	if lasts or (slip > TC_NEAR and slip <= SLIP_PEAK_MPS):
		_tc_on = true
	var want := 0.0
	if _tc_on and drive_f > 0.0 and (lasts or slip <= SLIP_PEAK_MPS):
		# What spins up with the car takes its share of the drive before the road gets any.
		var lets := _tyres_hold * (1.0 + spec.wheel_inertia_kg / spec.mass_kg) * (TC_SPINNING if slip > SLIP_PEAK_MPS else TC_HOLDING)
		want = clampf(1.0 - lets / drive_f, 0.0, TC_MAX_CUT)
		_tc_on = want > 0.0  # on guard until the tyres hold all there is
	_tc_cut = move_toward(_tc_cut, want, (TC_TAKE_PER_S if want > _tc_cut else TC_GIVE_PER_S) * dt)
	return _tc_cut


## Engine torque after fault symptoms: misfire, cut-out, breakage (no drive at all).
func _fault_torque(eng_t: float, dt: float) -> float:
	if spec.break_at_m >= 0.0 and distance_m >= spec.break_at_m and not broken:
		stop_driving(spec.break_reason)
		_log("break", "Broke: %s" % spec.break_reason)
	if broken:
		return 0.0
	if spec.cutout_at_m >= 0.0 and not _cut_done and distance_m >= spec.cutout_at_m:
		_cut_done = true
		_cut_left_s = CUTOUT_S
		_log("cutout", "Engine cut out at %d m" % roundi(spec.cutout_at_m))
	if _cut_left_s > 0.0:
		_cut_left_s -= dt
		return 0.0
	if spec.misfire_rpm > 0.0 and engine_rpm >= spec.misfire_rpm:
		_log("misfire", "Misfire above %d rpm" % roundi(spec.misfire_rpm))
		if fmod(time_s, MISFIRE_CYCLE_S) < MISFIRE_ON_S:
			return eng_t * MISFIRE_POWER
	return eng_t


## No more drive from here on.
func stop_driving(what: String) -> void:
	broken = true
	broke_what = what


## Boost the engine has at `rpm` (its own speed, unless told otherwise): none once the turbo is gone.
func boost_now(rpm := -1.0) -> float:
	return 0.0 if trouble != null and trouble.no_boost() else spec.boost_in(rpm if rpm >= 0.0 else engine_rpm, gear)


## The starter turns the engine (`on`), or it stands still.
func crank(on: bool, dt: float) -> void:
	time_s += dt
	tyre_c -= (tyre_c - spec.track_c) * dt / TYRE_COOL_S
	engine_rpm = Trouble.CRANK_RPM if on else 0.0


func _log(kind: String, text: String) -> void:
	if _logged.has(kind):
		return
	_logged[kind] = true
	events.append({"t": time_s, "text": text})


## Standing burnout (front brake on, rear wheels spinning): the car stays put, the tyres heat up.
func burnout(dt: float) -> void:
	time_s += dt
	engine_rpm = move_toward(engine_rpm, minf(spec.launch_rpm, spec.stall_rpm) if spec.is_automatic() else spec.launch_rpm, REV_UP_RPM_S * dt)
	speed_mps = 0.0
	wheel_speed_mps = BURNOUT_WHEEL_MPS
	wheelspin = true
	tyre_c = minf(TYRE_MAX_C, tyre_c + BURNOUT_C_PER_S * dt)


func _integrate_traction(drive_f: float, h: float) -> void:
	var weight := spec.mass_kg * G
	# Weight moves to the rear under power; it can never exceed the whole car (front wheels up).
	var moved := spec.mass_kg * accel_mps2 * spec.cg_height_m / spec.wheelbase_m
	var raw_rear := weight * spec.rear_weight_fraction + moved * spec.weight_transfer_mult
	var rear_load := clampf(raw_rear, 0.0, weight)
	if spec.drive == 1.0:  # front-wheel drive: what moves back is lost, and good suspension keeps it in front
		rear_load = clampf(weight * (1.0 - spec.rear_weight_fraction) - moved * maxf(0.05, 1.0 - FRONT_HOLD * (spec.weight_transfer_mult - 1.0)), weight * 0.15, weight)
	elif spec.drive == 2.0:
		rear_load = weight
	if raw_rear > weight and not spec.wheelie_bars and spec.drive == 0.0:
		wheelie = true
		_wheelie_hold_s = WHEELIE_MIN_S
	elif _wheelie_hold_s > 0.0:
		_wheelie_hold_s -= h
	else:
		wheelie = false
	var max_tr := spec.tyre_grip * tyre_temp_grip() * rear_load
	# What reaches the ground twists the body, and a twisted body doesn't sit on its tyres.
	twist = minf(drive_f, max_tr) * spec.tyre_radius_m / spec.rigidity_nm
	if twist > 1.0:
		max_tr *= 1.0 - minf(TWIST_LOSS_MAX, TWIST_LOSS * (twist - 1.0))
		if twist > 1.08:
			_log("twist", "The body twisted at the launch")
	peak_twist = maxf(peak_twist, twist)
	_tyres_hold = max_tr
	if trouble != null:
		max_tr *= trouble.grip()
	var slip := wheel_speed_mps - speed_mps
	var traction: float
	if slip <= SLIP_PEAK_MPS:
		traction = max_tr * clampf(slip / SLIP_PEAK_MPS, -1.0, 1.0)
	else:
		traction = max_tr * (SPIN_GRIP_FACTOR + (spec.handling - 0.5) * 0.3)
	wheelspin = slip > SLIP_PEAK_MPS

	var resist := 0.5 * spec.air_density * spec.drag_area_m2 * speed_mps * speed_mps
	if speed_mps > 0.0:
		resist += spec.rolling_resistance * weight
		if trouble != null:
			resist += trouble.holds_back() * spec.mass_kg
	accel_mps2 = (traction - resist) / spec.mass_kg
	# What the springs do with the push: a share of it more or less. The wheels don't feel it, so a setting never makes a car bog or spin.
	var springs := _spring_share(moved, raw_rear / weight, weight)
	if springs != 0.0:
		accel_mps2 += traction * springs / spec.mass_kg
	speed_mps = maxf(0.0, speed_mps + accel_mps2 * h)
	if spec.lane_grip != 1.0 or spec.bump_at_m > 0.0:  # only the speed: the weight on the tyres doesn't change with the lane
		speed_mps = maxf(0.0, speed_mps + traction * (Lanes.grip_at(spec, distance_m) - 1.0) / spec.mass_kg * h)
	wheel_speed_mps = maxf(0.0, wheel_speed_mps + (drive_f - traction) / spec.wheel_inertia_kg * h)
	if not is_shifting:
		# Hard limiter: the engine can't spin the wheels past the limiter in this gear.
		wheel_speed_mps = minf(wheel_speed_mps, _wheel_speed_at(spec.rev_limiter_rpm + 1.0, gear))
	distance_m += speed_mps * h


## What the settings of the springs and the wheelie bars are worth now, as a share of the push: 0 with the usual ones.
func _spring_share(moved: float, lift: float, weight: float) -> float:
	var out := 0.0
	if spec.settle_rate != 1.0 or spec.hold_rate != 1.0:
		var want := spring_want(spec)
		var back := clampf(moved * spec.weight_transfer_mult / weight, 0.0, 0.6)
		var arriving := clampf(1.0 - distance_m / HIT_M, 0.0, 1.0)
		var staying := clampf(distance_m / HIT_M, 0.0, 1.0) * clampf(2.0 - distance_m / (HOLD_M * 0.5), 0.0, 1.0)
		out += back * (HIT_GAIN * arriving * _suits((spec.settle_rate - 1.0) * 2.0, want.x) + HOLD_GAIN * staying * _suits((spec.hold_rate - 1.0) * 2.0, want.y))
	if spec.bar_height != 0.5 and spec.wheelie_bars and spec.drive == 0.0:
		# A high bar lets a light nose carry its weight back; with power to spare that is time in the air, and a low one saves it.
		var near := clampf((lift - BAR_FROM) / 0.15, 0.0, 1.0)
		out += BAR_GAIN * near * _suits((spec.bar_height - 0.5) * 2.0, clampf((BAR_LIGHT - lift) / 0.12, -1.0, 1.0))
	return out


## How much better (above 0) or worse `set_to` is than the middle for something that is best at `want`; all from -1 to 1.
static func _suits(set_to: float, want: float) -> float:
	return sqrt(0.04 + want * want) - sqrt(0.04 + (set_to - want) * (set_to - want))


## What this car wants tonight from its front (x) and rear (y) springs, from -1 to 1. Above 0: a hard hit, and weight that
## stays. Below 0: a gentle one, and tyres that follow the road. Grip that is there takes the hit, a slippery road gives way under it.
static func spring_want(s: CarSpec) -> Vector2:
	var track := clampf((s.track_grip - 0.95) * 10.0, -1.0, 0.8)
	var rubber := clampf((s.tyre_grip / maxf(0.1, s.track_grip) - 1.6) * 0.5, -0.2, 0.4)
	if s.drive == 1.0:  # the weight that goes back is missing in front: keep the nose down, and let it come back soon
		return Vector2(-0.6 - 0.3 * track, -0.6 - 0.3 * track)
	var want := clampf(track + rubber, -1.0, 1.0)
	return Vector2(want, want) * (0.5 if s.drive == 2.0 else 1.0)  # all four driven: where the weight is matters less


func _update_shifting(input: RunInput, dt: float) -> void:
	if is_shifting:
		_shift_timer -= dt
		if _shift_timer <= 1e-9:
			gear = _pending_gear
			is_shifting = false
			limiter_hit = false
		return
	if (input.shift_up or input.shift_down) and trouble != null and trouble.jams(self):
		return
	if input.shift_up:
		if gear < spec.gear_count():
			_begin_shift(gear + 1, _upshift_quality())
	elif input.shift_down and gear > 1 and _rpm_for(gear - 1) < spec.rev_limiter_rpm:
		_begin_shift(gear - 1, "down")


func _begin_shift(to_gear: int, quality: String) -> void:
	shift_log.append({"time_s": time_s, "from_gear": gear, "to_gear": to_gear,
		"rpm": engine_rpm, "quality": quality})
	_pending_gear = to_gear
	_shift_timer = spec.shift_time_s
	is_shifting = true


func _upshift_quality() -> String:
	if limiter_hit:
		return "over_rev"
	if engine_rpm < spec.shift_light_rpm - SHIFT_WINDOW_RPM:
		return "early"
	if engine_rpm > spec.shift_light_rpm + SHIFT_WINDOW_RPM:
		return "late"
	return "perfect"


func _ratio(g: int) -> float:
	return spec.gear_ratios[g - 1] * spec.final_drive


## Engine rpm the drive wheels' surface speed corresponds to in gear `g`.
func _rpm_for(g: int) -> float:
	return wheel_speed_mps / spec.tyre_radius_m * 60.0 / TAU * _ratio(g)


func _wheel_speed_at(rpm: float, g: int) -> float:
	return rpm / _ratio(g) * TAU / 60.0 * spec.tyre_radius_m
