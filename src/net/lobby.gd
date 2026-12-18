class_name Lobby
extends RefCounted
## The friends server's logic, without sockets: players join with a name and the group key, make
## and join rooms; rooms run the races (NetRoom). Messages to send pile up in `outbox`
## ({"to": peer, "msg": {...}}); peers to disconnect (after their messages are sent) in `kick`.

const MAX_PLAYERS := 32
const MAX_NAME := 16
const FORMATS: PackedStringArray = ["heads_up", "bracket", "wide"]

var group_key := ""
var outbox: Array[Dictionary] = []
var kick: Array[int] = []
## peer -> {"name": String, "room": int (0 = none), "car": CarSpec or null}
var players := {}
## room id -> NetRoom
var rooms := {}
## Best runs of everyone who ever raced here.
var hall: Hall
## Real servers check posted runs on another thread, so a race here never stutters.
var threaded := false
## Runs simulated to see if they can be true (tests count them).
var checks := 0
## peer -> {"task", "ok": [bool], "name", "run", "day" (-1 = for the ladder)} while a run is being checked.
var _checking := {}
## Seeds the events' races.
var rng := RandomNumberGenerator.new()

var _next_room := 1

## A race with computer drivers is work for the server: so often one player may start one.
const START_EVERY_S := 10.0
const TOO_SOON := "Wait a few seconds before you start the next race"
## After the server stood still, players may drop out for this long without it being their doing.
const SHAKY_S := 10.0
var _clock_s := 0.0
var _started := {}  ## name in lower case -> when they last started such a race
var _shaky_until := -1.0
var _jobs: Array[Dictionary] = []  ## {"task", "out": [result], "done": Callable}


func _init(p_group_key: String, p_hall: Hall = null) -> void:
	group_key = p_group_key
	hall = p_hall if p_hall != null else Hall.new()
	rng.randomize()


func send(peer: int, msg: Dictionary) -> void:
	outbox.append({"to": peer, "msg": msg})


func handle(peer: int, msg: Dictionary) -> void:
	var t = msg.get("t")
	if not players.has(peer):
		if t == "hello":
			_hello(peer, msg)
		return
	match t:
		"set_car":
			_set_car(peer, msg)
		"create_room":
			_create_room(peer, msg)
		"join_room":
			if msg.get("room") is float or msg.get("room") is int:
				_join_room(peer, int(msg.room))
		"leave_room":
			if players[peer].room != 0:
				_leave_room(peer)
				broadcast_lobby()
		"start_room":
			_start_room(peer, msg)
		"accept_stake":
			_accept_stake(peer, msg)
		"stake_held":
			var r2 := room_of(peer)
			if r2 != null:
				r2.on_held(peer, msg)
		"stake_status":
			var r := hall.stake_result(str(msg.get("id")))
			if not r.is_empty():
				send(peer, r)
		"stake_settled":
			hall.heard(str(msg.get("id")), players[peer].name)
		"post_run":
			_post_run(peer, msg)
		"get_ghost":
			var g: Dictionary = hall.run_of(str(msg.get("name")), str(msg.get("class")))
			send(peer, {"t": "ghost", "run": g} if not g.is_empty() else {"t": "error", "msg": "That run isn't on the ladder"})
		"get_day":
			_get_day(peer, msg)
		"post_day":
			_post_day(peer, msg)
		"get_day_ghost":
			_get_day_ghost(peer, msg)
		"staged", "state", "result", "next":
			var room := room_of(peer)
			if room != null:
				room.handle(peer, msg)


func peer_left(peer: int) -> void:
	if not players.has(peer):
		return
	if players[peer].room != 0:
		_leave_room(peer)
	players.erase(peer)
	broadcast_lobby()


func tick(dt: float) -> void:
	_clock_s += dt
	_collect_checks()
	_collect_jobs()
	hall.tick(dt)
	for room in rooms.values():
		room.tick(dt)


