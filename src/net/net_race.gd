class_name NetRace
extends RefCounted
## One client's online race, built from the server's "race" message. The player's own car and the
## AI cars are simulated here (AI with the server's seeds, for display: the server's AI result is
## the official one); other players' cars follow their snapshots (RemoteRun). The tree starts when
## the server's "tree" message arrives, so reaction times don't depend on ping.

const STOCK_SPEC := "res://data/cars/vortek_stinger_gt.tres"
const STATE_EVERY_TICKS := 6

var race_id := 0
var label := ""
var seed := 0
var lanes: Array[DragRun] = []
var names: Array[String] = []
## Each lane's look (Livery dicts, cleaned).
var looks: Array[Dictionary] = []
## The model each computer driver turns up in ("" for a person: their car's name says it).
var rival_cars: Array[String] = []
## Each lane's tyres and wheels as they show: [tyre part, wheel part] ("" = its own; WheelArt.clean_fit).
var fits: Array = []
## Lane of this player, or -1 when watching.
var my_lane := -1
var tree: ChristmasTree = null
var time_s := 0.0
## The server's "results" message once it has arrived.
var results := {}
## Tonight's weather, applied to every lane.
var conditions: Conditions = Conditions.standard()

var _drivers := {}  ## lane -> AiDriver
var _out: Array[Dictionary] = []
var _ticks := 0
var _staged_sent := false
var _result_sent := false
var _final_state_sent := false


func _init(def: Dictionary, my_peer: int) -> void:
	race_id = int(def.get("race_id", 0))
	label = str(def.get("label", ""))
	seed = int(def.get("seed", 0))
	var c := Conditions.from_dict(def.get("cond"))
	if c != null:
		conditions = c
	var list = def.get("lanes", [])
	if not (list is Array):
		list = []
	for k in list.size():
		var l = list[k]
		if not (l is Dictionary):
			l = {}
		var spec := NetProtocol.spec_from_dict(l.get("car"))
		if spec == null:
			spec = load(STOCK_SPEC)
		spec = conditions.apply(spec)
		var peer := int(l.get("peer", 0)) if (l.get("peer") is float or l.get("peer") is int) else 0
		var run: DragRun
		var rival_car := ""
		if peer == 0:
			run = DragRun.new(spec, ChristmasTree.TreeType.PRO, seed * 31 + k)
			var p := AiProfile.get_profile(str(l.get("profile", "")))
			rival_car = p.car_id() if p != null else ""
			_drivers[k] = AiDriver.new(p if p != null else AiProfile.get_profile("regular"), seed * 8 + k)
		elif peer == my_peer:
			run = DragRun.new(spec, ChristmasTree.TreeType.PRO, seed * 31 + k)
			my_lane = k
		else:
			run = RemoteRun.new(spec, ChristmasTree.TreeType.PRO, seed * 31 + k)
		run.auto_arm = false
		lanes.append(run)
		names.append(str(l.get("name", "?")))
		rival_cars.append(rival_car)
		looks.append(Livery.from_dict(l.get("look")).to_dict())
		fits.append(WheelArt.clean_fit(l.get("fit")))


func is_racing() -> bool:
	return my_lane >= 0


func my_run() -> DragRun:
	return lanes[my_lane] if my_lane >= 0 else null


func step(my_input: RunInput, dt: float) -> void:
	time_s += dt
	_ticks += 1
	for k in lanes.size():
		var lane := lanes[k]
		if k == my_lane:
			lane.step(my_input, dt)
		elif _drivers.has(k):
			lane.step(_drivers[k].input_for(lane), dt)
		else:
			lane.step(RunInput.make(0.0, false), dt)
		# A local lane that stages after the tree came still races on it.
		if tree != null and not (lane is RemoteRun) and lane.phase == DragRun.Phase.STAGED and lane.tree == null:
			lane.arm(tree)
	if my_lane >= 0:
		_queue_own_messages()


## Messages for the server since the last call.
func take_outgoing() -> Array[Dictionary]:
	var out := _out
	_out = []
	return out


## The server started the tree: it goes green on this client `delay_s` from now. Lanes in `out`
## didn't stage in time.
func on_tree(delay_s: float, out: Array, wait_s := 0.0) -> void:
	if tree != null:
		return
	tree = ChristmasTree.new(ChristmasTree.TreeType.PRO, time_s + delay_s, wait_s)
	var dq := {}
	for o in out:
		if o is float or o is int:
			dq[int(o)] = true
	for k in lanes.size():
		var lane := lanes[k]
		if lane is RemoteRun:
			lane.tree = tree  # for the lights on screen
		elif k == my_lane and (dq.has(k) or lane.phase == DragRun.Phase.STAGING):
			lane.disqualify("Didn't stage")
		elif lane.phase == DragRun.Phase.STAGED:
			lane.arm(tree)


func on_state(lane: int, s: Dictionary) -> void:
	if lane >= 0 and lane < lanes.size() and lanes[lane] is RemoteRun:
		(lanes[lane] as RemoteRun).apply(s)


func forfeit() -> void:
	var run := my_run()
	if run != null and run.phase != DragRun.Phase.FINISHED:
		run.disqualify("Forfeit")


## This player's result as sent to the server (no times when the car didn't finish).
func result_payload() -> Dictionary:
	var run := my_run()
	var e := RaceRules.entry_for(run, my_lane)
	var d := {"t": "result", "race_id": race_id, "dnf": e.dnf, "red_light": e.red_light,
		"foul_s": e.foul_s, "reason": e.reason}
	if not e.dnf and not e.red_light:
		d.rt = run.timeslip.reaction_time_s()
		d.et = run.timeslip.et_s()
		d.mph = run.timeslip.mph()
	return d


func snapshot() -> Dictionary:
	var run := my_run()
	var s := {"f": run.front_m, "v": run.car.speed_mps, "w": run.car.wheel_speed_mps,
		"sp": run.car.wheelspin, "n": run.car.nos_active, "p": run.phase}
	if run.car.trouble != null and run.car.trouble.on:
		s["m"] = true
	return s


func _queue_own_messages() -> void:
	var run := my_run()
	if not _staged_sent and run.is_ready_to_arm():
		_staged_sent = true
		_out.append({"t": "staged", "race_id": race_id})
	var finished := run.phase == DragRun.Phase.FINISHED
	if not _final_state_sent and (_ticks % STATE_EVERY_TICKS == 0 or finished):
		_out.append({"t": "state", "race_id": race_id, "s": snapshot()})
		_final_state_sent = finished
	if finished and not _result_sent:
		_result_sent = true
		_out.append(result_payload())
