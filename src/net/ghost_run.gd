class_name GhostRun
extends RemoteRun
## A recorded pass (Ghost data) driven again in its own lane: it waits for `tree`, leaves on its recorded
## reaction and repeats its samples. With `you` it leaves the moment you do, so who is first at the line has the better time.

var ghost := {}
var you: DragRun = null


func _init(spec: CarSpec, p_ghost: Dictionary) -> void:
	super(spec, ChristmasTree.TreeType.PRO, 1)
	ghost = p_ghost
	auto_arm = false
	front_m = ghost.front0
	phase = Phase.STAGED


## Seconds from green to its nose crossing the line.
func total_s() -> float:
	return float(ghost.rt) + float(ghost.et)


func step(_input: RunInput, dt: float) -> void:
	time_s += dt
	if phase == Phase.FINISHED:
		car.speed_mps = maxf(0.0, car.speed_mps - COAST_DECEL_MPS2 * dt)
		car.wheel_speed_mps = car.speed_mps
		front_m += car.speed_mps * dt
		return
	if tree == null or (you != null and you.launch_time_s() <= 0.0):
		return
	var t := time_s - (tree.green_time_s() + float(ghost.start) if you == null else you.launch_time_s())
	if t < 0.0:
		return
	phase = Phase.RUNNING
	var at := t * DataLog.SAMPLE_HZ
	var i := int(at)
	var last: int = ghost.d.size() - 1
	if i < last:
		front_m = float(ghost.front0) + lerpf(float(ghost.d[i]), float(ghost.d[i + 1]), at - i)
		car.speed_mps = lerpf(float(ghost.v[i]), float(ghost.v[i + 1]), at - i) / Timeslip.MPS_TO_MPH
	else:
		front_m += car.speed_mps * dt  # between the last sample and the line
	car.wheel_speed_mps = car.speed_mps
	if front_m >= finish_m:
		phase = Phase.FINISHED