func room_of(peer: int) -> NetRoom:
	if not players.has(peer):
		return null
	return rooms.get(players[peer].room)


func broadcast_lobby() -> void:
	var plist := []
	for p in players:
		plist.append({"id": p, "name": players[p].name, "room": players[p].room})
	var rlist := []
	for id in rooms:
		var r: NetRoom = rooms[id]
		rlist.append({"id": id, "host": r.host, "format": r.format, "size": r.size,
			"members": r.members.duplicate(), "started": r.started, "stake": r.stake, "offers": r.offers_shown(), "breakdowns": r.breakdowns})
	for p in players:
		send(p, {"t": "lobby", "players": plist, "rooms": rlist})


func _refuse(peer: int, why: String) -> void:
	send(peer, {"t": "error", "msg": why})
	kick.append(peer)


func _hello(peer: int, msg: Dictionary) -> void:
	if not (msg.get("key") is String) or msg.key != group_key:
		_refuse(peer, "Wrong group key")
		return
	if not (msg.get("version") is String) or msg.version != NetProtocol.version():
		_refuse(peer, "Version mismatch: server %s, you %s" % [NetProtocol.version(), str(msg.get("version")).left(40)])
		return
	var name := str(msg.get("name", "")).strip_edges() if msg.get("name") is String else ""
	if name.length() < 1 or name.length() > MAX_NAME:
		_refuse(peer, "Name must be 1-%d characters" % MAX_NAME)
		return
	for i in name.length():  # nothing invisible: two names that look the same must be the same
		var c := name.unicode_at(i)
		if c < 32 or (c >= 127 and c < 161) or c == 173 or c > 591:
			_refuse(peer, "Use letters, numbers and simple signs in your name")
			return
	for p in players.values():
		if p.name.to_lower() == name.to_lower():
			_refuse(peer, "Name taken")
			return
	if players.size() >= MAX_PLAYERS:
		_refuse(peer, "Server full")
		return
	players[peer] = {"name": name, "room": 0, "car": null, "look": Livery.new().to_dict(), "fit": ["", ""]}
	send(peer, {"t": "welcome", "id": peer, "server": hall.server_id})
	send(peer, {"t": "ladder", "classes": hall.ladder()})
	for id in hall.unheard(name):  # missed while away, or given up
		send(peer, hall.stake_result(id))
	broadcast_lobby()


func _set_car(peer: int, msg: Dictionary) -> void:
	var spec := NetProtocol.spec_from_dict(msg.get("car"))
	if spec == null:
		send(peer, {"t": "error", "msg": "Car data not valid"})
		return
	var room := room_of(peer)
	var old: CarSpec = players[peer].car
	if room != null and not room.started and room.offers.has(peer) \
			and (old == null or NetProtocol.spec_to_dict(old) != NetProtocol.spec_to_dict(spec)):
		room.offers.erase(peer)  # another car: the deal has to be agreed again
		broadcast_lobby()
	spec.mishap = 0.0  # the room rolls that, for everybody alike
	players[peer].car = spec
	players[peer].risk = Mishap.clean_risk(msg.get("risk"))
	players[peer].look = Livery.from_dict(msg.get("look")).to_dict()
	players[peer].fit = WheelArt.clean_fit(msg.get("fit"))  # the tyres and wheels it shows on, as paint and stickers


## A player's run for the ladder, checked only if it would be their best.
func _post_run(peer: int, msg: Dictionary) -> void:
	var g := Ghost.clean(msg.get("run"))
	if g.is_empty() or _checking.has(peer) or not hall.is_better(players[peer].name, g):
		return
	checks += 1
	if not threaded:
		if Hall.is_plausible(g):
			_enter(players[peer].name, g)
		return
	_check_later(peer, g, -1, Hall.is_plausible.bind(g))


