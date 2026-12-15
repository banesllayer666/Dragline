extends GutTest
## The friends ladder (best quarter-mile per player and class) and racing recorded ghosts.

const STOCK := "res://data/cars/vortek_stinger_gt.tres"
const HALL := "user://test_hall.json"


func before_each():
	Session.career = null
	Session.event = null
	Session.ghost = {}
	Session.reset_to_stock()
	Net.own_best = Hall.new("user://test_ghosts.json")


func after_each():
	Net.disconnect_from_server()
	Net.transport = Callable()
	Net.own_best = Hall.new("")
	Session.ghost = {}
	Session.event = null
	Session.reset_to_stock()
	for p in [HALL, "user://test_ghosts.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## A complete pass by an AI driver in `spec`.
func _ai_pass(spec: CarSpec, driver := "veteran", seed := 1) -> DragRun:
	var run := DragRun.new(spec, ChristmasTree.TreeType.PRO, seed)
	var d := AiDriver.new(AiProfile.get_profile(driver), seed)
	var guard := 0
	while run.phase != DragRun.Phase.FINISHED and guard < 6000:
		run.step(d.input_for(run), 1.0 / 120.0)
		guard += 1
	return run


func _entry(et_offset := 0.0) -> Dictionary:
	var e := Ghost.from_run(_ai_pass(load(STOCK)), Livery.random_for(3))
	e.et = float(e.et) + et_offset
	return e


func test_classes_by_power_to_weight():
	var s: CarSpec = load(STOCK).duplicate(true)
	assert_eq(Ghost.car_class(s), "Street")
	s.nos_hp = 350.0
	assert_eq(Ghost.car_class(s), "Sport")
	s.mass_kg = 900.0
	assert_eq(Ghost.car_class(s), "Open")


func test_a_run_becomes_a_ghost_and_survives_the_wire():
	var run := _ai_pass(load(STOCK))
	var e := Ghost.from_run(run, Livery.random_for(3))
	assert_almost_eq(float(e.et), run.timeslip.et_s(), 0.0001)
	var back := Ghost.clean(_wire(e))
	assert_false(back.is_empty())
	assert_almost_eq(float(back.et), float(e.et), 0.001)
	assert_eq(back.look, Livery.random_for(3).to_dict())
	assert_gt(back.d.size(), 200)


func test_damaged_ghosts_are_refused():
	for k in ["et", "rt", "mph", "car", "d", "v"]:
		var e := _entry()
		e.erase(k)
		assert_true(Ghost.clean(e).is_empty(), k)
	var e := _entry()
	e.d[5] = "x"
	assert_true(Ghost.clean(e).is_empty())
	e = _entry()
	e.d[50] = 0.0
	assert_true(Ghost.clean(e).is_empty(), "going backwards")
	e = _entry()
	e.d = []
	assert_true(Ghost.clean(e).is_empty())
	assert_true(Ghost.clean(7).is_empty())


func test_incomplete_runs_make_no_ghost():
	var run := DragRun.new(load(STOCK), ChristmasTree.TreeType.PRO, 1)
	assert_true(Ghost.from_run(run, Livery.new()).is_empty())


func test_hall_keeps_each_players_best_per_class():
	var h := Hall.new("")
	assert_true(h.submit("Ana", _entry()))
	assert_false(h.submit("ana", _entry(0.5)), "slower")
	assert_true(h.submit("Ana", _entry(-0.1)))
	assert_true(h.submit("Bo", _entry(-0.3)))
	var top: Array = h.ladder().Street
	assert_eq(top.map(func(r): return r.name), ["Bo", "Ana"])
	assert_false(h.ladder().has("Open"))
	assert_false(h.run_of("ANA", "Street").is_empty())
	assert_true(h.run_of("Ana", "Open").is_empty())


func test_hall_is_saved_and_survives_damage():
	var h := Hall.new(HALL)
	h.submit("Ana", _entry())
	assert_eq(Hall.new(HALL).ladder().Street.size(), 1)
	var f := FileAccess.open(HALL, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	assert_eq(Hall.new(HALL).ladder(), {})
	assert_true(FileAccess.file_exists(HALL + ".bad"), "the damaged file is kept")
	DirAccess.remove_absolute(HALL + ".bad")


func _lobby() -> Lobby:
	var lb := Lobby.new("k", Hall.new(""))
	for p in [1, 2]:
		lb.handle(p, {"t": "hello", "name": ["", "Ana", "Bo"][p], "key": "k", "version": NetProtocol.VERSION})
	lb.outbox.clear()
	return lb


func test_server_takes_runs_and_tells_everyone():
	var lb := _lobby()
	lb.handle(1, {"t": "post_run", "run": _entry()})
	var ladders := lb.outbox.filter(func(o): return o.msg.t == "ladder")
	assert_eq(ladders.size(), 2)
	assert_eq(ladders[0].msg.classes.Street[0].name, "Ana")
	assert_false(ladders[0].msg.classes.Street[0].has("d"), "the list carries no samples")
	lb.outbox.clear()
	lb.handle(2, {"t": "get_ghost", "name": "Ana", "class": "Street"})
	assert_eq(lb.outbox[0].msg.t, "ghost")
	assert_eq(lb.outbox[0].msg.run.name, "Ana")
	lb.handle(2, {"t": "get_ghost", "name": "Nobody", "class": "Street"})
	assert_eq(lb.outbox[-1].msg.t, "error")
	lb.handle(2, {"t": "get_ghost", "name": 5})


func test_server_refuses_impossible_times():
	var lb := _lobby()
	lb.handle(1, {"t": "post_run", "run": _entry(-5.0)})
	assert_eq(lb.hall.ladder(), {})
	lb.handle(1, {"t": "post_run", "run": "x"})
	assert_eq(lb.hall.ladder(), {})


func test_newcomers_get_the_ladder():
	var lb := _lobby()
	lb.handle(1, {"t": "post_run", "run": _entry()})
	lb.outbox.clear()
	lb.handle(3, {"t": "hello", "name": "Cy", "key": "k", "version": NetProtocol.VERSION})
	assert_true(lb.outbox.any(func(o): return o.to == 3 and o.msg.t == "ladder" and o.msg.classes.Street.size() == 1))


func test_ghost_run_repeats_the_recorded_pass():
	var e := _entry()
	var g := GhostRun.new(load(STOCK), e)
	var tree := ChristmasTree.new(ChristmasTree.TreeType.PRO, 1.0)
	g.tree = tree
	var t60 := -1.0
	var crossed := -1.0
	while g.phase != DragRun.Phase.FINISHED and g.time_s < 30.0:
		g.step(RunInput.make(1.0, false), 1.0 / 120.0)
		if crossed < 0.0 and g.front_m >= Timeslip.QUARTER_M:
			crossed = g.time_s
	assert_almost_eq(crossed, tree.green_time_s() + float(e.rt) + float(e.et), 0.06)
	assert_almost_eq(g.car.speed_mps * Timeslip.MPS_TO_MPH, float(e.mph), 4.0)


func _race_scene() -> Node:
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.set_physics_process(false)
	scene.scene_changer = func(_p): pass
	return scene


func _drive(scene: Node, driver: String) -> void:
	var d := AiDriver.new(AiProfile.get_profile(driver), 3)
	scene.human_input_override = func(r): return d.input_for(r)
	var guard := 0
	while not scene._human_done and guard < 6000:
		scene._step_solo()
		scene._update_views()
		guard += 1


func test_racing_a_ghost_in_the_race_scene():
	var e := _entry()
	e.name = "Ana"
	Session.ghost = e
	for id in ["et_slick", "race_heads", "stroker_58"]:
		Session.build.install(PartCatalog.get_part(id))
	var scene := _race_scene()
	assert_eq(scene.lane_views.size(), 2)
	assert_eq(scene.lane_views[1].label, "Ana's ghost")
	assert_eq(scene.lane_views[1].livery.to_dict(), Livery.random_for(3).to_dict())
	_drive(scene, "champ")
	assert_gt(scene.lane_views[1].position.x, 5000.0, "the ghost really ran")
	assert_string_contains(scene.hud.watch_text, "You beat Ana's ghost")
	scene.restart()
	assert_eq(scene.lane_views.size(), 2, "run it again")


func test_losing_to_a_ghost():
	var e := _entry(-3.0)
	e.name = "Ana"
	Session.ghost = e
	var scene := _race_scene()
	_drive(scene, "rookie")
	assert_string_contains(scene.hud.watch_text, "Ana's ghost won")


func test_own_best_is_kept_and_posted_online():
	var sent: Array[Dictionary] = []
	Net.transport = func(m): sent.append(m)
	Net.receive({"t": "welcome", "id": 5.0})
	sent.clear()
	_drive(_race_scene(), "veteran")
	assert_false(Net.own_best.run_of("You", "Street").is_empty())
	assert_true(sent.any(func(m): return m.t == "post_run"))


func test_a_contracted_drivers_or_short_run_is_not_posted():
	var sent: Array[Dictionary] = []
	Net.transport = func(m): sent.append(m)
	Net.receive({"t": "welcome", "id": 5.0})
	sent.clear()
	var run := DragRun.new(load(STOCK), ChristmasTree.TreeType.PRO, 1)
	run.finish_m = Timeslip.EIGHTH_M
	Net.post_run(run)
	assert_true(sent.is_empty())


func test_friends_tab_shows_the_ladder_and_starts_a_ghost_race():
	Net.transport = func(_m): pass
	Net.receive({"t": "welcome", "id": 5.0})
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	var went: Array = []
	g.scene_changer = func(p): went.append(p)
	g.select_tab("friends")
	Net.receive({"t": "ladder", "classes": {"Street": [{"name": "Ana", "et": 13.1, "mph": 105.0, "car": "Vortek Stinger GT"}]}})
	await wait_process_frames(2)
	var found: Array = g._ladder_box.find_children("*", "Button", true, false).filter(func(b): return b.text.contains("Ana"))
	assert_eq(found.size(), 1)
	found[0].pressed.emit()
	var e := _entry()
	e.name = "Ana"
	Net.receive({"t": "ghost", "run": _wire(e)})
	await wait_process_frames(2)
	assert_eq(went.size(), 1)
	assert_eq(Session.ghost.name, "Ana")


func test_other_races_have_no_ghost():
	Session.ghost = _entry()
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	g.start_race()
	assert_true(Session.ghost.is_empty())


## A ghost through JSON and back, as on a real connection.
func _wire(e: Dictionary) -> Dictionary:
	return NetProtocol.decode(NetProtocol.encode({"t": "ghost", "run": e})).run
