extends GutTest

var lb: Loopback


func before_each():
	lb = Loopback.new(3)


func _room_id() -> int:
	return lb.room().id


func _setup(names: Array, format: String, size: int) -> void:
	for i in names.size():
		lb.join(i + 1, names[i])
	lb.send(1, {"t": "create_room", "format": format, "size": size})
	for i in range(1, names.size()):
		lb.send(i + 1, {"t": "join_room", "room": _room_id()})
	lb.send(1, {"t": "start_room"})


func _row_for(results: Dictionary, name: String) -> Dictionary:
	for r in results.rows:
		if r.name == name:
			return r
	return {}


func _champ_spec() -> CarSpec:
	return AiProfile.get_profile("pro").build().to_spec()


func test_two_friends_heads_up():
	lb.join(1, "Ana", _champ_spec())
	lb.join(2, "Bo")
	lb.send(1, {"t": "create_room", "format": "heads_up", "size": 2})
	lb.send(2, {"t": "join_room", "room": _room_id()})
	lb.send(1, {"t": "start_room"})
	assert_true(lb.run_until(func(): return lb.is_done(1) and lb.is_done(2), 60.0))
	var res := lb.last_results(1)
	assert_eq(res.rows.size(), 2)
	assert_eq(res.rows[0].name, "Ana", "the quicker car wins")
	assert_eq(res.champion, "Ana")
	assert_eq(lb.clients[1].races, 1)
	assert_false(lb.room().started, "room is open again after the event")


func test_lobby_shows_room_started_then_open():
	_setup(["Ana"], "heads_up", 2)
	var started := false
	for m in lb.lobby.outbox:
		if m.msg.t == "lobby" and not m.msg.rooms.is_empty() and m.msg.rooms[0].started:
			started = true
	assert_true(started)
	assert_true(lb.run_until(func(): return lb.is_done(1), 60.0))
	lb.tick()
	var last_lobby: Dictionary = {}
	for m in lb.clients[1].inbox:
		if m.t == "lobby":
			last_lobby = m
	assert_false(last_lobby.rooms[0].started)


func test_race_message_lanes():
	_setup(["Ana", "Bo"], "wide", 4)
	lb.tick()
	var race_msgs: Array = lb.clients[2].inbox.filter(func(m): return m.t == "race")
	assert_eq(race_msgs.size(), 1)
	var lanes: Array = race_msgs[0].lanes
	assert_eq(lanes.size(), 4)
	assert_eq(lanes[0].name, "Ana")
	assert_eq(int(lanes[0].peer), 1)
	assert_eq(int(lanes[2].peer), 0)
	assert_ne(lanes[2].profile, "")
	assert_not_null(NetProtocol.spec_from_dict(lanes[1].car), "stock car when none was sent")


func test_one_friend_vs_ai_fill_bracket():
	_setup(["Ana"], "bracket", 4)
	assert_true(lb.run_until(func(): return lb.is_done(1), 240.0))
	var room := lb.room()
	assert_eq(room.event.entrants.size(), 4)
	assert_true(room.event.is_done())
	assert_eq(lb.last_results(1).standings.size(), 4)


func test_three_friends_wide():
	_setup(["Ana", "Bo", "Cy"], "wide", 8)
	assert_true(lb.run_until(func(): return lb.is_done(1) and lb.is_done(2) and lb.is_done(3), 60.0))
	var res := lb.last_results(2)
	assert_eq(res.rows.size(), 8)
	assert_eq(res.standings.size(), 8)
	assert_eq(lb.clients[3].races, 1)


func test_state_relayed_to_other_players():
	_setup(["Ana", "Bo"], "heads_up", 2)
	assert_true(lb.run_until(func():
		var r = lb.clients[2].race
		return r != null and r.lanes[0].front_m > 50.0, 30.0), "Bo sees Ana's car move")
	assert_true(lb.clients[2].race.lanes[0] is RemoteRun)


func test_afk_racer_tree_still_starts():
	lb.join(1, "Ana")
	lb.join(2, "Bo")
	lb.clients[2].bot.stage = false
	lb.send(1, {"t": "create_room", "format": "heads_up", "size": 2})
	lb.send(2, {"t": "join_room", "room": _room_id()})
	lb.send(1, {"t": "start_room"})
	assert_true(lb.run_until(func(): return lb.is_done(1), 40.0))
	var res := lb.last_results(1)
	assert_eq(res.rows[0].name, "Ana")
	assert_eq(_row_for(res, "Bo").text, "Didn't stage")


