extends GutTest

const DT := 1.0 / 120.0
const STOCK := "res://data/cars/vortek_stinger_gt.tres"


func _car() -> Dictionary:
	return NetProtocol.spec_to_dict(load(STOCK))


func _def(lanes: Array) -> Dictionary:
	return {"t": "race", "race_id": 4, "label": "Heads-up", "seed": 77, "lanes": lanes}


func _me(peer := 2) -> Dictionary:
	return {"name": "Me", "peer": peer, "profile": "", "car": _car()}


func _ai(id := "regular") -> Dictionary:
	return {"name": id, "peer": 0, "profile": id, "car": NetProtocol.spec_to_dict(AiProfile.get_profile(id).build().to_spec())}


func _remote() -> Dictionary:
	return {"name": "Bo", "peer": 9, "profile": "", "car": _car()}


## Steps the race with a bot for the human until `cond` or `max_s`; returns all outgoing messages.
func _run(nr: NetRace, bot: NetBot, cond: Callable, max_s: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var t := 0.0
	while t < max_s and not cond.call():
		var lane: DragRun = nr.lanes[nr.my_lane] if nr.my_lane >= 0 else null
		nr.step(bot.input_for(lane) if lane != null else RunInput.make(0.0, false), DT)
		out.append_array(nr.take_outgoing())
		t += DT
	return out


func _of_type(msgs: Array[Dictionary], t: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in msgs:
		if m.t == t:
			out.append(m)
	return out


func test_lanes_built_from_def():
	var nr := NetRace.new(_def([_ai(), _me(), _remote()]), 2)
	assert_eq(nr.race_id, 4)
	assert_eq(nr.lanes.size(), 3)
	assert_eq(nr.my_lane, 1)
	assert_true(nr.lanes[2] is RemoteRun)
	assert_false(nr.lanes[0] is RemoteRun)
	assert_eq(nr.names, ["regular", "Me", "Bo"] as Array[String])
	var watcher := NetRace.new(_def([_ai(), _remote()]), 2)
	assert_eq(watcher.my_lane, -1)


func test_staged_sent_once():
	var nr := NetRace.new(_def([_me(), _ai()]), 2)
	var out := _run(nr, NetBot.new(), func(): return false, 5.0)
	var staged := _of_type(out, "staged")
	assert_eq(staged.size(), 1)
	assert_eq(staged[0].race_id, 4)


func test_tree_arms_and_bot_finishes():
	var nr := NetRace.new(_def([_me(), _ai()]), 2)
	var bot := NetBot.new()
	var out := _run(nr, bot, func(): return nr.lanes[0].phase == DragRun.Phase.STAGED, 5.0)
	nr.on_tree(0.8, [])
	out.append_array(_run(nr, bot, func(): return nr.lanes[0].phase == DragRun.Phase.FINISHED, 30.0))
	out.append_array(_run(nr, bot, func(): return false, 0.5))
	var results := _of_type(out, "result")
	assert_eq(results.size(), 1)
	var r: Dictionary = results[0]
	assert_false(r.dnf)
	assert_false(r.red_light)
	assert_between(float(r.et), 12.6, 13.2)
	assert_between(float(r.rt), 0.6, 0.8)
	assert_eq(NetProtocol.check_result(r), "")
	assert_eq(nr.lanes[1].phase, DragRun.Phase.FINISHED, "AI lane raced too")


func test_not_staged_at_tree_is_out():
	var nr := NetRace.new(_def([_me(), _ai()]), 2)
	var bot := NetBot.new()
	bot.stage = false
	var out := _run(nr, bot, func(): return false, 1.0)
	nr.on_tree(0.8, [0])
	out.append_array(_run(nr, bot, func(): return false, 0.1))
	assert_eq(nr.lanes[0].disqualified_reason, "Didn't stage")
	var results := _of_type(out, "result")
	assert_eq(results.size(), 1)
	assert_true(results[0].dnf)


func test_forfeit_sends_dnf():
	var nr := NetRace.new(_def([_me(), _ai()]), 2)
	var out := _run(nr, NetBot.new(), func(): return false, 1.0)
	nr.forfeit()
	out.append_array(_run(nr, NetBot.new(), func(): return false, 0.1))
	var results := _of_type(out, "result")
	assert_eq(results.size(), 1)
	assert_true(results[0].dnf)
	assert_eq(results[0].reason, "Forfeit")


func test_remote_lane_follows_snapshots():
	var nr := NetRace.new(_def([_me(), _remote()]), 2)
	nr.on_state(1, {"f": 10.0, "v": 20.0, "w": 21.0, "sp": true, "n": false, "p": DragRun.Phase.RUNNING})
	for i in 12:
		nr.step(RunInput.make(0.0, false), DT)
	assert_almost_eq(nr.lanes[1].front_m, 12.0, 0.01)
	assert_true(nr.lanes[1].car.wheelspin)
	nr.on_state(1, {"f": 402.4, "v": 40.0, "w": 40.0, "sp": false, "n": false, "p": DragRun.Phase.FINISHED})
	for i in 120:
		nr.step(RunInput.make(0.0, false), DT)
	assert_lt(nr.lanes[1].car.speed_mps, 40.0, "coasting slows down")
	assert_gt(nr.lanes[1].front_m, 402.4)


func test_bad_snapshot_ignored():
	var nr := NetRace.new(_def([_me(), _remote()]), 2)
	nr.on_state(1, {"f": "far", "v": 20.0})
	nr.on_state(0, {"f": 50.0, "v": 1.0, "w": 1.0, "sp": false, "n": false, "p": 3})
	nr.on_state(7, {"f": 50.0})
	assert_eq(nr.lanes[1].front_m, DragRun.START_FRONT_M)
	assert_eq(nr.lanes[0].front_m, DragRun.START_FRONT_M, "own lane never moved by the network")


func test_state_every_6_ticks():
	var nr := NetRace.new(_def([_me(), _ai()]), 2)
	var out := _run(nr, NetBot.new(), func(): return false, 1.0)
	assert_eq(_of_type(out, "state").size(), 20)
	assert_true(_of_type(out, "state")[0].s.has("f"))


func test_ai_lane_matches_server_sim():
	var nr := NetRace.new(_def([_me(), _ai("pro")]), 2)
	var bot := NetBot.new()
	_run(nr, bot, func(): return nr.lanes[0].phase == DragRun.Phase.STAGED, 5.0)
	nr.on_tree(1.0, [])
	_run(nr, bot, func(): return nr.lanes[1].phase == DragRun.Phase.FINISHED, 30.0)
	var specs: Array[CarSpec] = [AiProfile.get_profile("pro").build().to_spec()]
	var profiles: Array[AiProfile] = [AiProfile.get_profile("pro")]
	var server := AiDriver.simulate(specs, profiles, 77, ChristmasTree.TreeType.PRO, [1])
	var a := RaceRules.entry_for(nr.lanes[1], 1)
	var b := RaceRules.entry_for(server.lanes[0], 0)
	assert_almost_eq(a.total_s, b.total_s, 0.005)
