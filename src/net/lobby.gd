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
## Seeds the events' races.
var rng := RandomNumberGenerator.new()

var _next_room := 1


func _init(p_group_key: String) -> void:
	group_key = p_group_key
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
			_start_room(peer)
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
			"members": r.members.duplicate(), "started": r.started})
	for p in players:
		send(p, {"t": "lobby", "players": plist, "rooms": rlist})


func _refuse(peer: int, why: String) -> void:
	send(peer, {"t": "error", "msg": why})
	kick.append(peer)


func _hello(peer: int, msg: Dictionary) -> void:
	if not (msg.get("key") is String) or msg.key != group_key:
		_refuse(peer, "Wrong group key")
		return
	if not (msg.get("version") is String) or msg.version != NetProtocol.VERSION:
		_refuse(peer, "Version mismatch: server %s, you %s" % [NetProtocol.VERSION, str(msg.get("version"))])
		return
	var name := str(msg.get("name", "")).strip_edges() if msg.get("name") is String else ""
	if name.length() < 1 or name.length() > MAX_NAME:
		_refuse(peer, "Name must be 1-%d characters" % MAX_NAME)
		return
	for p in players.values():
		if p.name.to_lower() == name.to_lower():
			_refuse(peer, "Name taken")
			return
	if players.size() >= MAX_PLAYERS:
		_refuse(peer, "Server full")
		return
	players[peer] = {"name": name, "room": 0, "car": null, "look": Livery.new().to_dict()}
	send(peer, {"t": "welcome", "id": peer})
	broadcast_lobby()


func _set_car(peer: int, msg: Dictionary) -> void:
	var spec := NetProtocol.spec_from_dict(msg.get("car"))
	if spec == null:
		send(peer, {"t": "error", "msg": "Car data not valid"})
		return
	players[peer].car = spec
	players[peer].look = Livery.from_dict(msg.get("look")).to_dict()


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
		rooms.erase(room.id)


func _start_room(peer: int) -> void:
	var room := room_of(peer)
	if room == null:
		return
	if room.host != peer:
		send(peer, {"t": "error", "msg": "Only the host can start"})
		return
	if room.started:
		return
	room.start()
	broadcast_lobby()
