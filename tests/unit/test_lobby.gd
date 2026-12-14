extends GutTest

var lobby: Lobby


func before_each():
	lobby = Lobby.new("secret")


func _hello(peer: int, name: String, key := "secret", version := NetProtocol.VERSION) -> void:
	lobby.handle(peer, {"t": "hello", "name": name, "key": key, "version": version})


func _sent_to(peer: int, t: String) -> Array:
	var out := []
	for o in lobby.outbox:
		if o.to == peer and o.msg.t == t:
			out.append(o.msg)
	return out


func _last_lobby(peer: int) -> Dictionary:
	var l := _sent_to(peer, "lobby")
	return l[-1] if not l.is_empty() else {}


func test_hello_welcomes_and_broadcasts():
	_hello(1, "Ana")
	_hello(2, "Bo")
	assert_eq(_sent_to(1, "welcome")[0].id, 1)
	assert_eq(_sent_to(2, "welcome")[0].id, 2)
	var l := _last_lobby(1)
	assert_eq(l.players.size(), 2)
	assert_eq(l.players[1].name, "Bo")
	assert_eq(l.players[0].room, 0)
	assert_eq(lobby.kick, [] as Array[int])


func test_wrong_key_kicked():
	_hello(1, "Ana", "nope")
	assert_eq(_sent_to(1, "error")[0].msg, "Wrong group key")
	assert_eq(lobby.kick, [1] as Array[int])
	assert_false(lobby.players.has(1))


func test_version_mismatch_kicked():
	_hello(1, "Ana", "secret", "rg-0.1")
	assert_eq(_sent_to(1, "error")[0].msg, "Version mismatch: server %s, you rg-0.1" % NetProtocol.VERSION)
	assert_eq(lobby.kick, [1] as Array[int])


func test_duplicate_or_bad_name_kicked():
	_hello(1, "Ana")
	_hello(2, "  ana ")
	_hello(3, "   ")
	_hello(4, "A name that is far too long")
	assert_eq(lobby.kick, [2, 3, 4] as Array[int])
	assert_eq(_sent_to(2, "error")[0].msg, "Name taken")
	assert_eq(_sent_to(3, "error")[0].msg, "Name must be 1-16 characters")


func test_server_full():
	for i in Lobby.MAX_PLAYERS:
		_hello(i + 1, "P%d" % i)
	_hello(100, "Late")
	assert_eq(_sent_to(100, "error")[0].msg, "Server full")
	assert_eq(lobby.kick, [100] as Array[int])


func test_messages_before_hello_ignored():
	lobby.handle(1, {"t": "create_room", "format": "wide", "size": 8})
	assert_eq(lobby.outbox.size(), 0)
	assert_true(lobby.rooms.is_empty())


func test_create_join_leave():
	_hello(1, "Ana")
	_hello(2, "Bo")
	lobby.handle(1, {"t": "create_room", "format": "bracket", "size": 4})
	var l := _last_lobby(2)
	assert_eq(l.rooms.size(), 1)
	var room: Dictionary = l.rooms[0]
	assert_eq(room.host, 1)
	assert_eq(room.format, "bracket")
	assert_eq(room.size, 4)
	assert_eq(room.members, [1])
	lobby.handle(2, {"t": "join_room", "room": room.id})
	assert_eq(_last_lobby(1).rooms[0].members, [1, 2])
	assert_eq(_last_lobby(1).players[1].room, room.id)
	lobby.handle(2, {"t": "leave_room"})
	assert_eq(_last_lobby(1).rooms[0].members, [1])
	assert_eq(_last_lobby(1).players[1].room, 0)


func test_heads_up_forced_to_two_and_size_clamped():
	_hello(1, "Ana")
	lobby.handle(1, {"t": "create_room", "format": "heads_up", "size": 8})
	assert_eq(_last_lobby(1).rooms[0].size, 2)
	lobby.handle(1, {"t": "create_room", "format": "wide", "size": 99})
	assert_eq(_last_lobby(1).rooms.size(), 1, "creating a room leaves the old one (removed when empty)")
	assert_eq(_last_lobby(1).rooms[0].size, 8)
	lobby.handle(1, {"t": "create_room", "format": "wide", "size": 1})
	assert_eq(_last_lobby(1).rooms[0].size, 2)
	lobby.handle(1, {"t": "create_room", "format": "drift", "size": 4})
	assert_eq(_sent_to(1, "error")[-1].msg, "Unknown format")


func test_host_passes_on_and_empty_room_removed():
	_hello(1, "Ana")
	_hello(2, "Bo")
	lobby.handle(1, {"t": "create_room", "format": "wide", "size": 8})
	var id: int = _last_lobby(1).rooms[0].id
	lobby.handle(2, {"t": "join_room", "room": id})
	lobby.peer_left(1)
	var l := _last_lobby(2)
	assert_eq(l.players.size(), 1)
	assert_eq(l.rooms[0].host, 2)
	lobby.handle(2, {"t": "leave_room"})
	assert_eq(_last_lobby(2).rooms.size(), 0)


func test_join_full_or_started_refused():
	_hello(1, "Ana")
	_hello(2, "Bo")
	_hello(3, "Cy")
	lobby.handle(1, {"t": "create_room", "format": "heads_up", "size": 2})
	var id: int = _last_lobby(1).rooms[0].id
	lobby.handle(2, {"t": "join_room", "room": id})
	lobby.handle(3, {"t": "join_room", "room": id})
	assert_eq(_sent_to(3, "error")[-1].msg, "Room is full")
	lobby.handle(3, {"t": "join_room", "room": 999})
	assert_eq(_sent_to(3, "error")[-1].msg, "No such room")
	lobby.handle(3, {"t": "create_room", "format": "wide", "size": 8})
	var id3: int = _last_lobby(3).rooms[1].id
	lobby.handle(3, {"t": "start_room"})
	lobby.handle(2, {"t": "join_room", "room": id3})
	assert_eq(_sent_to(2, "error")[-1].msg, "Race in progress")


func test_only_host_starts():
	_hello(1, "Ana")
	_hello(2, "Bo")
	lobby.handle(1, {"t": "create_room", "format": "wide", "size": 4})
	lobby.handle(2, {"t": "join_room", "room": _last_lobby(1).rooms[0].id})
	lobby.handle(2, {"t": "start_room"})
	assert_eq(_sent_to(2, "error")[-1].msg, "Only the host can start")
	assert_false(_last_lobby(1).rooms[0].started)


func test_set_car_stored_and_bad_car_refused():
	_hello(1, "Ana")
	var spec: CarSpec = load("res://data/cars/vortek_stinger_gt.tres")
	lobby.handle(1, {"t": "set_car", "car": NetProtocol.spec_to_dict(spec)})
	assert_not_null(lobby.players[1].car)
	lobby.handle(1, {"t": "set_car", "car": {"mass_kg": 1}})
	assert_eq(_sent_to(1, "error")[-1].msg, "Car data not valid")
	assert_not_null(lobby.players[1].car, "keeps the last good car")


func test_garbage_ignored():
	_hello(1, "Ana")
	var before := lobby.outbox.size()
	for m in [{"t": "fly"}, {"t": "join_room", "room": "x"}, {"t": "create_room", "format": 3, "size": "big"},
			{"t": "staged", "race_id": "x"}, {"t": "result"}, {"t": "state", "s": 5}, {"t": "next"},
			{"t": "leave_room"}, {"t": "hello", "name": "Again", "key": "secret", "version": NetProtocol.VERSION}]:
		lobby.handle(1, m)
	assert_eq(lobby.outbox.size(), before)
	assert_eq(lobby.kick, [] as Array[int])
