class_name NetRoom
extends RefCounted
## One room on the friends server: its members and, once started, its event (heads-up, bracket
## or 8-wide), run one race at a time. Racers simulate their own cars and report results; the
## server simulates the AI lanes (official), starts the shared tree, ranks, reports to the event.

## WORKING: races between computer drivers only are being run (Lobby.work).
enum Phase { IDLE, STAGING, RUNNING, RESULTS, HOLDING, WORKING }

## AI lanes count as staged this long after the race was sent.
const AI_READY_S := 3.0
const ARM_TIMEOUT_S := MultiRace.ARM_TIMEOUT_S
const STAGE_TIMEOUT_S := 60.0
const RESULT_TIMEOUT_S := 40.0
const NEXT_TIMEOUT_S := 20.0
## Both games must confirm a stake (locked and saved) within this time, or it is called off.
const HOLD_TIMEOUT_S := 10.0
## Reasons for not finishing that are the player's own doing: they lose even to a broken car.
const QUIT_REASONS: PackedStringArray = ["Disconnected", "Forfeit", "Didn't stage", "No result", "Bad result"]
const STOCK_SPEC := "res://data/cars/vortek_stinger_gt.tres"

var lobby: Lobby
var id := 0
var host := 0
var format := "wide"
var size := 2
var members: Array[int] = []
var started := false
var event: RaceEvent = null
var phase := Phase.IDLE
## Increases with every race sent; messages about another race are ignored.
var race_id := 0
## Tonight's weather for this event (rolled at start; legal formats dry, 8-wide on the street).
var conditions: Conditions = null
## The host's setting for breakdowns (Settings.breakdowns).
var breakdowns := 0
## What the race is for ({} = nothing), the car each member staked, and the running stake's id.
var stake := {}
var offers := {}
var stake_id := ""
## peer -> the other's car as it was shown when they agreed (see offers_shown).
var seen := {}
var _held := {}  ## peer -> true
## What the others are shown of a staked car, and its chances of breaking down: worked out once, when it is put up.
var _shown := {}
var _risks := {}

## Lanes of the current race: {"entrant", "peer" (0 = AI), "name", "spec", "profile"}.
var _lanes: Array[Dictionary] = []
var _label := ""
var _seed := 0
var _clock := 0.0
var _ready := {}  ## lane -> true
var _first_ready := -1.0
var _tree_at := 0.0
var _results_at := 0.0
var _entries := {}  ## lane -> RaceRules entry
var _next_votes := {}
## The start waits for an animal on the strip, and longer for a car that won't start.
var _animal_until := 0.0
var _arm_timeout := ARM_TIMEOUT_S


func _init(p_lobby: Lobby, p_id: int, p_host: int, p_format: String, p_size: int) -> void:
	lobby = p_lobby
	id = p_id
	host = p_host
	format = p_format
	size = p_size
	members.append(p_host)


## The event entrant index of `peer`, or -1.
func entrant_of(peer: int) -> int:
	if event == null:
		return -1
	for i in event.entrants.size():
		if event.entrants[i].get("peer", 0) == peer:
			return i
	return -1


func remove_member(peer: int) -> void:
	members.erase(peer)
	if phase == Phase.IDLE:
		offers.erase(peer)  # the deal was between the two who made it
	if host == peer and not members.is_empty():
		host = members[0]
	match phase:
		Phase.HOLDING:
			_call_off()
		Phase.STAGING:
			var gone := _lane_of(peer)
			if gone >= 0 and not _entries.has(gone):
				_entries[gone] = _dnf(gone, "Disconnected")
			_check_tree()
		Phase.RUNNING:
			var lane := _lane_of(peer)
			if lane >= 0 and not _entries.has(lane):
				_entries[lane] = _dnf(lane, "Disconnected")
			_check_done()
		Phase.RESULTS:
			_check_votes()


## The host starts: for a stake, both games first confirm they hold it.
func start() -> void:
	started = true
	if stake.is_empty():
		_begin()
	else:
		_open_stake()


