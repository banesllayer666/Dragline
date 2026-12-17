extends GutTest
## Bets and pink slips between friends: agreed by both, decided and remembered by the server.

var lb: Loopback


func before_each():
	lb = Loopback.new(3)
	lb.lobby.hall = Hall.new("")
	_career()


func after_each():
	Net.disconnect_from_server()
	Net.transport = Callable()
	Net.stake_note = ""
	Net.accepted = {}
	Net.server_id = ""
	Session.career = null
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _career(difficulty := "normal") -> void:
	Session.start_career(difficulty, 3)
	Session.career.money = 5000


func _car(id: String) -> Dictionary:
	return CarSave.to_dict(CarBuild.stock(CarCatalog.get_model(id)), Livery.random_for(2))


func _second_car() -> void:
	Session.career.tools.append("bay_3")
	Session.career.cars.append(_car("brennwald_kurz"))


## Ana (1) in a slow Hauler hosts, Bo (2) in a Shiro joins; both accept `stake`.
func _room(stake: Dictionary, accept := true) -> void:
	for p in [[1, "Ana", "vortek_hauler"], [2, "Bo", "kanzai_shiro"]]:
		lb.join(p[0], p[1], CarBuild.stock(CarCatalog.get_model(p[2])).to_spec())
	lb.send(1, {"t": "create_room", "format": "heads_up", "size": 2, "stake": stake})
	lb.send(2, {"t": "join_room", "room": lb.room().id})
	if accept:
		lb.send(1, {"t": "accept_stake", "car": _car("vortek_hauler")})
		lb.send(2, {"t": "accept_stake", "car": _car("kanzai_shiro")})


func _got(peer: int, type: String) -> Array:
	return lb.clients[peer].inbox.filter(func(m): return m.t == type)


func test_room_shows_stake_and_both_cars():
	_room({"type": "pink"})
	lb.tick()
	var r: Dictionary = _got(2, "lobby")[-1].rooms[0]
	assert_eq(r.stake.type, "pink")
	assert_eq(r.offers.size(), 2)
	assert_eq(r.offers["1"].model, "Vortek Hauler")
	assert_eq(int(r.offers["1"].value), 3500)
	assert_eq(r.offers["2"]["class"], "Street")


func test_no_start_until_both_accept():
	_room({"type": "pink"}, false)
	lb.send(1, {"t": "start_room"})
	assert_false(lb.room().started)
	lb.send(1, {"t": "accept_stake", "car": _car("vortek_hauler")})
	lb.send(1, {"t": "start_room"})
	assert_false(lb.room().started)
	lb.send(2, {"t": "accept_stake", "car": {"model": "nope"}})
	lb.send(1, {"t": "start_room"})
	assert_false(lb.room().started, "a car that isn't valid can't be staked")
	lb.send(2, {"t": "accept_stake", "car": _car("kanzai_shiro")})
	lb.send(1, {"t": "start_room"})
	assert_true(lb.room().started)


