extends GutTest

const RACE := "res://src/race/race.tscn"
const GARAGE := "res://src/garage/garage.tscn"
const SAVE := "user://test_online_race.json"
const STOCK := "res://data/cars/vortek_stinger_gt.tres"

var changed_to: Array[String] = []
var sent: Array[Dictionary] = []


func before_each():
	Session.save_path = SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.event = null
	Net.disconnect_from_server()
	Net.transport = func(m): sent.append(m)
	Net.receive({"t": "welcome", "id": 5.0})
	sent.clear()
	changed_to.clear()
	Engine.time_scale = 8.0


func after_each():
	Engine.time_scale = 1.0
	Net.disconnect_from_server()
	Net.transport = Callable()
	Session.save_path = Session.DEFAULT_SAVE
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func _car() -> Dictionary:
	return NetProtocol.spec_to_dict(load(STOCK))


func _race_msg(race_id: int, lanes: Array) -> Dictionary:
	return {"t": "race", "race_id": float(race_id), "label": "Heads-up", "seed": 11.0, "lanes": lanes}


func _me() -> Dictionary:
	return {"name": "Me", "peer": 5.0, "profile": "", "car": _car()}


func _ai() -> Dictionary:
	return {"name": "Lou Marsh", "peer": 0.0, "profile": "regular", "car": _car()}


func _remote() -> Dictionary:
	return {"name": "Bo", "peer": 9.0, "profile": "", "car": _car()}


func _open(def: Dictionary) -> Node:
	Net.receive(def)
	var r = add_child_autofree(load(RACE).instantiate())
	r.scene_changer = func(path: String): changed_to.append(path)
	return r


func _types() -> Array:
	return sent.map(func(m): return m.t)


func _wait_until(cond: Callable, max_frames := 6000) -> bool:
	var guard := 0
	while not cond.call() and guard < max_frames:
		await wait_physics_frames(1)
		guard += 1
	return cond.call()


func _results(status: String, champion := "") -> Dictionary:
	return {"t": "results", "race_id": 1.0, "label": "Heads-up", "status": status, "champion": champion,
		"standings": [], "rows": [{"place": 1.0, "name": "Me", "text": "13.500"}, {"place": 2.0, "name": "Bo", "text": "Red light"}]}


func test_online_race_builds_lanes():
	var scene := _open(_race_msg(1, [_ai(), _me(), _remote()]))
	assert_true(scene.is_online_mode())
	assert_not_null(scene.net_race)
	assert_eq(scene.lane_views.size(), 3)
	assert_eq(scene.human_lane, 1)
	assert_eq(scene.lane_views[2].label, "Bo")
	assert_true(Net.pending_race.is_empty(), "the race scene took the race")
	assert_true(scene.buttons.tree.disabled)


func test_staged_and_result_sent():
	var scene := _open(_race_msg(1, [_me(), _ai()]))
	var bot := NetBot.new()
	scene.human_input_override = func(run: DragRun): return bot.input_for(run)
	assert_true(await _wait_until(func(): return _types().has("staged"), 1200))
	Net.receive({"t": "tree", "race_id": 1.0, "delay_s": 0.7, "out": []})
	assert_true(await _wait_until(func(): return _types().has("result")))
	var result: Dictionary = sent.filter(func(m): return m.t == "result")[0]
	assert_false(result.dnf)
	assert_true(_types().has("state"))
	assert_not_null(Session.last_log, "data log kept for the garage")


func test_results_footer_by_status():
	var scene := _open(_race_msg(1, [_me(), _remote()]))
	for case in [["next", "R - next race"], ["out", "Out! R - watch the rest"], ["watch", "R - next race"],
			["done", "Champion: Me   G - garage"]]:
		Net.receive(_results(case[0], "Me"))
		await wait_physics_frames(2)
		assert_true(scene.timeslip_panel.visible)
		var text := "\n".join(scene.timeslip_panel.lines())
		assert_true(text.contains(case[1]), "%s: %s" % [case[0], text])
		assert_true(text.contains("1. Me  13.500"), text)


func test_stale_results_ignored():
	var scene := _open(_race_msg(2, [_me(), _remote()]))
	Net.receive(_results("next"))  # race_id 1
	await wait_physics_frames(2)
	assert_false(scene.timeslip_panel.visible)


func test_r_forfeits_then_sends_next():
	var scene := _open(_race_msg(1, [_me(), _remote()]))
	await wait_physics_frames(2)
	scene.restart()
	assert_eq(scene.run.disqualified_reason, "Forfeit")
	await wait_physics_frames(2)
	assert_true(_types().has("result"))
	Net.receive(_results("next"))
	await wait_physics_frames(2)
	assert_eq(scene.buttons.restart.text, "R next")
	scene.restart()
	assert_eq(_types()[-1], "next")


func test_new_race_replaces_results():
	var scene := _open(_race_msg(1, [_me(), _remote()]))
	Net.receive(_results("next"))
	await wait_physics_frames(2)
	assert_true(scene.timeslip_panel.visible)
	Net.receive(_race_msg(2, [_remote(), _me(), _ai()]))
	await wait_physics_frames(2)
	assert_false(scene.timeslip_panel.visible)
	assert_eq(scene.net_race.race_id, 2)
	assert_eq(scene.lane_views.size(), 3)
	assert_eq(scene.human_lane, 1)


func test_spectator_follows_leader():
	var scene := _open(_race_msg(1, [_remote(), _ai()]))
	assert_eq(scene.net_race.my_lane, -1)
	Net.receive({"t": "state", "race_id": 1.0, "lane": 0.0, "s": {"f": 120.0, "v": 30.0, "w": 30.0, "sp": false, "n": false, "p": 3.0}})
	await wait_physics_frames(2)
	assert_eq(scene.focus_lane(), 0)
	assert_eq(scene.hud.run, scene.net_race.lanes[0])
	assert_gt(scene.camera.position.x, 100.0 * scene.PX_PER_M)


func test_garage_mid_race_forfeits_first():
	var scene := _open(_race_msg(1, [_me(), _remote()]))
	await wait_physics_frames(2)
	scene.go_to_garage()
	assert_true(_types().has("result"))
	assert_eq(changed_to, [GARAGE] as Array[String])


func test_solo_still_offline_without_net_race():
	Net.pending_race = {}
	var r = add_child_autofree(load(RACE).instantiate())
	assert_false(r.is_online_mode())
	assert_eq(r.lane_views.size(), 1)