## Builds the event (members in join order, then AI drivers strongest first) and sends race one.
func _begin() -> void:
	var list := []
	for peer in members:
		var p: Dictionary = lobby.players[peer]
		var spec: CarSpec = p.car if p.car != null else load(STOCK_SPEC)
		var ne := RaceEvent.net_entrant(p.name, peer, spec)
		ne["look"] = p.get("look", Livery.new().to_dict())
		ne["fit"] = p.get("fit", ["", ""])
		list.append(ne)
	var drivers := AiProfile.all()
	drivers.reverse()
	for prof in drivers:
		if list.size() < size:
			list.append(RaceEvent.ai_entrant(prof))
	var event_seed := lobby.rng.randi_range(1, 999999)
	conditions = Conditions.roll(lobby.rng)
	if format == "wide":
		conditions = conditions.street()
	else:
		conditions.wet = false  # a legal strip closes in the rain: friends race on a dry night
	if format == "wide":
		event = RaceEvent.wide(list, event_seed)
	else:
		event = RaceEvent.bracket(list, event_seed)
		if format == "heads_up":
			event.format = "heads_up"
	event.conditions = conditions
	event.online = true
	event.mishaps = Mishap.share_of(breakdowns) if Mishap.enabled else 0.0
	event.on_road = format == "wide"
	_next_race()


func handle(peer: int, msg: Dictionary) -> void:
	var t: String = msg.t
	if t == "next":
		if phase == Phase.RESULTS:
			_next_votes[peer] = true
			_check_votes()
		return
	var rid = msg.get("race_id")
	if not (rid is float or rid is int) or int(rid) != race_id:
		return
	var lane := _lane_of(peer)
	if lane < 0:
		return
	match t:
		"staged":
			if phase == Phase.STAGING:
				_ready[lane] = true
				_first_ready = _clock if _first_ready < 0.0 else minf(_first_ready, _clock)
				_check_tree()
		"state":
			var s := NetProtocol.clean_state(msg.get("s"))
			if (phase == Phase.STAGING or phase == Phase.RUNNING) and not s.is_empty():
				for m in members:
					if m != peer:
						lobby.send(m, {"t": "state", "race_id": race_id, "lane": lane, "s": s})
		"result":
			if _entries.has(lane):
				return
			if phase == Phase.RUNNING:
				_entries[lane] = _entry_from(lane, msg) if _had_time(msg) else _dnf(lane, "Bad result")
				_check_done()
			elif phase == Phase.STAGING and msg.get("dnf") is bool and msg.dnf:
				# Out before the tree (forfeit, rolled through): don't wait for this lane.
				_entries[lane] = _entry_from(lane, msg)
				_check_tree()


func tick(dt: float) -> void:
	if phase == Phase.IDLE:
		return
	_clock += dt
	match phase:
		Phase.HOLDING:
			if _clock >= HOLD_TIMEOUT_S:
				_call_off()
		Phase.STAGING:
			_check_tree()
		Phase.RUNNING:
			if _clock >= _tree_at + RESULT_TIMEOUT_S:
				for lane in _human_lanes():
					if not _entries.has(lane):
						_entries[lane] = _dnf(lane, "No result")
				_check_done()
		Phase.RESULTS:
			if _clock >= _results_at + NEXT_TIMEOUT_S:
				_next_race()


func _next_race() -> void:
	_skip_computer_races(_send_race)


## Runs what is to be raced before somebody's turn comes, then calls `then` with that race ({} = the event is over).
func _skip_computer_races(then: Callable) -> void:
	phase = Phase.WORKING
	var r := event.next_race()
	if r.is_empty() or r.entrants.any(func(i): return event.entrants[i].is_human):
		then.call(r)
		return
	var race := event.ai_race(r)
	lobby.work(func(): return RaceEvent.run_ai_race(race), func(run):
		if not is_gone():
			event.report(event.ai_race_order(r, run))
			_skip_computer_races(then))


## Everybody left while something was being worked out.
func is_gone() -> bool:
	return members.is_empty()