func test_nobody_stages_tree_after_stage_timeout():
	_setup(["Ana", "Bo"], "heads_up", 2)
	lb.clients[1].bot.stage = false
	lb.clients[2].bot.stage = false
	assert_false(lb.run_until(func(): return lb.is_done(1), NetRoom.STAGE_TIMEOUT_S - 1.0))
	assert_true(lb.run_until(func(): return lb.is_done(1), 5.0))
	assert_eq(_row_for(lb.last_results(1), "Ana").text, "Didn't stage")


func test_disconnect_mid_race_loses():
	_setup(["Ana", "Bo"], "heads_up", 2)
	assert_true(lb.run_until(func(): return lb.clients[1].race != null and lb.clients[1].race.tree != null, 30.0))
	lb.drop(2)
	assert_true(lb.run_until(func(): return lb.is_done(1), 40.0))
	var res := lb.last_results(1)
	assert_eq(res.champion, "Ana")
	assert_eq(_row_for(res, "Bo").text, "Disconnected")


func test_disconnect_between_races_event_continues():
	_setup(["Ana", "Bo"], "bracket", 4)
	assert_true(lb.run_until(func(): return not lb.clients[1].results.is_empty(), 60.0))
	lb.drop(2)
	assert_true(lb.run_until(func(): return lb.is_done(1), 240.0))
	assert_true(lb.room().event.is_done())


func test_bad_result_marked():
	lb.join(1, "Ana")
	lb.clients[1].rewrite = func(m):
		if m.t == "result":
			m.et = 1.0
		return m
	lb.send(1, {"t": "create_room", "format": "heads_up", "size": 2})
	lb.send(1, {"t": "start_room"})
	assert_true(lb.run_until(func(): return lb.is_done(1), 60.0))
	assert_eq(_row_for(lb.last_results(1), "Ana").text, "Bad result")


func test_stale_race_id_ignored():
	_setup(["Ana", "Bo"], "heads_up", 2)
	lb.tick()
	var room := lb.room()
	lb.send(1, {"t": "staged", "race_id": room.race_id + 5})
	lb.send(2, {"t": "staged", "race_id": room.race_id + 5})
	lb.tick()
	assert_eq(room.phase, NetRoom.Phase.STAGING, "no tree from another race's messages")
	lb.send(1, {"t": "result", "race_id": room.race_id + 5, "dnf": true, "red_light": false, "reason": "x"})
	assert_eq(room.phase, NetRoom.Phase.STAGING)


func test_next_waits_for_all_or_timeout():
	_setup(["Ana", "Bo"], "bracket", 4)
	lb.clients[2].auto_next = false
	assert_true(lb.run_until(func(): return not lb.clients[1].results.is_empty(), 60.0))
	var at := lb.time_s
	var races: int = lb.clients[1].races
	assert_true(lb.run_until(func(): return lb.clients[1].races > races, NetRoom.NEXT_TIMEOUT_S + 1.0))
	assert_almost_eq(lb.time_s - at, NetRoom.NEXT_TIMEOUT_S, 0.5, "waited for Bo until the timeout")


func test_next_from_everyone_starts_at_once():
	_setup(["Ana", "Bo"], "bracket", 4)
	assert_true(lb.run_until(func(): return not lb.clients[1].results.is_empty(), 60.0))
	var at := lb.time_s
	var races: int = lb.clients[1].races
	assert_true(lb.run_until(func(): return lb.clients[1].races > races, 2.0))
	assert_lt(lb.time_s - at, 1.0)


func test_results_status_matches_event():
	_setup(["Ana", "Bo"], "bracket", 4)
	lb.clients[1].auto_next = false
	lb.clients[2].auto_next = false
	assert_true(lb.run_until(func(): return not lb.clients[1].results.is_empty(), 60.0))
	var room := lb.room()
	for peer in [1, 2]:
		var res := lb.last_results(peer)
		var idx := room.entrant_of(peer)
		var expected := "next" if room.event.is_alive(idx) else "out"
		assert_eq(res.status, expected, "peer %d" % peer)
