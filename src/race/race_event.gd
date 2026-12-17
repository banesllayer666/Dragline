class_name RaceEvent
extends RefCounted
## A sequence of races: heads-up (one race), bracket (2–8 entrants, elimination ladder with byes)
## or 8-wide (one race of everyone). Entrants: {"name", "is_human", "profile" (AiProfile|null),
## "build" (CarBuild)}. Races without a human are simulated instantly with AI drivers.

const MAX_ENTRANTS := 8
const DT := 1.0 / 120.0

var format: String = ""
var entrants: Array[Dictionary] = []
var seed: int = 1
## Weather and track for every race of the event (null = standard night).
var conditions: Conditions = null
## What was unexpected about tonight ("" = nothing), for the race screen.
var surprise := ""
## Lights, or somebody with a flag.
var tree_type := ChristmasTree.TreeType.PRO
## Race distance of the event's venue.
var finish_m := Timeslip.QUARTER_M

var _round: Array[Dictionary] = []  ## matches: {"a", "b", "winner"}; b == -1 is a bye
var _round_number := 0
var _champion := -1
var _finish_order: Array[int] = []  ## wide: final order; bracket: elimination order, reversed later
var _races_run := 0
var _first_pairs: Array = []
## best_of_3: race wins per entrant (index 0 and 1).
var wins: Array[int] = [0, 0]
## Dial-in (handicap) racing: each entrant's declared ET (entrant index -> seconds).
## A contracted driver racing your car ("" = you drive), and the plan the pit gives them.
var driver_id := ""
var plan := {"short_shift": false, "nos_from": -1, "soft_launch": false}
## Races won by the human's car this event, and whether a part broke under it.
var human_race_wins := 0
var human_broke := false
## The human's engine between rounds (see EngineHeat): how hot it is, the minutes you let it cool, and ice since the last run.
var engine_c := EngineHeat.GOOD_C
var waited_min := 0.0
var iced := false
var dial_in := false
var dials := {}
## Who runs in which lane (one against one).
var lanes := LaneChoice.new()
## A grudge night: no clocks, so nothing about this race may say a time (see GrudgeRace, GrudgeNight).
var no_times := false
## Metres an entrant starts ahead of the line (entrant -> metres), and who may leave first (-1 = both on the flag).
var ahead := {}
var break_for := -1
## Breakdowns and animals (Mishap): × every chance, 0 = none. An animal can come here at all, runs over the road or holds up a
## strip's start, and has had its one chance this event. Friends' races, where the server rolls.
var mishaps := 0.0
var animals := true
var on_road := false
var animal_rolled := false
## The animal of this event: {"run" (races_run), "at_m", "strength"}. It stays if the same race is set up again.
var animal := {}
var online := false

## Standard bracket placement by bracket size: seed 1 meets the last seed, and the top two seeds
## can only meet in the final.
const SEED_PAIRS := {2: [[0, 1]], 4: [[0, 3], [1, 2]], 8: [[0, 7], [3, 4], [1, 6], [2, 5]]}


static func human_entrant(name: String, build: CarBuild) -> Dictionary:
	return {"name": name, "is_human": true, "profile": null, "build": build}


## An online player: their car arrives as a snapshot, not a build.
static func net_entrant(name: String, peer: int, spec: CarSpec) -> Dictionary:
	return {"name": name, "is_human": true, "peer": peer, "spec": spec, "profile": null, "build": null}


static func ai_entrant(p: AiProfile) -> Dictionary:
	return {"name": p.display_name, "is_human": false, "profile": p, "build": p.build()}


static func heads_up(human: Dictionary, ai: Dictionary, p_seed := 1) -> RaceEvent:
	var ev := bracket([human, ai], p_seed)
	ev.format = "heads_up"
	return ev


