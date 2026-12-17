class_name RemoteRun
extends DragRun
## Another player's car in an online race, drawn from the state snapshots they send (about 20 a
## second). Between snapshots it carries on at the last speed; after the finish it coasts down.

const COAST_DECEL_MPS2 := 8.0


## Applies a snapshot {f, v, w, sp, n, p}; ignored unless every field has the right type.
func apply(s: Dictionary) -> void:
	if NetProtocol.clean_state(s).is_empty():
		return
	var p := int(s.p)
	if p < Phase.STAGING or p > Phase.FINISHED:
		return
	front_m = float(s.f)
	car.speed_mps = maxf(0.0, float(s.v))
	car.wheel_speed_mps = maxf(0.0, float(s.w))
	car.wheelspin = s.sp
	car.nos_active = s.n
	phase = p as Phase
	if phase != Phase.STAGING or front_m > START_FRONT_M or s.get("m", false):
		start_left_s = 0.0  # it runs
	if s.get("m") is bool and s.m and car.trouble != null and not car.trouble.on:
		car.trouble.on = true
		if Trouble.STOPS.has(car.trouble.kind):
			car.stop_driving(Trouble.STOPS[car.trouble.kind])


func step(_input: RunInput, dt: float) -> void:
	time_s += dt
	if phase == Phase.FINISHED:
		car.speed_mps = maxf(0.0, car.speed_mps - COAST_DECEL_MPS2 * dt)
		car.wheel_speed_mps = car.speed_mps
	if phase == Phase.RUNNING or phase == Phase.FINISHED:
		front_m += car.speed_mps * dt