func _send_race(r: Dictionary) -> void:
	if r.is_empty():
		_finish_event("Final standings", [])
		return
	race_id += 1
	_label = r.label
	_seed = event.race_seed()
	_lanes.clear()
	_ready.clear()
	_entries.clear()
	_next_votes.clear()
	_clock = 0.0
	var lane_msgs := []
	var has_ai := false
	var specs: Array[CarSpec] = []
	for i in r.entrants:
		var of: int = event.entrants[i].get("peer", 0)
		var risk_of: Dictionary = lobby.players.get(of, {}).get("risk", {})
		event.entrants[i]["risk"] = _risks.get(of, risk_of)  # as their car is now; at stake nobody has to be believed
		specs.append(event.entrant_spec(i).duplicate() if event.mishaps > 0.0 else event.entrant_spec(i))
	Mishap.before_race(event, r.entrants, specs)
	_animal_until = MultiRace.waits_for_animal(specs)
	_arm_timeout = MultiRace.waits_for_rival(specs)
	for i in r.entrants:
		var e: Dictionary = event.entrants[i]
		var peer: int = e.get("peer", 0) if e.is_human else 0
		var prof: AiProfile = e.profile
		has_ai = has_ai or peer == 0
		var spec := specs[_lanes.size()]
		_lanes.append({"entrant": i, "peer": peer, "name": e.name, "spec": spec, "profile": prof})
		var look: Dictionary = prof.look().to_dict() if prof != null else e.get("look", Livery.new().to_dict())
		lane_msgs.append({"name": e.name, "peer": peer, "profile": prof.id if prof != null else "",
			"car": NetProtocol.spec_to_dict(spec), "look": look, "fit": [prof.tyres(), prof.wheels()] if prof != null else e.get("fit", ["", ""])})
	_first_ready = AI_READY_S if has_ai else -1.0
	phase = Phase.STAGING
	for m in members:
		lobby.send(m, {"t": "race", "race_id": race_id, "label": _label, "seed": _seed, "lanes": lane_msgs,
			"cond": conditions.to_dict()})
	_check_tree()


func _check_tree() -> void:
	if phase != Phase.STAGING or _clock < _animal_until:
		return
	var all_ready := true
	for lane in _human_lanes():
		if members.has(_lanes[lane].peer) and not _ready.has(lane) and not _entries.has(lane):
			all_ready = false
	var timed_out := (_first_ready >= 0.0 and _clock >= _first_ready + _arm_timeout) \
		or _clock >= STAGE_TIMEOUT_S
	if all_ready or timed_out:
		_start_tree()


func _start_tree() -> void:
	var out := []
	for lane in _human_lanes():
		if not _ready.has(lane) or _entries.has(lane):
			out.append(lane)
		if not _ready.has(lane) and not _entries.has(lane):
			_entries[lane] = _dnf(lane, "Didn't stage" if members.has(_lanes[lane].peer) else "Disconnected")
	var delay := lobby.rng.randf_range(DragRun.TREE_DELAY_MIN_S, DragRun.TREE_DELAY_MAX_S)
	var wait := ChristmasTree.roll_wait(ChristmasTree.TreeType.PRO, lobby.rng)
	for m in members:
		lobby.send(m, {"t": "tree", "race_id": race_id, "delay_s": delay, "wait_s": wait, "out": out})
	phase = Phase.RUNNING
	_tree_at = _clock
	_simulate_ai_lanes()
	_check_done()


func _simulate_ai_lanes() -> void:
	var specs: Array[CarSpec] = []
	var profiles: Array[AiProfile] = []
	var lanes := []
	for k in _lanes.size():
		if _lanes[k].peer == 0:
			specs.append(conditions.apply(_lanes[k].spec))
			profiles.append(_lanes[k].profile if _lanes[k].profile != null else AiProfile.get_profile("regular"))
			lanes.append(k)
	if lanes.is_empty():
		return
	var race_seed := _seed
	var of := race_id
	lobby.work(func(): return AiDriver.simulate(specs, profiles, race_seed, ChristmasTree.TreeType.PRO, lanes), func(race):
		if not is_gone() and race_id == of:
			_take_ai_lanes(race, lanes))


