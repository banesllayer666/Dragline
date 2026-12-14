extends GutTest
## Real WebSocket traffic on localhost (headless, no window).

var server: NetServer
var lobby: Lobby
var port := 0
var clients: Array[NetClient] = []
var inbox: Array = []  ## per client: received messages


func before_each():
	lobby = Lobby.new("key")
	server = NetServer.new(lobby)
	port = 47000 + randi() % 2000
	assert_eq(server.listen(port, "127.0.0.1"), OK)
	clients.clear()
	inbox.clear()


func after_each():
	for c in clients:
		c.close()
	_pump(func(): return false, 100)
	server.stop()


func _client() -> NetClient:
	var c := NetClient.new()
	assert_eq(c.connect_to("ws://127.0.0.1:%d" % port), OK)
	clients.append(c)
	inbox.append([])
	return c


func _pump(cond: Callable, max_ms := 3000) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < max_ms:
		server.poll(0.01)
		for i in clients.size():
			inbox[i].append_array(clients[i].poll())
		if cond.call():
			return true
		OS.delay_msec(2)
	return cond.call()


func _got(i: int, t: String) -> Array:
	return inbox[i].filter(func(m): return m.t == t)


func _join(name: String, key := "key") -> NetClient:
	var c := _client()
	assert_true(_pump(func(): return c.is_open()), "connected")
	c.send({"t": "hello", "name": name, "key": key, "version": NetProtocol.VERSION})
	return c


func test_two_clients_hello_and_lobby():
	_join("Ana")
	_join("Bo")
	assert_true(_pump(func(): return not _got(0, "welcome").is_empty() and not _got(1, "welcome").is_empty()))
	assert_true(_pump(func():
		var l := _got(0, "lobby")
		return not l.is_empty() and l[-1].players.size() == 2))
	assert_eq(server.peer_count(), 2)


func test_wrong_key_closed():
	var c := _join("Ana", "nope")
	assert_true(_pump(func(): return c.closed), "server closed the connection")
	assert_eq(_got(0, "error")[0].msg, "Wrong group key", "error arrives before the close")
	assert_true(_pump(func(): return server.peer_count() == 0))


func test_race_and_state_over_sockets():
	var a := _join("Ana")
	var b := _join("Bo")
	assert_true(_pump(func(): return lobby.players.size() == 2))
	a.send({"t": "create_room", "format": "heads_up", "size": 2})
	assert_true(_pump(func(): return not lobby.rooms.is_empty()))
	b.send({"t": "join_room", "room": lobby.rooms.keys()[0]})
	assert_true(_pump(func(): return lobby.rooms.values()[0].members.size() == 2))
	a.send({"t": "start_room"})
	assert_true(_pump(func(): return not _got(0, "race").is_empty() and not _got(1, "race").is_empty()))
	var race: Dictionary = _got(1, "race")[0]
	assert_eq(race.lanes.size(), 2)
	b.send({"t": "state", "race_id": race.race_id, "s": {"f": 1.0, "v": 0.0, "w": 0.0, "sp": false, "n": false, "p": 0}})
	assert_true(_pump(func(): return not _got(0, "state").is_empty()))
	assert_eq(int(_got(0, "state")[0].lane), 1)


func test_client_disconnect_detected():
	_join("Ana")
	var b := _join("Bo")
	assert_true(_pump(func(): return lobby.players.size() == 2))
	b.close()
	assert_true(_pump(func(): return lobby.players.size() == 1))
	assert_true(_pump(func(): return _got(0, "lobby")[-1].players.size() == 1))


func test_garbage_frame_ignored():
	var a := _join("Ana")
	assert_true(_pump(func(): return lobby.players.size() == 1))
	a.send_text("this is not json")
	a.send({"t": "create_room", "format": "wide", "size": 3})
	assert_true(_pump(func(): return not lobby.rooms.is_empty()), "still served after garbage")