static func bracket(list: Array, p_seed := 1) -> RaceEvent:
	if list.size() < 2 or list.size() > MAX_ENTRANTS:
		return null
	var ev := RaceEvent.new()
	ev.format = "bracket"
	ev._setup(list, p_seed)
	var size := 2
	while size < list.size():
		size *= 2
	# Slots past the field are byes, which fall to the top seeds.
	for pair in SEED_PAIRS[size]:
		ev._first_pairs.append(pair.duplicate())
		ev._round.append({"a": pair[0], "b": pair[1] if pair[1] < list.size() else -1, "winner": -1})
	ev._resolve_byes()
	return ev


## A call-out series: the same two race until one has won twice (at most 3 runs).
static func best_of_3(a: Dictionary, b: Dictionary, p_seed := 1) -> RaceEvent:
	var ev := RaceEvent.new()
	ev.format = "best_of_3"
	ev._setup([a, b], p_seed)
	return ev


static func wide(list: Array, p_seed := 1) -> RaceEvent:
	if list.size() < 2 or list.size() > MAX_ENTRANTS:
		return null
	var ev := RaceEvent.new()
	ev.format = "wide"
	ev._setup(list, p_seed)
	return ev


func races_run() -> int:
	return _races_run


## First-round pairings by entrant index (a bye shows the empty slot's index).
func first_round_pairs() -> Array:
	return _first_pairs


## True while entrant `i` can still race in this event.
func is_alive(i: int) -> bool:
	return not is_done() and not _finish_order.has(i)


func is_done() -> bool:
	return _champion >= 0


func champion() -> int:
	return _champion


## The next race to run: {"entrants": [indices], "round": int, "label": String}, or {} when done.
func next_race() -> Dictionary:
	if is_done():
		return {}
	if format == "best_of_3":
		return {"entrants": [0, 1], "round": _races_run, "label": "Run %d of 3 (%d-%d)" % [_races_run + 1, wins[0], wins[1]]}
	if format == "wide":
		var all: Array[int] = []
		for i in entrants.size():
			all.append(i)
		return {"entrants": all, "round": 0, "label": "Street race"}
	for m in _round:
		if m.winner < 0:
			return {"entrants": [m.a, m.b], "round": _round_number, "label": _round_label()}
	return {}


## Finishing order of the race returned by next_race(), as entrant indices (winner first).
func report(order: Array) -> void:
	if is_done() or order.is_empty():
		return
	lanes.clear()
	if entrants[int(order[0])].is_human:
		human_race_wins += 1
	if format == "best_of_3":
		_races_run += 1
		var w := int(order[0])
		wins[w] += 1
		if wins[w] >= 2:
			_champion = w
			_finish_order.append(1 - w)
		return
	if format == "wide":
		_races_run += 1
		for i in order:
			_finish_order.append(int(i))
		_champion = int(order[0])
		return
	for m in _round:
		if m.winner < 0 and order.has(m.a) and order.has(m.b):
			_races_run += 1
			m.winner = int(order[0])
			_finish_order.append(m.b if m.winner == m.a else m.a)
			break
	_advance_if_round_done()


## Simulates a race between AI entrants and returns the finishing order.
func simulate_ai_only_race(race_def: Dictionary) -> Array[int]:
	return ai_race_order(race_def, run_ai_race(ai_race(race_def)))


## The same in three steps, so a server can do the middle one, which takes long, on another thread: everything the race needs...
func ai_race(race_def: Dictionary) -> Dictionary:
	var idx: Array = race_def.entrants
	var specs: Array[CarSpec] = []
	var profiles: Array[AiProfile] = []
	lanes.settle(self, race_def)
	for k in idx.size():
		var e: Dictionary = entrants[idx[k]]
		specs.append(race_spec(idx[k]))
		profiles.append(e.profile if e.profile != null else AiProfile.get_profile("regular"))
	Mishap.before_race(self, idx, specs)
	return {"specs": specs, "profiles": profiles, "seed": race_seed(), "tree": tree_type, "finish_m": finish_m, "delays": race_delays(idx), "dials": race_dials(idx)}