func _take_ai_lanes(race: MultiRace, lanes: Array) -> void:
	for j in lanes.size():
		var e := RaceRules.entry_for(race.lanes[j], lanes[j])
		var slip := race.lanes[j].timeslip
		if not e.dnf and not e.red_light:
			e.et = slip.et_s()
			e.mph = slip.mph()
		if e.total_s == INF or e.red_light:
			e.total_s = INF
		_entries[lanes[j]] = e
	_check_done()


func _check_done() -> void:
	if phase != Phase.RUNNING:
		return
	for k in _lanes.size():
		if not _entries.has(k):
			return
	_finish_race()


func _finish_race() -> void:
	var ranked := RaceRules.rank_entries(_entries.values())
	var order: Array[int] = []
	var rows := []
	for e in ranked:
		order.append(int(_lanes[e.lane].entrant))
		rows.append({"place": e.place, "name": _lanes[e.lane].name, "text": _row_text(e)})
	event.report(order)
	if event.is_done() or _any_human_alive():
		_show_results(rows)
	else:
		_skip_computer_races(func(_r): _show_results(rows))  # the rest are races between computer drivers


func _show_results(rows: Array) -> void:
	if event.is_done():
		_finish_event(_label, rows)
		return
	phase = Phase.RESULTS
	_results_at = _clock
	_next_votes.clear()
	for m in members:
		var idx := entrant_of(m)
		var status := "watch" if idx < 0 else ("next" if event.is_alive(idx) else "out")
		lobby.send(m, {"t": "results", "race_id": race_id, "label": _label, "rows": rows,
			"status": status, "champion": "", "standings": []})


func _finish_event(label: String, rows: Array) -> void:
	phase = Phase.IDLE
	started = false
	if not stake.is_empty():
		_close_stake()
	var champ: String = event.entrants[event.champion()].name if event.is_done() else ""
	for m in members:
		lobby.send(m, {"t": "results", "race_id": race_id, "label": label, "rows": rows,
			"status": "done", "champion": champ, "standings": event.standings()})
	lobby.broadcast_lobby()


func _check_votes() -> void:
	if phase != Phase.RESULTS:
		return
	for m in members:
		if not _next_votes.has(m):
			return
	_next_race()


func _any_human_alive() -> bool:
	for i in event.entrants.size():
		if event.entrants[i].is_human and event.is_alive(i):
			return true
	return false


func _human_lanes() -> Array[int]:
	var out: Array[int] = []
	for k in _lanes.size():
		if _lanes[k].peer != 0:
			out.append(k)
	return out


func _lane_of(peer: int) -> int:
	for k in _lanes.size():
		if _lanes[k].peer == peer:
			return k
	return -1


func _dnf(lane: int, reason: String) -> Dictionary:
	var e := {"lane": lane, "total_s": INF, "red_light": false, "foul_s": 0.0, "dnf": true, "reason": reason}
	if lobby.is_shaky() and reason in ["Disconnected", "Didn't stage", "No result"]:
		e["cut_off"] = true  # by us, most likely
	return e


## A racer's reported result as a ranking entry; implausible numbers are a "Bad result".
func _entry_from(lane: int, msg: Dictionary) -> Dictionary:
	if NetProtocol.check_result(msg) != "":
		return _dnf(lane, "Bad result")
	if msg.dnf:
		var why: String = msg.get("reason") if msg.get("reason") is String and msg.reason != "" else "Didn't finish"
		return _dnf(lane, why.left(32))
	if msg.red_light:
		var foul = msg.get("foul_s")
		var f := float(foul) if (foul is float or foul is int) and is_finite(float(foul)) else 0.0
		return {"lane": lane, "total_s": INF, "red_light": true, "foul_s": maxf(0.0, f), "dnf": false, "reason": "Red light"}
	return {"lane": lane, "total_s": float(msg.rt) + float(msg.et), "red_light": false, "foul_s": 0.0,
		"dnf": false, "reason": "", "et": float(msg.et), "mph": float(msg.mph)}


## Nobody can have driven longer than the race has lasted. (Only real servers have a real clock.)
func _had_time(msg: Dictionary) -> bool:
	if not lobby.threaded or not NetProtocol.is_number(msg.get("rt")) or not NetProtocol.is_number(msg.get("et")) or msg.get("dnf") != false or msg.get("red_light") != false:
		return true
	return _clock - _tree_at + 1.0 >= float(msg.rt) + float(msg.et)


