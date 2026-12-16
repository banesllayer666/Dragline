extends GutTest
## Regression tests for the stage-4 final review findings.

const RACE := "res://src/race/race.tscn"
const GARAGE := "res://src/garage/garage.tscn"
const SAVE := "user://test_stage4_fixes.json"
const STOCK := "res://data/cars/vortek_stinger_gt.tres"

var changed_to: Array[String] = []
var sent: Array[Dictionary] = []


func before_each():
	Session.save_path = SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.event = null
	Net.disconnect_from_server()
	Net.last_error = ""
	sent.clear()
	changed_to.clear()


func after_each():
	Engine.time_scale = 1.0
	Net.disconnect_from_server()
	Net.last_error = ""
	Net.transport = Callable()
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func _heads_up(lb: Loopback, names: Array, format := "heads_up", size := 2) -> void:
	for i in names.size():
		lb.join(i + 1, names[i])
	lb.send(1, {"t": "create_room", "format": format, "size": size})
	for i in range(1, names.size()):
		lb.send(i + 1, {"t": "join_room", "room": lb.room().id})
	lb.send(1, {"t": "start_room"})


func _row(res: Dictionary, name: String) -> Dictionary:
	for r in res.rows:
		if r.name == name:
			return r
	return {}


func _staged(lb: Loopback, peer: int) -> bool:
	var r = lb.clients[peer].race
	return r != null and r.my_run().phase == DragRun.Phase.STAGED


# --- 1 / 8: DNFs and leavers before the tree don't stall the room ---

func test_forfeit_while_staged_does_not_stall():
	var lb := Loopback.new(2)
	_heads_up(lb, ["Ana", "Bo"])
	assert_true(lb.run_until(func(): return _staged(lb, 1), 10.0))
	lb.clients[1].race.forfeit()
	assert_true(lb.run_until(func(): return lb.is_done(2), 25.0), "no 40 s wait for a result already sent")
	assert_eq(_row(lb.last_results(2), "Ana").text, "Forfeit")
	assert_eq(lb.last_results(2).champion, "Bo")


func test_disconnect_after_staging_does_not_stall():
	var lb := Loopback.new(2)
	_heads_up(lb, ["Ana", "Bo", "Cy"], "wide", 3)
	lb.clients[3].bot.stage = false  # Cy holds back so Bo leaves while the room is still staging
	assert_true(lb.run_until(func(): return lb.room()._ready.has(1), 10.0))
	lb.drop(2)
	lb.clients[3].bot.stage = true
	assert_true(lb.run_until(func(): return lb.is_done(1), 25.0))
	assert_eq(_row(lb.last_results(1), "Bo").text, "Disconnected")


func test_forfeit_before_staging_lets_tree_start_without_timeout():
	var lb := Loopback.new(2)
	_heads_up(lb, ["Ana", "Bo"])
	lb.run_until(func(): return false, 0.5)
	lb.clients[1].race.forfeit()
	assert_true(lb.run_until(func(): return lb.is_done(2), 22.0), "tree starts when Bo stages, not 10 s later")
	assert_eq(_row(lb.last_results(2), "Ana").text, "Forfeit")


# --- 2: a race starting while the player is in an offline race scene ---

func test_offline_race_scene_switches_when_room_starts():
	Net.transport = func(m): sent.append(m)
	var scene = add_child_autofree(load(RACE).instantiate())
	scene.scene_changer = func(path: String): changed_to.append(path)
	assert_false(scene.is_online_mode())
	Net.receive({"t": "race", "race_id": 1.0, "label": "Heads-up", "seed": 1.0, "lanes": [{}]})
	await wait_physics_frames(2)
	assert_eq(changed_to, [RACE] as Array[String])


func test_new_race_drops_stale_queue():
	Net.receive({"t": "race", "race_id": 1.0, "lanes": [{}]})
	Net.receive({"t": "tree", "race_id": 1.0, "delay_s": 0.7, "out": []})
	Net.receive({"t": "results", "race_id": 1.0, "rows": [], "status": "next"})
	Net.receive({"t": "race", "race_id": 2.0, "lanes": [{}]})
	var q := Net.take_race_messages()
	assert_eq(q.size(), 1)
	assert_eq(q[0].race_id, 2.0)


# --- 3: the car is re-sent when the build changes while online ---

func test_build_change_resends_car_when_online():
	Net.transport = func(m): sent.append(m)
	Net.receive({"t": "welcome", "id": 3.0})
	sent.clear()
	var garage = add_child_autofree(load(GARAGE).instantiate())
	garage.scene_changer = func(path: String): changed_to.append(path)
	garage.set_tune("final_drive", 4.1)
	assert_eq(sent.map(func(m): return m.t), ["set_car"])
	assert_almost_eq(NetProtocol.spec_from_dict(sent[0].car).final_drive, 4.1, 0.001)


func test_build_change_offline_sends_nothing():
	Net.transport = func(m): sent.append(m)
	var garage = add_child_autofree(load(GARAGE).instantiate())
	garage.scene_changer = func(path: String): changed_to.append(path)
	garage.set_tune("final_drive", 4.1)
	assert_eq(sent.size(), 0)


# --- 4: non-string key / version ---

func test_hello_with_number_key_or_version_refused():
	var lobby := Lobby.new("k")
	lobby.handle(1, {"t": "hello", "name": "Ana", "key": 5, "version": NetProtocol.VERSION})
	lobby.handle(2, {"t": "hello", "name": "Bo", "key": "k", "version": 4})
	lobby.handle(3, {"t": "hello", "name": "Cy", "key": "k", "version": NetProtocol.VERSION})
	assert_eq(lobby.kick, [1, 2] as Array[int])
	assert_true(lobby.players.has(3))


# --- 5: lost connection shown in the race scene ---

func test_lost_connection_shown_in_online_race():
	Net.transport = func(m): sent.append(m)
	Net.receive({"t": "welcome", "id": 5.0})
	var car := NetProtocol.spec_to_dict(load(STOCK))
	Net.receive({"t": "race", "race_id": 1.0, "label": "Heads-up", "seed": 1.0,
		"lanes": [{"name": "Me", "peer": 5.0, "profile": "", "car": car}, {"name": "Bo", "peer": 9.0, "profile": "", "car": car}]})
	var scene = add_child_autofree(load(RACE).instantiate())
	scene.scene_changer = func(path: String): changed_to.append(path)
	await wait_physics_frames(2)
	assert_false(scene.timeslip_panel.visible)
	Net.disconnect_from_server()
	Net.last_error = "Disconnected from the server"
	await wait_physics_frames(2)
	assert_true(scene.timeslip_panel.visible)
	assert_true("\n".join(scene.timeslip_panel.lines()).contains("Disconnected from the server"))


func test_result_with_text_dnf_before_tree_ignored():
	var lb := Loopback.new(2)
	_heads_up(lb, ["Ana", "Bo"])
	lb.tick()
	var room := lb.room()
	lb.send(1, {"t": "result", "race_id": room.race_id, "dnf": "yes", "red_light": false})
	assert_eq(room.phase, NetRoom.Phase.STAGING)
	assert_false(room._entries.has(0))