func _check_later(peer: int, g: Dictionary, day: int, check: Callable) -> void:
	var ok := [false]
	_checking[peer] = {"ok": ok, "name": players[peer].name, "run": g, "day": day,
		"task": WorkerThreadPool.add_task(func(): ok[0] = check.call())}


func _collect_checks() -> void:
	for peer in _checking.keys():
		var c: Dictionary = _checking[peer]
		if WorkerThreadPool.is_task_completed(c.task):
			WorkerThreadPool.wait_for_task_completion(c.task)
			_checking.erase(peer)
			if c.ok[0] and c.day >= 0:
				_enter_day(c.day, c.name, c.run)
			elif c.ok[0]:
				_enter(c.name, c.run)


## Into the ladder; everyone hears when it moves.
func _enter(player: String, g: Dictionary) -> void:
	if hall.submit(player, g):
		for p in players:
			send(p, {"t": "ladder", "classes": hall.ladder()})


# --- today's run ------------------------------------------------------------------

## The date a message is about, or -1.
static func _day_of(msg: Dictionary) -> int:
	var day = msg.get("day")
	return int(day) if NetProtocol.is_number(day) and float(day) == floorf(float(day)) and TodaysRun.is_open(int(day)) else -1


## The board of a date; whoever asked for it hears when it changes.
func _get_day(peer: int, msg: Dictionary) -> void:
	var day := _day_of(msg)
	if day < 0:
		return
	players[peer]["day"] = day
	send(peer, hall.days.message(day, players[peer].name))


## A player's run of the day: with the car of the day, and only if it would be their best.
func _post_day(peer: int, msg: Dictionary) -> void:
	var day := _day_of(msg)
	var g := Ghost.clean(msg.get("run"))
	if day < 0 or g.is_empty() or _checking.has(peer) or not hall.days.is_better(day, players[peer].name, float(g.et)):
		return
	checks += 1
	if not threaded:
		if TodaysRun.problem(g, day) == "":
			_enter_day(day, players[peer].name, g)
		return
	TodaysRun.spec(day)  # worked out here, so the other thread only reads it
	_check_later(peer, g, day, func(): return TodaysRun.problem(g, day) == "")


func _enter_day(day: int, player: String, g: Dictionary) -> void:
	if hall.days.submit(day, player, g):
		for p in players:
			if players[p].get("day", -1) == day:
				send(p, hall.days.message(day, players[p].name))


## The ghost just ahead of a time; an empty one when nobody is.
func _get_day_ghost(peer: int, msg: Dictionary) -> void:
	var day := _day_of(msg)
	if day < 0 or not NetProtocol.is_number(msg.get("et")):
		return
	var g := hall.days.ahead(day, players[peer].name, float(msg.et))
	g = g.duplicate()
	g.erase("n")
	send(peer, {"t": "day_ghost", "day": day, "run": g})
## Runs `job` on another thread (a real server) and gives what it returns to `done`, on this one. `job` may touch nothing that is used here.
func work(job: Callable, done: Callable) -> void:
	if not threaded:
		done.call(job.call())
		return
	var out := [null]
	_jobs.append({"out": out, "done": done, "task": WorkerThreadPool.add_task(func(): out[0] = job.call())})


func _collect_jobs() -> void:
	for j in _jobs.duplicate():
		if WorkerThreadPool.is_task_completed(j.task):
			WorkerThreadPool.wait_for_task_completion(j.task)
			_jobs.erase(j)
			j.done.call(j.out[0])


## The server stood still for a while: who drops out now was probably cut off by it.
func stalled() -> void:
	_shaky_until = _clock_s + SHAKY_S


func is_shaky() -> bool:
	return _clock_s <= _shaky_until


## Before the server goes away.
func stop() -> void:
	for j in _jobs:
		WorkerThreadPool.wait_for_task_completion(j.task)
	_jobs.clear()
	hall.flush()
	for c in _checking.values():
		WorkerThreadPool.wait_for_task_completion(c.task)
	_checking.clear()