## Whether a member has seen the car the other one puts up now.
func has_seen(peer: int) -> bool:
	var shown := offers_shown()
	for m in members:
		if m != peer:
			var o: Dictionary = shown.get(str(m), {})
			var s: Dictionary = seen.get(peer, {})
			if o.is_empty() or str(s.get("model")) != o.model or not NetProtocol.is_number(s.get("value")) or int(s.value) != int(o.value) or str(s.get("class")) != o["class"]:
				return false
	return true


static func _row_text(e: Dictionary) -> String:
	if e.dnf or e.red_light:
		return e.reason
	if e.has("et"):
		return "%.3f  (ET %.3f, %.1f km/h)" % [e.total_s, e.et, Units.kmh(e.mph)]
	return "%.3f" % e.total_s


# --- stakes ---------------------------------------------------------------------

## What the lobby shows of the staked cars: peer -> {"model", "value", "class"}.
func offers_shown() -> Dictionary:
	var out := {}
	for peer in offers:
		out[str(peer)] = _shown[peer]
	return out


## `peer` puts up this car (CarSave data, cleaned).
func offer(peer: int, car: Dictionary) -> void:
	var b := CarSave.parse(car)
	offers[peer] = car
	_shown[peer] = {"model": b.model.display_name, "value": Career.car_value(b), "class": Ghost.car_class(b.to_spec())}
	_risks[peer] = Mishap.risk_of(b)


func _open_stake() -> void:
	phase = Phase.HOLDING
	_clock = 0.0
	_held.clear()
	stake_id = "%d-%d" % [int(Time.get_unix_time_from_system()), lobby.rng.randi()]
	lobby.hall.open_stake(stake_id, stake, members.map(func(m): return lobby.players[m].name))
	for m in members:
		var other: int = members[1] if m == members[0] else members[0]
		lobby.send(m, {"t": "stake_on", "id": stake_id, "type": stake.type, "amount": stake.get("amount", 0),
			"against": lobby.players[other].name, "you": lobby.players[m].name, "server": lobby.hall.server_id})


## A game locked and saved its side of the stake, or couldn't. The race starts when both have.
func on_held(peer: int, msg: Dictionary) -> void:
	if phase != Phase.HOLDING or not members.has(peer) or msg.get("id") != stake_id:
		return
	if not (msg.get("ok") is bool) or not msg.ok:
		_call_off()
		return
	_held[peer] = true
	if _held.has_all(members):
		_begin()


## No race: everyone keeps what they had.
func _call_off() -> void:
	lobby.hall.void_stake(stake_id)
	phase = Phase.IDLE
	started = false
	offers.clear()
	for m in members:
		lobby.send(m, lobby.hall.stake_result(stake_id))
	lobby.broadcast_lobby()


## Entrant who won the stake, or -1 when nobody did: both quit, both broke down, or the server itself cut one of them off.
func _stake_winner() -> int:
	if not event.is_done():
		return -1
	var by_entrant := {}
	for lane in _entries:
		by_entrant[int(_lanes[lane].entrant)] = _entries[lane]
		if _entries[lane].get("cut_off", false):
			return -1
	var first := event.champion()
	if not by_entrant[first].dnf:
		return first
	var quit_first := QUIT_REASONS.has(by_entrant[first].reason)
	var quit_other := QUIT_REASONS.has(by_entrant[1 - first].reason)
	if quit_first == quit_other:
		return -1
	return 1 - first if quit_first else first


## The result is stored first, so someone who dropped out can ask for it later.
func _close_stake() -> void:
	var w := _stake_winner()
	if w >= 0:
		lobby.hall.close_stake(stake_id, event.entrants[w].name, offers.get(event.entrants[1 - w].peer, {}))
	else:
		lobby.hall.void_stake(stake_id)
	for m in members:
		lobby.send(m, lobby.hall.stake_result(stake_id))
	offers.clear()  # the next race needs a new deal
