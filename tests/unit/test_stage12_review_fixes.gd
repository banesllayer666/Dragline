extends GutTest
## Regressions found by the ladder, ghosts and friend-stakes review: no car or money may be lost or doubled.

const HALL := "user://test_hall12.json"

var lb: Loopback
var sent: Array[Dictionary] = []


func before_each():
	lb = Loopback.new(3)
	lb.lobby.hall = Hall.new("")
	Session.start_career("normal", 3)
	Session.career.money = 5000
	Session.career.tools.append("bay_3")
	Session.career.cars.append(_car("brennwald_kurz"))
	sent = []
	Net.transport = func(m): sent.append(m)
	Net.receive({"t": "welcome", "id": 3.0, "server": "srv"})


func after_each():
	Net.disconnect_from_server()
	Net.transport = Callable()
	Net.stake_note = ""
	Net.accepted = {}
	Session.career = null
	Session.event = null
	Session.driver_id = ""
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	for p in [Session.CAREER_SAVE, HALL, HALL + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _car(id: String) -> Dictionary:
	return CarSave.to_dict(CarBuild.stock(CarCatalog.get_model(id)), Livery.random_for(2))


func _join(peer: int, name: String, model: String) -> void:
	lb.join(peer, name, CarBuild.stock(CarCatalog.get_model(model)).to_spec())


func _pink_room() -> void:
	_join(1, "Ana", "vortek_hauler")
	_join(2, "Bo", "kanzai_shiro")
	lb.send(1, {"t": "create_room", "format": "heads_up", "size": 2, "stake": {"type": "pink"}})
	lb.send(2, {"t": "join_room", "room": lb.room().id})
	lb.send(1, {"t": "accept_stake", "car": _car("vortek_hauler")})
	lb.send(2, {"t": "accept_stake", "car": _car("kanzai_shiro")})


func _got(peer: int, type: String) -> Array:
	return lb.clients[peer].inbox.filter(func(m): return m.t == type)


func _accept(st: Dictionary) -> void:
	Net.accepted = Session.stake_ticket(st)


func _stake_on(type: String, server := "srv") -> void:
	Net.receive({"t": "stake_on", "id": "s1", "server": server, "you": "Ana", "type": type, "amount": 500 if type == "bet" else 0, "against": "Bo"})


func _held() -> Dictionary:
	var h := sent.filter(func(m): return m.t == "stake_held")
	return h[-1] if not h.is_empty() else {}


# --- 1: only the server that ran the race knows how it ended

func test_another_server_is_never_asked_nor_believed():
	_accept({"type": "pink"})
	_stake_on("pink")
	Net._close_client()
	sent.clear()
	Net.receive({"t": "welcome", "id": 1.0, "server": "other"})
	Net.ask_about_stake()
	assert_false(sent.any(func(m): return m.t == "stake_status"))
	Net.receive({"t": "stake_result", "id": "s1", "void": true})
	assert_false(Session.career.friend_stake.is_empty(), "still open")
	Net._close_client()
	Net.receive({"t": "welcome", "id": 1.0, "server": "srv"})
	assert_true(sent.any(func(m): return m.t == "stake_status"))


func test_a_server_keeps_its_id():
	var id := Hall.new(HALL).server_id
	assert_ne(id, "")
	assert_eq(Hall.new(HALL).server_id, id)
	assert_ne(Hall.new("").server_id, id)


# --- 2: no race until both games hold the stake

func test_no_race_before_both_hold_it():
	_pink_room()
	lb.clients[2]["holds"] = false
	lb.send(1, {"t": "start_room"})
	for i in 60:
		lb.tick()
	assert_eq(_got(1, "race").size(), 0)
	lb.send(2, {"t": "stake_held", "id": _got(2, "stake_on")[0].id, "ok": true})
	lb.tick()
	assert_eq(_got(1, "race").size(), 1)


func test_refused_or_silent_hold_calls_it_off():
	_pink_room()
	lb.clients[2]["holds"] = false
	lb.send(1, {"t": "start_room"})
	lb.tick()
	lb.send(2, {"t": "stake_held", "id": _got(2, "stake_on")[0].id, "ok": false})
	lb.tick()
	assert_true(_got(1, "stake_result")[0].void)
	assert_false(lb.room().started)
	lb.send(1, {"t": "accept_stake", "car": _car("vortek_hauler")})
	lb.send(2, {"t": "accept_stake", "car": _car("kanzai_shiro")})
	lb.send(1, {"t": "start_room"})
	assert_true(lb.run_until(func(): return _got(1, "stake_result").size() == 2, 15.0), "silence times out")
	assert_true(_got(1, "stake_result")[1].void)
	assert_eq(_got(1, "race").size(), 0)


func test_dropping_before_the_race_calls_it_off():
	_pink_room()
	lb.clients[2]["holds"] = false
	lb.send(1, {"t": "start_room"})
	lb.tick()
	lb.drop(2)
	lb.tick()
	assert_true(_got(1, "stake_result")[0].void)


func test_money_spent_after_accepting_is_noticed():
	_accept({"type": "bet", "amount": 500, "odds": 1.0})
	Session.career.money = 100
	_stake_on("bet")
	assert_false(_held().ok)
	assert_eq(Session.career.money, 100)
	assert_true(Session.career.friend_stake.is_empty())


func test_a_changed_garage_after_accepting_is_noticed():
	_accept({"type": "pink"})
	Session.sell_car(0)
	_stake_on("pink")
	assert_false(_held().ok, "no second car any more")
	Session.career.cars.append(_car("brennwald_kurz"))
	_accept({"type": "pink"})
	Session.drive_car(0)
	_stake_on("pink")
	assert_false(_held().ok, "another car than the one agreed")


func test_another_career_or_the_sandbox_cannot_hold_it():
	_accept({"type": "bet", "amount": 500, "odds": 1.0})
	Session.enter_sandbox()
	_stake_on("bet")
	assert_false(_held().ok)
	Session.start_career("normal", 9)
	_stake_on("bet")
	assert_false(_held().ok)
	assert_true(Session.career.friend_stake.is_empty())


func test_holding_locks_saves_and_answers():
	_accept({"type": "pink"})
	_stake_on("pink")
	assert_true(_held().ok)
	assert_eq(_held().id, "s1")
	assert_eq(Session.peek_career().friend_stake.server, "srv")


# --- 3: a deal belongs to the two who made it

func test_leaving_takes_the_acceptance_along():
	_pink_room()
	lb.send(2, {"t": "leave_room"})
	_join(4, "Cy", "brennwald_kurz")
	lb.send(4, {"t": "join_room", "room": lb.room().id})
	lb.send(1, {"t": "start_room"})
	assert_false(lb.room().started, "Cy never agreed")
	lb.send(4, {"t": "accept_stake", "car": _car("brennwald_kurz")})
	lb.send(1, {"t": "start_room"})
	assert_true(lb.room().started)


# --- 4: names

func test_a_space_after_the_name_still_wins():
	lb.join(1, "Ana ")
	_join(2, "Bo", "kanzai_shiro")
	lb.send(1, {"t": "create_room", "format": "heads_up", "size": 2, "stake": {"type": "bet", "amount": 500, "odds": 1.0}})
	lb.send(2, {"t": "join_room", "room": lb.room().id})
	for p in [1, 2]:
		lb.send(p, {"t": "accept_stake", "car": _car("kanzai_shiro")})
	lb.send(1, {"t": "start_room"})
	lb.tick()
	assert_eq(_got(1, "stake_on")[0].you, "Ana")


# --- 5: the result always arrives

func test_keeps_asking_while_connected():
	_accept({"type": "pink"})
	_stake_on("pink")
	sent.clear()
	for i in 12:
		Net._process(1.0)
	assert_gte(sent.filter(func(m): return m.t == "stake_status").size(), 2)


func test_giving_up_needs_two_clicks_and_no_connection():
	_accept({"type": "pink"})
	_stake_on("pink")
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	g.give_up_stake()
	g.give_up_stake()
	assert_false(Session.career.friend_stake.is_empty(), "online: the server will answer")
	Net._close_client()
	g.give_up_stake()
	assert_false(Session.career.friend_stake.is_empty(), "first click only asks")
	g.give_up_stake()
	assert_true(Session.career.friend_stake.is_empty())


# --- 6: nobody finished

func test_both_breaking_down_calls_it_off():
	_pink_room()
	for p in [1, 2]:
		lb.clients[p].rewrite = func(m):
			if m.t == "result":
				return {"t": "result", "race_id": m.race_id, "dnf": true, "red_light": false, "reason": "Broke: Engine"}
			return m
	lb.send(1, {"t": "start_room"})
	assert_true(lb.run_until(func(): return not _got(1, "stake_result").is_empty(), 90.0))
	assert_true(_got(1, "stake_result")[0].get("void", false))


func test_breaking_down_still_beats_running_away():
	_pink_room()
	lb.clients[2].rewrite = func(m):
		if m.t == "result":
			return {"t": "result", "race_id": m.race_id, "dnf": true, "red_light": false, "reason": "Broke: Engine"}
		return m
	lb.send(1, {"t": "start_room"})
	lb.run_until(func(): return lb.room().phase == NetRoom.Phase.RUNNING, 30.0)
	lb.drop(1)
	assert_true(lb.run_until(func(): return not _got(2, "stake_result").is_empty(), 90.0))
	assert_eq(_got(2, "stake_result")[0].get("winner"), "Bo")


# --- 7, 8, 9: the ladder

func _run_with(spec: CarSpec, nos_gear: int) -> Dictionary:
	var p: AiProfile = AiProfile.get_profile("champ").duplicate()
	p.nos_from_gear = nos_gear
	p.reaction_mean_s = 0.1
	p.reaction_spread_s = 0.0
	var run := DragRun.new(spec, ChristmasTree.TreeType.PRO, 1)
	var d := AiDriver.new(p, 1)
	var guard := 0
	while run.phase != DragRun.Phase.FINISHED and guard < 6000:
		run.step(d.input_for(run), 1.0 / 120.0)
		guard += 1
	return Ghost.from_run(run, Livery.new())


func test_honest_nitrous_runs_are_believed():
	var b := CarBuild.stock(CarCatalog.get_model("brennwald_kurz"))
	for id in ["nos_triple", "et_slick"]:
		b.install(PartCatalog.get_part(id))
	b.tune.nos_jets_hp = PackedFloat32Array([150.0, 150.0, 150.0])
	b.tune.nos_stage_from_gear = PackedInt32Array([1, 1, 1])
	b.apply_clamp()
	for gear in [1, 2]:
		var g := _run_with(b.to_spec(), gear)
		assert_false(g.is_empty())
		assert_true(Hall.is_plausible(g), "NOS from gear %d: %.3f s" % [gear, g.get("et", 0.0)])


func test_a_run_that_is_no_better_is_not_even_checked():
	var lobby := Lobby.new("k", Hall.new(""))
	lobby.handle(1, {"t": "hello", "name": "Ana", "key": "k", "version": NetProtocol.VERSION})
	var g := _run_with(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")).to_spec(), 0)
	lobby.handle(1, {"t": "post_run", "run": g})
	assert_eq(lobby.checks, 1)
	lobby.handle(1, {"t": "post_run", "run": g})
	assert_eq(lobby.checks, 1)


func test_a_threaded_server_checks_in_the_background():
	var lobby := Lobby.new("k", Hall.new(""))
	lobby.threaded = true
	lobby.handle(1, {"t": "hello", "name": "Ana", "key": "k", "version": NetProtocol.VERSION})
	lobby.handle(1, {"t": "post_run", "run": _run_with(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")).to_spec(), 0)})
	assert_eq(lobby.hall.ladder(), {}, "not decided yet")
	for i in 200:
		lobby.tick(0.01)
		if not lobby.hall.ladder().is_empty():
			break
		OS.delay_msec(10)
	assert_eq(lobby.hall.ladder().size(), 1)
	lobby.stop()


func test_a_crash_while_saving_loses_nothing():
	var h := Hall.new(HALL)
	h.open_stake("a", {"type": "pink"})
	h.close_stake("a", "Ana", _car("kanzai_shiro"))
	assert_false(FileAccess.file_exists(HALL + ".tmp"), "written beside, then moved")
	DirAccess.rename_absolute(HALL, HALL + ".tmp")  # crashed between the two steps
	assert_eq(Hall.new(HALL).stake_result("a").winner, "Ana")


# --- minor

func test_odd_result_messages_do_no_harm():
	_accept({"type": "bet", "amount": 500, "odds": 1.0})
	_stake_on("bet")
	Net.receive({"t": "stake_result", "id": 7})
	Net.receive({"t": "stake_result", "id": "s1", "void": "yes", "winner": 4})
	Net.receive({"t": "stake_result"})
	assert_eq(Session.career.friend_stake.id, "s1", "an answer without a winner is no answer")


func test_an_impounded_car_cannot_be_staked():
	Session.career.world.impound_until = Session.career.day + 2
	assert_string_contains(Session.friend_stake_refusal({"type": "pink"}), "impound")


func test_the_note_is_gone_by_the_next_race():
	Net.stake_note = "You won"
	Net.receive({"t": "race", "race_id": 2.0, "lanes": [{}]})
	assert_eq(Net.stake_note, "")


func test_eighth_mile_and_sent_drivers_are_not_posted():
	var spec := Session.build.to_spec()
	var run := DragRun.new(spec, ChristmasTree.TreeType.PRO, 1)
	run.finish_m = Timeslip.EIGHTH_M
	var d := AiDriver.new(AiProfile.get_profile("veteran"), 1)
	while run.phase != DragRun.Phase.FINISHED:
		run.step(d.input_for(run), 1.0 / 120.0)
	assert_true(run.timeslip.is_complete())
	assert_true(Ghost.from_run(run, Livery.new()).is_empty())