func test_changing_car_takes_the_acceptance_back():
	_room({"type": "pink"})
	lb.send(2, {"t": "set_car", "car": NetProtocol.spec_to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")).to_spec())})
	assert_eq(lb.room().offers.size(), 2, "the same car again changes nothing")
	lb.send(2, {"t": "set_car", "car": NetProtocol.spec_to_dict(CarBuild.stock(CarCatalog.get_model("vortek_hauler")).to_spec())})
	assert_eq(lb.room().offers.size(), 1)


func test_stakes_only_in_heads_up():
	lb.join(1, "Ana")
	lb.send(1, {"t": "create_room", "format": "wide", "size": 4, "stake": {"type": "pink"}})
	assert_true(lb.room().stake.is_empty())


func test_race_decides_and_both_hear_it():
	_room({"type": "pink"})
	lb.send(1, {"t": "start_room"})
	assert_true(lb.run_until(func(): return lb.is_done(1) and lb.is_done(2), 90.0))
	lb.tick()
	assert_eq(_got(1, "stake_on").size(), 1)
	var r: Dictionary = _got(1, "stake_result")[0]
	assert_eq(r.id, _got(2, "stake_on")[0].id)
	assert_eq(r, _got(2, "stake_result")[0])
	assert_true(["Ana", "Bo"].has(r.winner))
	assert_eq(r.car.model, "vortek_hauler" if r.winner == "Bo" else "kanzai_shiro", "the loser's car changes hands")


func test_dropping_out_loses_and_the_result_waits():
	_room({"type": "pink"})
	lb.send(1, {"t": "start_room"})
	lb.tick()
	var id: String = _got(2, "stake_on")[0].id
	lb.drop(2)
	assert_true(lb.run_until(func(): return lb.is_done(1), 90.0))
	lb.tick()
	assert_eq(_got(1, "stake_result")[0].winner, "Ana")
	lb.join(4, "Bo")
	lb.send(4, {"t": "stake_status", "id": id})
	lb.tick()
	assert_eq(_got(4, "stake_result")[0].winner, "Ana")
	lb.send(4, {"t": "stake_status", "id": "never-heard-of-it"})
	lb.tick()
	assert_true(_got(4, "stake_result")[-1].void)


func test_both_gone_voids_the_stake():
	_room({"type": "bet", "amount": 500, "odds": 1.0})
	lb.send(1, {"t": "start_room"})
	lb.tick()
	var id: String = _got(1, "stake_on")[0].id
	lb.drop(1)
	lb.drop(2)
	lb.join(5, "Ana")
	lb.send(5, {"t": "stake_status", "id": id})
	lb.tick()
	assert_true(_got(5, "stake_result")[0].void)


func test_asking_while_the_race_runs_gets_no_answer():
	_room({"type": "bet", "amount": 500, "odds": 1.0})
	lb.send(1, {"t": "start_room"})
	lb.tick()
	lb.send(1, {"t": "stake_status", "id": _got(1, "stake_on")[0].id})
	lb.tick()
	assert_eq(_got(1, "stake_result").size(), 0)


func test_results_survive_a_server_restart():
	var path := "user://test_stakes_hall.json"
	var h := Hall.new(path)
	h.open_stake("a1", {"type": "pink"})
	h.open_stake("a2", {"type": "pink"})
	h.close_stake("a1", "Ana", _car("kanzai_shiro"))
	h = Hall.new(path)
	assert_eq(h.stake_result("a1").winner, "Ana")
	assert_eq(h.stake_result("a1").car.model, "kanzai_shiro")
	assert_true(h.stake_result("a2").void, "cut short by the restart")
	DirAccess.remove_absolute(path)


# --- the player's side ------------------------------------------------------------

func _on(type: String) -> void:
	Net.server_id = "srv"
	var st := {"type": type} if type == "pink" else {"type": type, "amount": 500, "odds": 1.0}
	Net.accepted = Session.stake_ticket(st)
	Net.receive({"t": "stake_on", "id": "s1", "server": "srv", "you": "Ana", "type": type, "amount": 500 if type == "bet" else 0, "against": "Bo"})


func test_bet_money_is_put_aside_and_doubled():
	_on("bet")
	assert_eq(Session.career.money, 4500)
	Net.receive({"t": "stake_result", "id": "s1", "winner": "Ana", "car": {}})
	assert_eq(Session.career.money, 5500)
	Net.receive({"t": "stake_result", "id": "s1", "winner": "Ana", "car": {}})
	assert_eq(Session.career.money, 5500, "paid once")
	assert_string_contains(Net.stake_note, "won")


func test_lost_and_void_bets():
	_on("bet")
	Net.receive({"t": "stake_result", "id": "s1", "winner": "Bo", "car": {}})
	assert_eq(Session.career.money, 4500)
	_on("bet")
	Net.receive({"t": "stake_result", "id": "s1", "void": true})
	assert_eq(Session.career.money, 4500, "put aside and given back")


func test_winning_and_losing_pinks():
	_second_car()
	Session.career.tools.append("bay_4")
	_on("pink")
	Net.receive({"t": "stake_result", "id": "s1", "winner": "Ana", "car": _car("kanzai_shiro")})
	assert_eq(Session.career.cars.size(), 2)
	assert_eq(Session.career.cars[1].model, "kanzai_shiro")
	_on("pink")
	Net.receive({"t": "stake_result", "id": "s1", "winner": "Bo", "car": _car("vortek_stinger_gt")})
	assert_eq(Session.build.model.id, "brennwald_kurz")
	assert_eq(Session.career.cars.size(), 1)


func test_the_car_is_locked_until_the_result_is_known():
	_second_car()
	_on("pink")
	for why in [Session.drive_car(0), Session.sell_car(0), Session.can_work(1.0), Session.career.start_night("test", "harlan_dragway")]:
		assert_string_contains(why, "at stake")
	Session.career = null
	assert_true(Session.load_career(), "closing the game doesn't forget it")
	assert_eq(Session.career.friend_stake.id, "s1")
	var sent: Array[Dictionary] = []
	Net.transport = func(m): sent.append(m)
	Net.receive({"t": "welcome", "id": 3.0, "server": "srv"})
	assert_true(sent.any(func(m): return m.t == "stake_status" and m.id == "s1"))


func test_giving_up_counts_as_losing():
	_second_car()
	_on("pink")
	assert_ne(Session.give_up_friend_stake(), "")
	assert_eq(Session.build.model.id, "brennwald_kurz")
	assert_true(Session.career.friend_stake.is_empty())


func test_rules_for_accepting():
	var bet := {"type": "bet", "amount": 500, "odds": 1.0}
	assert_eq(Session.friend_stake_refusal(bet), "")
	Session.career.money = 100
	assert_string_contains(Session.friend_stake_refusal(bet), "money")
	assert_string_contains(Session.friend_stake_refusal({"type": "pink"}), "second car")
	_second_car()
	assert_eq(Session.friend_stake_refusal({"type": "pink"}), "")
	Session.career.tools.clear()
	assert_string_contains(Session.friend_stake_refusal({"type": "pink"}), "place")
	Session.career = null
	assert_string_contains(Session.friend_stake_refusal(bet), "career")


func test_friends_tab_creates_accepts_and_gives_up():
	_second_car()
	var sent: Array[Dictionary] = []
	Net.transport = func(m): sent.append(m)
	Net.receive({"t": "welcome", "id": 1.0})
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	g.select_tab("friends")
	g.create_room("heads_up", 2, "pink")
	assert_eq(sent[-1].stake.type, "pink")
	Net.receive({"t": "lobby", "players": [{"id": 1, "name": "Ana", "room": 1}, {"id": 2, "name": "Bo", "room": 1}],
		"rooms": [{"id": 1, "host": 1, "format": "heads_up", "size": 2, "members": [1, 2], "started": false, "stake": {"type": "pink"},
			"offers": {"2": {"model": "Kanzai Shiro", "value": 8000, "class": "Street"}}}]})
	await wait_process_frames(2)
	assert_string_contains("\n".join(g.friends_lines()), "Kanzai Shiro")
	var accept: Array = g._rooms_box.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Accept"))
	assert_eq(accept.size(), 1)
	accept[0].pressed.emit()
	assert_eq(sent[-1].t, "accept_stake")
	assert_eq(sent[-1].car.model, "vortek_stinger_gt")
	_on("pink")
	await wait_process_frames(2)
	assert_true(g._rooms_box.find_children("*", "Button", true, false).any(func(b): return b.text.begins_with("Give up")))


## Classes go by power for weight: everyday cars race in Street, factory supercars never do.
func test_factory_cars_race_in_the_right_class():
	for m in CarCatalog.all():
		var c := Ghost.car_class(CarBuild.stock(m).to_spec())
		if m.price <= 10000:
			assert_eq(c, "Street", m.id)
		if m.category in ["Supercar", "Hypercar"]:
			assert_eq(c, "Open", m.id)


func test_race_screen_tells_how_the_stake_ended():
	_on("bet")
	Net.transport = func(_m): pass
	Net.receive({"t": "welcome", "id": 5.0, "server": "srv"})
	var car := NetProtocol.spec_to_dict(Session.build.to_spec())
	Net.receive({"t": "race", "race_id": 1.0, "label": "x", "seed": 1.0, "lanes": [
		{"name": "Ana", "peer": 5.0, "profile": "", "car": car}, {"name": "Bo", "peer": 9.0, "profile": "", "car": car}]})
	var scene = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.scene_changer = func(_p): pass
	Net.receive({"t": "stake_result", "id": "s1", "winner": "Ana", "car": {}})
	scene._read_net_messages()
	assert_string_contains(scene.hud.watch_text, "won the bet")
