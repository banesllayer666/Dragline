extends GutTest
## What one player can do to everybody on the friends server (review of 2026-12-17): full notebooks at stake, results of stakes,
## races between computer drivers, rubbish, and what both know about breakdowns.

const HALL := "user://test_limits_hall.json"


func before_each():
	_clear()


func after_each():
	_clear()
	Net.transport = Callable()
	Net.accepted = {}
	Net.server_id = ""
	Net.stake_note = ""
	Net.state = Net.State.OFFLINE
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)
	Mishap.enabled = false


func _clear() -> void:
	for f in [HALL, HALL + ".bad"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	var dir := Hall.folder(HALL)
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		DirAccess.remove_absolute(dir.path_join(f))


func _build(id := "kanzai_shiro") -> CarBuild:
	return CarBuild.stock(CarCatalog.get_model(id))


func _timed_pass(i: int, et: float, finish := Timeslip.QUARTER_M) -> Dictionary:
	var t := _build().tune.to_dict()
	t.merge({"boost_psi": 18.347, "gear_ratios": [3.321, 2.217, 1.619, 1.283, 1.013, 0.817], "boost_by_gear": [0.553, 0.713, 0.871, 0.913, 0.957, 0.981],
		"timing_by_gear": [3.1, 2.3, 1.7, 0.9, 0.1, 0.1], "nos_jets_hp": [75.3, 100.7, 120.1], "final_drive": 3.913, "ballast_kg": 41.3}, true)
	return {"day": i, "venue": "z".repeat(60), "air": 21.5, "track": 33.5, "wet": false, "street": true, "tyre": 58.0, "finish": finish, "s18": 1.783, "s201": 7.341,
		"s402": et, "et": et, "mph": 121.3, "wrong": range(4).map(func(_x): return "x".repeat(60)), "by": "y".repeat(60), "tune": t, "swapped": []}


## A car with 60 passes in its notebook, as big as they get; the best one is the third.
func _well_used(id := "kanzai_shiro") -> CarBuild:
	var b := _build(id)
	for i in Notebook.KEEP:
		b.notebook.append(_timed_pass(i + 1, 11.013 if i == 2 else 13.013 + i * 0.001))
	b.notebook[-1]["parts"] = {"tyres": b.parts.tyres.id}
	return b


func _hello(lobby: Lobby, peer: int, name: String) -> void:
	lobby.handle(peer, {"t": "hello", "name": name, "key": "key", "version": NetProtocol.version()})


# --- what a stake carries --------------------------------------------------------------

func test_a_car_at_stake_carries_the_best_and_the_newest_passes():
	var d := CarSave.to_dict(_well_used(), Livery.new())
	var s := CarSave.for_stake(d)
	assert_eq(d.notebook.size(), Notebook.KEEP, "your own car keeps them all")
	assert_eq(s.notebook.size(), 11)
	assert_eq(s.notebook[0].et, 11.013)
	assert_eq(s.notebook.slice(1).map(func(e): return e.day), range(51, 61))
	assert_true(s.notebook[-1].has("parts"))
	assert_lt(NetProtocol.encode({"t": "accept_stake", "car": s}).length(), 30000)
	assert_gt(NetProtocol.encode({"t": "accept_stake", "car": d}).length(), 65536, "(the whole book would not go through)")
	assert_false(CarSave.for_stake(CarSave.to_dict(_build(), Livery.new())).has("notebook"))


func test_the_best_is_kept_for_every_distance():
	var b := _well_used()
	b.notebook[4].finish = Timeslip.EIGHTH_M
	assert_eq(Notebook.in_brief(b.notebook).map(func(e): return e.day).slice(0, 2), [3, 5])


func test_the_server_cuts_a_notebook_too():
	var lobby := Lobby.new("key")
	_hello(lobby, 1, "Ana")
	lobby.handle(1, {"t": "create_room", "format": "heads_up", "size": 2, "stake": {"type": "pink"}})
	lobby.handle(1, {"t": "accept_stake", "car": CarSave.to_dict(_well_used(), Livery.new()), "seen": {"model": "x".repeat(50000), "junk": 1}})
	var room: NetRoom = lobby.rooms.values()[0]
	assert_eq(room.offers[1].notebook.size(), 11)
	assert_lt(str(room.seen[1]).length(), 200)


## Two games and a server over real sockets: both agree with a full notebook, both hold the stake, one wins the other's car.
func test_a_full_notebook_over_a_real_socket():
	Session.start_career("normal", 3)
	Session.career.tools.append("bay_3")
	Session.career.cars.append(CarSave.to_dict(_build("brennwald_kurz"), Livery.new()))
	Session.build = _well_used()
	var lobby := Lobby.new("key", Hall.new(HALL))
	var server := NetServer.new(lobby)
	var port := _listen(server)
	var games: Array[NetClient] = []
	var heard := [[], []]
	var pump := func(cond: Callable) -> bool:
		var end := Time.get_ticks_msec() + 8000
		while Time.get_ticks_msec() < end:
			server.poll(0.01)
			for i in games.size():
				heard[i].append_array(games[i].poll())
			if cond.call():
				return true
			OS.delay_msec(2)
		return false
	for n in ["Ana", "Bo"]:
		var c := NetClient.new()
		assert_eq(c.connect_to("ws://127.0.0.1:%d" % port), OK)
		games.append(c)
		assert_true(pump.call(func(): return c.is_open()))
		c.send({"t": "hello", "name": n, "key": "key", "version": NetProtocol.version()})
		assert_true(pump.call(func(): return lobby.players.size() == games.size()))
	games[0].send({"t": "create_room", "format": "heads_up", "size": 2, "stake": {"type": "pink"}})
	assert_true(pump.call(func(): return lobby.rooms.size() == 1))
	var room: NetRoom = lobby.rooms.values()[0]
	games[1].send({"t": "join_room", "room": room.id})
	assert_true(pump.call(func(): return room.members.size() == 2))
	var ticket := Session.stake_ticket({"type": "pink"})
	var spec := NetProtocol.spec_to_dict(Session.build.to_spec())
	for i in 2:
		games[i].send({"t": "set_car", "car": spec})
		games[i].send({"t": "accept_stake", "car": ticket.car, "seen": room.offers_shown().get(str(room.members[0]), {})})
		assert_true(pump.call(func(): return room.offers.size() == i + 1), "agreed: %d" % (i + 1))
	games[0].send({"t": "start_room", "seen": room.offers_shown()[str(room.members[1])]})
	assert_true(pump.call(func(): return heard.all(func(h): return h.any(func(m): return m.t == "stake_on"))), "both are asked to hold it")
	var on: Dictionary = heard[0].filter(func(m): return m.t == "stake_on")[0]
	assert_eq(Session.begin_friend_stake(on, ticket), "", "what was agreed is what stands in the garage")
	assert_eq(Session.build.notebook.size(), Notebook.KEEP)
	for g in games:
		g.send({"t": "stake_held", "id": on.id, "ok": true})
	assert_true(pump.call(func(): return room.phase == NetRoom.Phase.STAGING))
	games[0].send({"t": "staged", "race_id": room.race_id})
	games[1].send({"t": "result", "race_id": room.race_id, "dnf": true, "red_light": false, "reason": "Forfeit"})
	assert_true(pump.call(func(): return room.phase == NetRoom.Phase.RUNNING))
	games[0].send({"t": "result", "race_id": room.race_id, "dnf": true, "red_light": false, "reason": "Broke"})
	assert_true(pump.call(func(): return heard.all(func(h): return h.any(func(m): return m.t == "stake_result"))))
	var r: Dictionary = heard[1].filter(func(m): return m.t == "stake_result")[0]
	assert_eq(r.winner, "Ana")
	assert_eq(r.car.notebook.size(), 11, "the winner gets the notebook too")
	assert_false(games.any(func(g): return g.closed))
	for g in games:
		g.close()
	server.stop()


func _listen(server: NetServer) -> int:
	for i in 20:
		var port := 41000 + randi() % 8000
		if server.listen(port, "127.0.0.1") == OK:
			return port
	fail_test("no free port")
	return 0


func test_a_changed_car_still_breaks_the_deal():
	Session.start_career("normal", 3)
	Session.career.tools.append("bay_3")
	Session.career.cars.append(CarSave.to_dict(_build("brennwald_kurz"), Livery.new()))
	Session.build = _well_used()
	var ticket := Session.stake_ticket({"type": "pink"})
	Session.build.wear["tyres"] = 77.0
	assert_string_contains(Session.begin_friend_stake({"id": "s", "type": "pink", "you": "Ana", "against": "Bo"}, ticket), "another car")


# --- results of stakes ------------------------------------------------------------------

func _settle(h: Hall, id: String, names: Array, winner: String, car := {}) -> void:
	h.open_stake(id, {"type": "pink"}, names)
	h.close_stake(id, winner, car)


func test_results_outlive_a_restart_each_in_a_file_of_its_own():
	var h := Hall.new(HALL)
	var car := CarSave.for_stake(CarSave.to_dict(_well_used(), Livery.new()))
	_settle(h, "100-1", ["Ana", "Bo"], "Ana", car)
	h.open_stake("100-2", {"type": "pink"}, ["Ana", "Bo"])
	assert_lt(FileAccess.get_file_as_string(HALL).length(), 500, "the ladder's file doesn't carry them")
	var again := Hall.new(HALL)
	assert_eq(again.stake_result("100-1").winner, "Ana")
	assert_eq(again.stake_result("100-1").car.notebook.size(), 11)
	assert_true(again.stake_result("100-2").void, "cut short by the restart")
	assert_eq(str(again.stakes).find("notebook"), -1, "and the cars stay on the disk")


func test_a_hall_of_0_15_is_taken_over():
	var car := CarSave.to_dict(_build(), Livery.new())
	var old := {"server_id": "abcd", "runs": {}, "stakes": {"100-1": {"winner": "Ana", "car": car}, "100-2": {"type": "pink", "open": true}, "100-3": {"void": true},
		"100-4": {"winner": "Bo", "car": {}}}}
	var f := FileAccess.open(HALL, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	for i in 2:  # and once more after that
		var h := Hall.new(HALL)
		assert_eq(h.server_id, "abcd")
		assert_eq(h.stake_result("100-1").winner, "Ana")
		assert_eq(h.stake_result("100-1").car.model, "kanzai_shiro")
		assert_eq(h.stake_result("100-4").winner, "Bo")
		for gone in ["100-2", "100-3"]:
			assert_true(h.stake_result(gone).void)
	assert_false(JSON.parse_string(FileAccess.get_file_as_string(HALL)).has("stakes"))


func test_results_never_grow_without_end_and_none_is_lost():
	var h := Hall.new("")
	var now := int(Time.get_unix_time_from_system())
	h.open_stake("%d-0" % now, {"type": "pink"}, ["Open", "Both"])
	for i in Hall.KEEP_STAKES:
		_settle(h, "%d-%d" % [now, i + 1], ["a%d" % i, "b%d" % i], "a%d" % i)
	assert_ne(h.why_no_stake(["Cy", "Di"]), "", "full of results nobody has heard: no new stake rather than a lost one")
	assert_eq(h.stake_result("%d-1" % now).winner, "a0")
	h.heard("%d-7" % now, "a6")
	assert_ne(h.why_no_stake(["Cy", "Di"]), "", "one of the two knows")
	h.heard("%d-7" % now, "nobody")
	h.heard("%d-7" % now, "B6")
	assert_eq(h.why_no_stake(["Cy", "Di"]), "")
	_settle(h, "%d-9999" % now, ["Cy", "Di"], "Di")
	assert_true(h.stake_result("%d-7" % now).void, "both knew it")
	assert_eq(h.stake_result("%d-9999" % now).winner, "Di")
	assert_eq(h.stake_result("%d-0" % now), {}, "the one still open is untouched")
	assert_eq(h.stakes.size(), Hall.KEEP_STAKES + 1)


func test_old_results_make_room():
	var h := Hall.new("")
	var now := int(Time.get_unix_time_from_system())
	for i in Hall.KEEP_STAKES:
		_settle(h, "%d-%d" % [now - (Hall.KEEP_RESULT_S + 9 if i == 5 else 0), i], ["a%d" % i, "b%d" % i], "a%d" % i)
	assert_eq(h.why_no_stake(["Cy", "Di"]), "")
	_settle(h, "%d-9999" % now, ["Cy", "Di"], "Di")
	assert_eq(h.stakes.size(), Hall.KEEP_STAKES)


func test_who_never_hears_results_gets_no_more_stakes():
	var h := Hall.new("")
	var now := int(Time.get_unix_time_from_system())
	for i in Hall.UNHEARD_MOST:
		assert_eq(h.why_no_stake(["Eve", "Mal"]), "")
		_settle(h, "%d-%d" % [now, i], ["Eve", "Mal"], "Eve")
	assert_ne(h.why_no_stake(["Eve", "Ana"]), "")
	for i in Hall.UNHEARD_MOST:
		h.heard("%d-%d" % [now, i], "eve")
	assert_eq(h.why_no_stake(["Eve", "Ana"]), "")


func test_a_result_that_cannot_be_kept_is_called_off():
	var h := Hall.new(HALL)
	h.open_stake("100-1", {"type": "pink"}, ["Ana", "Bo"])
	SafeFile.test_limit = 5
	h.close_stake("100-1", "Ana", {"model": "kanzai_shiro"})
	SafeFile.test_limit = -1
	assert_true(h.stake_result("100-1").void, "nobody is told what the server may forget")


func test_the_game_says_when_it_has_heard():
	Session.start_career("normal", 3)
	Session.career.money = 5000
	var sent: Array[Dictionary] = []
	Net.transport = func(m): sent.append(m)
	Net.receive({"t": "welcome", "id": 1.0, "server": "srv"})
	Net.accepted = Session.stake_ticket({"type": "bet", "amount": 500, "odds": 1.0})
	Net.receive({"t": "stake_on", "id": "s1", "server": "srv", "you": "Ana", "type": "bet", "amount": 500, "against": "Bo"})
	sent.clear()
	Net.receive({"t": "stake_result", "id": "s0", "winner": "Bo", "car": {}})
	assert_false(Session.career.friend_stake.is_empty())
	Net.receive({"t": "stake_result", "id": "s1", "winner": "Bo", "car": {}})
	assert_true(sent.any(func(m): return m.t == "stake_settled" and m.id == "s1"))


func test_the_ladder_is_written_now_and_then():
	var h := Hall.new(HALL)
	h.save_every_s = 5.0
	var g := {"name": "Ana", "et": 14.0, "rt": 0.1, "mph": 100.0, "start": 0.1, "front0": 0.0, "look": {}, "car": NetProtocol.spec_to_dict(_build().to_spec()),
		"d": range(20).map(func(i): return i * 1.23456789012345), "v": range(20).map(func(i): return i * 1.23456789012345)}
	g = Ghost.clean(g)
	assert_almost_eq(g.d[1], 1.23, 1e-9, "no more digits than anyone can see")
	assert_almost_eq(g.v[1], 1.2, 1e-9)
	assert_true(h.submit("Ana", g))
	assert_eq(Hall.new(HALL).ladder(), {})
	h.tick(4.0)
	assert_eq(Hall.new(HALL).ladder(), {})
	h.tick(1.5)
	assert_eq(Hall.new(HALL).ladder().size(), 1)
	g.et = 13.9
	h.submit("Ana", g)
	h.flush()
	assert_almost_eq(float(Hall.new(HALL).ladder().values()[0][0].et), 13.9, 0.001)


# --- races between computer drivers -----------------------------------------------------

func _busy_lobby() -> Lobby:
	var lobby := Lobby.new("key")
	lobby.threaded = true
	lobby.rng.seed = 4
	_hello(lobby, 1, "Ana")
	lobby.outbox.clear()
	return lobby


func _errors(lobby: Lobby) -> Array:
	return lobby.outbox.filter(func(o): return o.msg.t == "error").map(func(o): return o.msg.msg)


func test_computer_races_run_beside_the_server():
	var lobby := _busy_lobby()
	lobby.handle(1, {"t": "create_room", "format": "bracket", "size": 8})
	var room: NetRoom = lobby.rooms.values()[0]
	var longest := 0
	var t := Time.get_ticks_msec()
	lobby.handle(1, {"t": "start_room"})
	lobby.handle(1, {"t": "result", "race_id": room.race_id, "dnf": true, "red_light": false, "reason": "Forfeit"})
	longest = Time.get_ticks_msec() - t
	assert_eq(room.phase, NetRoom.Phase.RUNNING, "the other lane isn't there yet")
	var end := Time.get_ticks_msec() + 60000
	while room.started and Time.get_ticks_msec() < end:
		t = Time.get_ticks_msec()
		lobby.tick(0.01)
		longest = maxi(longest, Time.get_ticks_msec() - t)
		OS.delay_msec(5)
	assert_false(room.started, "and the event ends by itself")
	assert_true(room.event.is_done())
	gut.p("longest the server was away: %d ms" % longest)
	var alone := Time.get_ticks_msec()
	var ev := RaceEvent.bracket(AiProfile.all().slice(0, 8).map(func(p): return RaceEvent.ai_entrant(p)), 5)
	ev.pending_human_race()
	gut.p("the same on its own thread: %d ms" % (Time.get_ticks_msec() - alone))
	assert_lt(longest, 1500)
	lobby.stop()


func test_a_room_that_is_gone_is_not_told():
	var lobby := _busy_lobby()
	lobby.handle(1, {"t": "create_room", "format": "wide", "size": 8})
	var room: NetRoom = lobby.rooms.values()[0]
	lobby.handle(1, {"t": "start_room"})
	lobby.handle(1, {"t": "result", "race_id": room.race_id, "dnf": true, "red_light": false, "reason": "Forfeit"})
	lobby.handle(1, {"t": "leave_room"})
	assert_true(lobby.rooms.is_empty())
	lobby.outbox.clear()
	lobby.stop()
	assert_true(lobby.outbox.filter(func(o): return o.msg.t == "results").is_empty())


func test_rooms_with_computer_drivers_start_now_and_then():
	var lobby := _busy_lobby()
	lobby.handle(1, {"t": "create_room", "format": "wide", "size": 2})
	lobby.handle(1, {"t": "start_room"})
	assert_true(lobby.rooms.values()[0].started)
	lobby.handle(1, {"t": "create_room", "format": "wide", "size": 2})
	lobby.handle(1, {"t": "start_room"})
	assert_false(lobby.rooms.values()[0].started)
	assert_eq(_errors(lobby), [Lobby.TOO_SOON])
	lobby.peer_left(1)
	_hello(lobby, 2, "Ana")  # coming back changes nothing
	lobby.handle(2, {"t": "create_room", "format": "wide", "size": 2})
	lobby.handle(2, {"t": "start_room"})
	assert_false(lobby.rooms.values()[0].started)
	lobby.tick(Lobby.START_EVERY_S + 0.1)
	lobby.handle(2, {"t": "start_room"})
	assert_true(lobby.rooms.values()[0].started)
	lobby.stop()


func test_friends_among_themselves_never_wait():
	var lobby := _busy_lobby()
	_hello(lobby, 2, "Bo")
	for i in 2:
		lobby.handle(1, {"t": "create_room", "format": "heads_up", "size": 2})
		lobby.handle(2, {"t": "join_room", "room": lobby.players[1].room})
		lobby.handle(1, {"t": "start_room"})
		assert_true(lobby.room_of(1).started)
	lobby.stop()


# --- a server that stood still -----------------------------------------------------------

func _pink_race() -> Loopback:
	var lb := Loopback.new(3)
	lb.lobby.hall = Hall.new("")
	for p in [[1, "Ana"], [2, "Bo"]]:
		lb.join(p[0], p[1])
	lb.send(1, {"t": "create_room", "format": "heads_up", "size": 2, "stake": {"type": "pink"}})
	lb.send(2, {"t": "join_room", "room": lb.room().id})
	for p in [1, 2]:
		lb.send(p, {"t": "accept_stake", "car": CarSave.to_dict(_build(), Livery.new())})
	lb.send(1, {"t": "start_room"})
	assert_true(lb.run_until(func(): return lb.room().phase == NetRoom.Phase.RUNNING, 60.0))
	return lb


func test_who_is_cut_off_by_a_stalled_server_loses_nothing():
	var lb := _pink_race()
	var id := lb.room().stake_id
	lb.lobby.stalled()
	lb.drop(2)
	assert_true(lb.run_until(func(): return lb.is_done(1), 90.0))
	assert_true(lb.lobby.hall.stake_result(id).void)


func test_a_stall_long_ago_changes_nothing():
	var lb := _pink_race()
	var id := lb.room().stake_id
	lb.lobby.stalled()
	lb.lobby._shaky_until = lb.lobby._clock_s - 0.1
	lb.drop(2)
	assert_true(lb.run_until(func(): return lb.is_done(1), 90.0))
	assert_eq(lb.lobby.hall.stake_result(id).winner, "Ana")


func test_both_finishing_is_decided_even_after_a_stall():
	var lb := _pink_race()
	var id := lb.room().stake_id
	lb.lobby.stalled()
	assert_true(lb.run_until(func(): return lb.is_done(1), 90.0))
	assert_true(lb.lobby.hall.stake_result(id).has("winner"))


func test_the_server_notices_that_it_stood_still():
	var s := NetServer.new(Lobby.new("key"))
	s.poll(0.01)
	assert_false(s.lobby.is_shaky())
	s._polled_ms -= NetServer.STALL_MS + 100
	s.poll(0.01)
	assert_true(s.lobby.is_shaky())
	s.lobby.tick(Lobby.SHAKY_S + 0.1)
	assert_false(s.lobby.is_shaky())


# --- floods ------------------------------------------------------------------------------

func test_rubbish_counts_and_so_does_size():
	var lobby := Lobby.new("key")
	var server := NetServer.new(lobby)
	var port := _listen(server)
	for what in ["rubbish", "binary", "big", "big hello"]:
		var ws := WebSocketPeer.new()
		ws.outbound_buffer_size = 1 << 20
		ws.connect_to_url("ws://127.0.0.1:%d" % port)
		var end := Time.get_ticks_msec() + 5000
		while ws.get_ready_state() == WebSocketPeer.STATE_CONNECTING and Time.get_ticks_msec() < end:
			ws.poll()
			server.poll(0.01)
		assert_eq(ws.get_ready_state(), WebSocketPeer.STATE_OPEN, what)
		if what == "big":
			ws.send_text(NetProtocol.encode({"t": "hello", "name": "Ana", "key": "key", "version": NetProtocol.version()}))
		var i := 0
		while ws.get_ready_state() == WebSocketPeer.STATE_OPEN and Time.get_ticks_msec() < end:
			match what:
				"rubbish":
					ws.send_text("{not json")
				"binary":
					ws.send(PackedByteArray([1, 2, 3]))
				"big":
					if i % 10 == 0:
						ws.send_text(NetProtocol.encode({"t": "state", "junk": "x".repeat(40000)}))
				"big hello":
					if i == 0:
						ws.send_text(NetProtocol.encode({"t": "hello", "junk": "x".repeat(9000)}))
			i += 1
			ws.poll()
			server.poll(0.001)
			OS.delay_msec(1)
		assert_ne(ws.get_ready_state(), WebSocketPeer.STATE_OPEN, what + " is cut off")
	server.stop()


func test_racing_and_staking_never_come_near_the_limits():
	var s := NetServer.new(Lobby.new("key"))
	for sec in 120:
		for i in 25:
			assert_true(s.spend(1, 300), "second %d" % sec)
		if sec % 10 == 0:
			assert_true(s.spend(1, 30000), "a car at stake")
			assert_true(s.spend(1, 20000), "a run for the ladder")
		s._refill(1.0)


func test_a_staked_car_is_weighed_once():
	var lobby := Lobby.new("key")
	_hello(lobby, 1, "Ana")
	lobby.handle(1, {"t": "create_room", "format": "heads_up", "size": 2, "stake": {"type": "pink"}})
	lobby.handle(1, {"t": "accept_stake", "car": CarSave.to_dict(_build(), Livery.new())})
	var room: NetRoom = lobby.rooms.values()[0]
	assert_true(is_same(room.offers_shown()["1"], room.offers_shown()["1"]))


# --- breakdowns ---------------------------------------------------------------------------

func test_everybody_sees_how_often_cars_break_in_a_room():
	var lobby := Lobby.new("key")
	_hello(lobby, 1, "Ana")
	lobby.handle(1, {"t": "create_room", "format": "heads_up", "size": 2, "breakdowns": 1})
	assert_eq(lobby.outbox.filter(func(o): return o.msg.t == "lobby")[-1].msg.rooms[0].breakdowns, 1)


func test_at_stake_the_server_works_the_chances_out_itself():
	var lb := Loopback.new(3)
	lb.lobby.hall = Hall.new("")
	Mishap.enabled = true
	var worn := _build()
	for s in worn.parts:
		worn.wear[s] = 95.0
	for p in [[1, "Ana"], [2, "Bo"]]:
		lb.join(p[0], p[1])
		lb.send(p[0], {"t": "set_car", "car": NetProtocol.spec_to_dict(worn.to_spec()), "risk": {}})
	lb.send(1, {"t": "create_room", "format": "heads_up", "size": 2, "stake": {"type": "pink"}, "breakdowns": 2})
	lb.send(2, {"t": "join_room", "room": lb.room().id})
	for p in [1, 2]:
		lb.send(p, {"t": "accept_stake", "car": CarSave.to_dict(worn, Livery.new())})
	lb.send(1, {"t": "start_room"})
	lb.tick()
	lb.tick()
	var room := lb.room()
	var want := Mishap.risk_of(worn)
	assert_gt(float(want.tyre), 0.0)
	for e in room.event.entrants:
		assert_almost_eq(float(e.risk.get("tyre", 0.0)), float(want.tyre), 0.0001, "who sends no chances has them all the same")
		assert_eq(int(e.risk.cylinders), int(want.cylinders))


func test_shares_by_gear_are_shares():
	for f in ["boost_by_gear", "torque_by_gear"]:
		var d := NetProtocol.spec_to_dict(_build().to_spec())
		d[f] = [1.0, 0.5]
		assert_not_null(NetProtocol.spec_from_dict(d))
		d[f] = [1.0, 1.5]
		assert_null(NetProtocol.spec_from_dict(d), f)


func test_the_room_list_says_how_often_cars_break():
	Session.start_career("normal", 3)
	Net.transport = func(_m): pass
	Net.receive({"t": "welcome", "id": 1.0})
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	g.select_tab("friends")
	Net.receive({"t": "lobby", "players": [{"id": 1, "name": "Ana", "room": 1}], "rooms": [{"id": 1, "host": 1, "format": "heads_up", "size": 2, "members": [1],
		"started": false, "stake": {"type": "pink"}, "offers": {}, "breakdowns": 2}]})
	await wait_process_frames(2)
	var said: Array = g._rooms_list.find_children("*", "Label", true, false).map(func(l): return l.text)
	assert_true(said.any(func(t): return t.contains("Breakdowns: Realistic")), str(said))
	Net.disconnect_from_server()


func test_who_comes_back_hears_what_they_missed():
	var lobby := Lobby.new("key")
	var now := int(Time.get_unix_time_from_system())
	_settle(lobby.hall, "%d-1" % now, ["Ana", "Bo"], "Ana", {"model": "kanzai_shiro"})
	_settle(lobby.hall, "%d-2" % now, ["Ana", "Cy"], "Cy")
	lobby.hall.heard("%d-2" % now, "ana")
	_hello(lobby, 1, "bo")
	var told: Array = lobby.outbox.filter(func(o): return o.msg.t == "stake_result").map(func(o): return o.msg)
	assert_eq(told.size(), 1)
	assert_eq([told[0].id, told[0].winner], ["%d-1" % now, "Ana"])
	lobby.handle(1, {"t": "stake_settled", "id": told[0].id})
	lobby.outbox.clear()
	_hello(lobby, 2, "Ana")
	assert_eq(lobby.outbox.filter(func(o): return o.msg.t == "stake_result").size(), 1, "Ana hasn't said so yet")
	assert_eq(lobby.hall.unheard("bo"), [])