func _create_room(peer: int, msg: Dictionary) -> void:
	var format = msg.get("format")
	var size = msg.get("size")
	if not (format is String) or not (size is float or size is int):
		return
	if not FORMATS.has(format):
		send(peer, {"t": "error", "msg": "Unknown format"})
		return
	if players[peer].room != 0:
		_leave_room(peer)
	var room := NetRoom.new(self, _next_room, peer, format, 2 if format == "heads_up" else clampi(int(size), 2, RaceEvent.MAX_ENTRANTS))
	if format == "heads_up":
		room.stake = Career.clean_stake(msg.get("stake"))
	if NetProtocol.is_number(msg.get("breakdowns")):
		room.breakdowns = clampi(int(msg.breakdowns), 0, 2)
	rooms[room.id] = room
	_next_room += 1
	players[peer].room = room.id
	broadcast_lobby()


func _join_room(peer: int, id: int) -> void:
	var room: NetRoom = rooms.get(id)
	if room == null:
		send(peer, {"t": "error", "msg": "No such room"})
		return
	if room.members.has(peer):
		return
	if room.started:
		send(peer, {"t": "error", "msg": "Race in progress"})
		return
	if room.members.size() >= room.size:
		send(peer, {"t": "error", "msg": "Room is full"})
		return
	if players[peer].room != 0:
		_leave_room(peer)
	room.members.append(peer)
	players[peer].room = id
	broadcast_lobby()


func _leave_room(peer: int) -> void:
	var room := room_of(peer)
	players[peer].room = 0
	if room == null:
		return
	room.remove_member(peer)
	if room.members.is_empty():
		hall.void_stake(room.stake_id)  # nobody left to finish it
		rooms.erase(room.id)


func _start_room(peer: int, msg := {}) -> void:
	var room := room_of(peer)
	if room == null:
		return
	if room.host != peer:
		send(peer, {"t": "error", "msg": "Only the host can start"})
		return
	if room.started:
		return
	if not room.stake.is_empty():
		if room.members.size() != 2 or not room.offers.has_all(room.members):
			send(peer, {"t": "error", "msg": "Both of you must accept the stake first"})
			return
		room.seen[peer] = _seen_of(msg)
		for m in room.members:
			if not room.has_seen(m):
				send(peer, {"t": "error", "msg": "Their car has changed: look again, then press Start" if m == peer else "%s has to look at your car and accept again" % players[m].name})
				return
		var no := hall.why_no_stake(room.members.map(func(m): return players[m].name))
		if no != "":
			send(peer, {"t": "error", "msg": no})
			return
	if threaded and room.members.size() < room.size:
		var who: String = players[peer].name.to_lower()
		if _clock_s - float(_started.get(who, -INF)) < START_EVERY_S:
			send(peer, {"t": "error", "msg": TOO_SOON})
			return
		for n in _started.keys():
			if _clock_s - _started[n] >= START_EVERY_S:
				_started.erase(n)
		_started[who] = _clock_s
	room.start()
	broadcast_lobby()


## What a player says they were looking at when they agreed: only what is compared (NetRoom.has_seen).
static func _seen_of(msg: Dictionary) -> Dictionary:
	var s = msg.get("seen")
	if not (s is Dictionary) or not (s.get("model") is String) or not (s.get("class") is String):
		return {}
	return {"model": s.model.left(40), "value": s.get("value"), "class": s["class"].left(40)} if NetProtocol.is_number(s.get("value")) else {}


## A member agrees to the room's stake with the car they bring.
func _accept_stake(peer: int, msg: Dictionary) -> void:
	var room := room_of(peer)
	if room == null or room.started or room.stake.is_empty():
		return
	var car := Career.clean_car(msg.get("car"))
	if car.is_empty():
		send(peer, {"t": "error", "msg": "Car data not valid"})
		return
	room.offer(peer, CarSave.for_stake(car))
	room.seen[peer] = _seen_of(msg)
	broadcast_lobby()
