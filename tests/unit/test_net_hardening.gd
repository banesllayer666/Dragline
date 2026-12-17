extends GutTest
## What a broken or ill-meaning program can send to the friends server (security review of 2026-12-16).


func _spec() -> Dictionary:
	return NetProtocol.spec_to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")).to_spec())


func _over_the_wire(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


func test_every_real_car_is_within_the_limits():
	for m in CarCatalog.all():
		for wild in [false, true]:
			var b := CarBuild.stock(m)
			if wild:
				for p in PartCatalog.all():
					b.install(p, "apex")
				b.km = 300000
			assert_not_null(NetProtocol.spec_from_dict(_over_the_wire(NetProtocol.spec_to_dict(b.to_spec()))), "%s %s" % [m.id, wild])
	for p in AiProfile.all():
		assert_not_null(NetProtocol.spec_from_dict(_over_the_wire(NetProtocol.spec_to_dict(p.build().to_spec()))), p.id)


func test_impossible_cars_are_refused_at_once():
	for bad in [["rev_limiter_rpm", 1.0e18], ["idle_rpm", -1.0e18], ["mass_kg", 0.001], ["nos_hp", 1.0e9], ["tyre_grip", 1.0e6], ["gear_ratios", range(1, 500)], ["nos_hp_by_gear", [1.0e12]]]:
		var d := _spec()
		d[bad[0]] = bad[1]
		assert_null(NetProtocol.spec_from_dict(d), bad[0])
	var long := _spec()
	long.torque_curve = range(5000).map(func(i): return [i, 100])
	assert_null(NetProtocol.spec_from_dict(long))
	var s := CarBuild.stock(CarCatalog.get_model("kanzai_shiro")).to_spec()
	s.rev_limiter_rpm = 1.0e18
	var t := Time.get_ticks_msec()
	CarBuild.peak_hp(s)
	assert_lt(Time.get_ticks_msec() - t, 500, "and counting the power always ends")


func test_long_names_and_extras_are_not_kept():
	var d := _spec()
	d.display_name = "x".repeat(50000)
	assert_eq(NetProtocol.spec_from_dict(d).display_name.length(), 40)
	var g := {"name": "Ana", "et": 12.0, "rt": 0.1, "mph": 110.0, "start": 0.1, "front0": 0.0, "look": {}, "car": d,
		"d": range(20).map(func(i): return float(i)), "v": range(20).map(func(i): return float(i))}
	d["junk"] = "y".repeat(50000)
	var clean := Ghost.clean(_over_the_wire(g))
	assert_false(clean.is_empty())
	assert_false(clean.car.has("junk"))
	assert_lt(JSON.stringify(clean).length(), 20000)


func test_a_state_is_passed_on_bare():
	var s := {"f": 10.0, "v": 20.0, "w": 21.0, "sp": false, "n": true, "p": 2}
	assert_eq(NetProtocol.clean_state(s.merged({"junk": "z".repeat(9999)})), s)
	for bad in [["f", 1.0e300], ["v", 1.0e9], ["p", NAN], ["sp", 1]]:
		assert_eq(NetProtocol.clean_state(s.merged({bad[0]: bad[1]}, true)), {}, bad[0])


func test_names_show_everything_they_hold():
	var lobby := Lobby.new("key")
	var n := 0
	for name in ["Ana\nBo", "Ana\u200b", "\u202eanA", "Ana\u00a0"]:
		n += 1
		lobby.handle(n, {"t": "hello", "key": "key", "version": NetProtocol.VERSION, "name": name})
		assert_false(lobby.players.has(n), name.c_escape())
	lobby.handle(9, {"t": "hello", "key": "key", "version": NetProtocol.VERSION, "name": "João-Žan_2"})
	assert_true(lobby.players.has(9))


func test_floods_are_stopped():
	var s := NetServer.new(Lobby.new("key"))
	var said := {}
	for i in 40:
		var a := s.spend(1, 100) and s.may(1, {"t": "create_room"})
		said[a] = said.get(a, 0) + 1
	assert_eq([said.get(true), said.get(false)], [12, 28], "rooms by the thousand")
	for i in 400:
		said = {"last": s.spend(1, 100)}
	assert_false(said.last)
	# Racing never comes near it: 25 messages a second for a minute.
	for sec in 60:
		for i in 25:
			assert_true(s.spend(2, 200) and s.may(2, {"t": "state"}))
		s._refill(1.0)


func test_connections_are_counted():
	var s := NetServer.new(Lobby.new("key"))
	for i in NetServer.MAX_PER_ADDRESS:
		assert_true(s.may_connect("10.0.0.5"))
		s._address[i] = "10.0.0.5"
	assert_false(s.may_connect("10.0.0.5"))
	assert_true(s.may_connect("10.0.0.6"))
	assert_true(s.may_connect("127.0.0.1"))
	for i in NetServer.MAX_PEERS:
		s._peers[i] = null
	assert_false(s.may_connect("10.0.0.6"))
	s._peers.clear()


func test_who_never_says_hello_is_dropped():
	var s := NetServer.new(Lobby.new("key"))
	var port := 17977
	if s.listen(port, "127.0.0.1") != OK:
		pass_test("port in use")
		return
	var ws := WebSocketPeer.new()
	ws.connect_to_url("ws://127.0.0.1:%d" % port)
	for i in 200:
		s.poll(0.01)
		ws.poll()
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			break
		await wait_process_frames(1)
	assert_eq(s.peer_count(), 1)
	for id in s._opened_ms:
		s._opened_ms[id] -= int(NetServer.HELLO_TIMEOUT_S * 1000.0) + 1
	for i in 200:
		s.poll(0.01)
		ws.poll()
		if s.peer_count() == 0:
			break
		await wait_process_frames(1)
	assert_eq(s.peer_count(), 0)
	s.stop()


func _pink(lb: Loopback) -> void:
	for p in [[1, "Ana"], [2, "Bo"]]:
		lb.join(p[0], p[1])
	lb.send(1, {"t": "create_room", "format": "heads_up", "size": 2, "stake": {"type": "pink"}})
	lb.send(2, {"t": "join_room", "room": lb.room().id})


func _car(id: String) -> Dictionary:
	return CarSave.to_dict(CarBuild.stock(CarCatalog.get_model(id)), Livery.new())


func test_the_staked_car_cannot_be_swapped_behind_your_back():
	var lb := Loopback.new(3)
	_pink(lb)
	lb.send(1, {"t": "accept_stake", "car": _car("kanzai_oni")})
	lb.send(2, {"t": "accept_stake", "car": _car("kanzai_shiro")})
	lb.send(1, {"t": "accept_stake", "car": _car("delorme_puce")})
	lb.send(1, {"t": "start_room"})
	assert_false(lb.room().started, "Bo agreed to another car")
	lb.send(2, {"t": "accept_stake", "car": _car("kanzai_shiro")})
	lb.send(1, {"t": "start_room"})
	assert_true(lb.room().started)


func test_who_accepts_blind_is_asked_again():
	var lb := Loopback.new(3)
	_pink(lb)
	lb.send(2, {"t": "accept_stake", "car": _car("kanzai_shiro")})
	lb.send(1, {"t": "accept_stake", "car": _car("delorme_puce")})
	lb.send(1, {"t": "start_room"})
	assert_false(lb.room().started, "Bo hasn't seen the Puce")


func test_a_time_cannot_be_reported_before_it_is_driven():
	var lobby := Lobby.new("key")
	lobby.threaded = true
	var r := NetRoom.new(lobby, 1, 1, "wide", 2)
	r._tree_at = 10.0
	r._clock = 12.0
	var res := {"rt": 0.1, "et": 9.0, "mph": 150.0, "dnf": false, "red_light": false}
	assert_false(r._had_time(res))
	r._clock = 19.0
	assert_true(r._had_time(res))


func test_results_of_stakes_are_kept_for_the_loser():
	var h := Hall.new()
	var now := int(Time.get_unix_time_from_system())
	h.stakes["%d-1" % now] = {"winner": "Ana", "car": {}}
	for i in Hall.KEEP_STAKES + 50:
		h.open_stake("%d-%d" % [now, i + 10], {"type": "bet"})
		h.void_stake("%d-%d" % [now, i + 10])
	assert_lte(h.stakes.size(), Hall.KEEP_STAKES)
	assert_eq(h.stake_result("%d-1" % now).get("winner"), "Ana")


func test_hosting_needs_a_real_key():
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	g.friends_host(17978, "Ana", "")
	assert_false(Net.is_hosting())
	assert_string_contains(Net.last_error, "group key")
	Net.last_error = ""