## ...the race itself, which touches nothing else...
static func run_ai_race(r: Dictionary) -> MultiRace:
	return AiDriver.simulate(r.specs, r.profiles, r.seed, r.tree, [], r.finish_m, r.delays, r.dials)


## ...and who came in where, for report().
func ai_race_order(race_def: Dictionary, race: MultiRace) -> Array[int]:
	lanes.note(self, race_def, race)
	var order: Array[int] = []
	for r in race.results():
		order.append(int(race_def.entrants[r.lane]))
	return order


## Seed of the next race (changes after every race run).
func race_seed() -> int:
	return seed * 1000 + _races_run


## Entrant `i`'s car as it runs at this event (tonight's conditions applied, in its lane when it has one).
func race_spec(i: int) -> CarSpec:
	return entrant_spec(i) if conditions == null else conditions.apply(entrant_spec(i), lanes.side_of(i))


## The car of entrant `i`: an online player's snapshot, or the build's spec.
func entrant_spec(i: int) -> CarSpec:
	var e: Dictionary = entrants[i]
	if e.get("spec") != null:
		return e.spec
	return e.build.to_spec()


## Simulates AI-only races until a race with a human is next (returned) or the event ends ({}).
func pending_human_race() -> Dictionary:
	var guard := 0
	while guard < 32:
		guard += 1
		var r := next_race()
		if r.is_empty():
			return {}
		for i in r.entrants:
			if entrants[i].is_human:
				return r
		report(simulate_ai_only_race(r))
	return {}


## Final finishing order by entrant index (winner first); empty until the event is done.
func final_order() -> Array[int]:
	var order: Array[int] = []
	if format == "wide":
		order = _finish_order.duplicate()
	elif is_done():
		order.append(_champion)
		var elim := _finish_order.duplicate()
		elim.reverse()
		order.append_array(elim)
	return order


## True while any human entrant can still race.
func human_alive() -> bool:
	for i in entrants.size():
		if entrants[i].is_human and is_alive(i):
			return true
	return false


## 1-based final place of the first human entrant, or 0 if the event isn't done.
func human_place() -> int:
	if not is_done():
		return 0
	var order := final_order()
	for k in order.size():
		if entrants[order[k]].is_human:
			return k + 1
	return 0


func standings() -> Array[String]:
	var order := final_order()
	var lines: Array[String] = []
	for k in order.size():
		lines.append("%d. %s" % [k + 1, entrants[order[k]].name])
	return lines


func _setup(list: Array, p_seed: int) -> void:
	seed = p_seed
	for e in list:
		entrants.append(e)


func _resolve_byes() -> void:
	for m in _round:
		if m.b < 0:
			m.winner = m.a
	_advance_if_round_done()


func _advance_if_round_done() -> void:
	for m in _round:
		if m.winner < 0:
			return
	if _round.size() == 1:
		_champion = _round[0].winner
		return
	var next: Array[Dictionary] = []
	for i in range(0, _round.size(), 2):
		next.append({"a": _round[i].winner, "b": _round[i + 1].winner, "winner": -1})
	_round = next
	_round_number += 1
	_advance_if_round_done()


func _round_label() -> String:
	if format == "heads_up":
		return "Heads-up" if not no_times else "Grudge race"
	match _round.size():
		1:
			return "Final"
		2:
			return "Semi-final"
		_:
			return "Quarter-final"


## Dials of a race's entrants (empty unless this is a dial-in event).
func race_dials(idx: Array) -> Array:
	if not dial_in:
		return []
	var out := []
	for i in idx:
		out.append(float(dials.get(int(i), 15.0)))
	return out


## Tree start offsets for a race's entrants (empty unless dial-in).
func race_delays(idx: Array) -> Array:
	return [] if not dial_in else RaceRules.dial_delays(race_dials(idx))
