extends GutTest
## Regressions found by the cars and pink-slips review, played through the real scenes.

const SHIRO := "res://data/cars/kanzai_shiro.tres"

var rival: AiProfile
var changed_to: Array = []


func before_each():
	Session.start_career("normal", 3)
	Session.career.money = 60000
	Session.career.tools.append("bay_3")
	Session.career.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new()))
	rival = AiProfile.for_region("harlan")[0]
	changed_to = []


func after_each():
	Net.disconnect_from_server()
	Net.transport = Callable()
	Net.rooms = []
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _garage() -> Node:
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	return g


## A driver who never jumps the light nor misses a shift.
func _perfect() -> AiDriver:
	var p := AiProfile.new()
	p.reaction_mean_s = 0.05
	p.reaction_spread_s = 0.0
	p.shift_error_rpm = 0.0
	return AiDriver.new(p, 1)


## Tonight's pink-slip race in the real race scene, with you in a far quicker car.
func _pink_race() -> Node:
	for id in ["stroker_58", "race_heads", "race_fuel", "et_slick", "t61_turbo"]:
		Session.build.install(PartCatalog.get_part(id))
	Session.build.tune.boost_psi = 8.0
	assert_eq(Session.career.start_night("heads_up", "mill_road", rival.id, {"type": "pink"}), "")
	Session.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(rival), 1)
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.set_physics_process(false)
	scene.scene_changer = func(p): changed_to.append(p)
	var d := _perfect()
	scene.human_input_override = func(r): return d.input_for(r)
	return scene


## Drives until you cross the line; the rival is still on the strip.
func _until_you_finish(scene: Node) -> void:
	var guard := 0
	while scene.run.phase != DragRun.Phase.FINISHED and guard < 120 * 40:
		scene._step_event()
		guard += 1
	assert_false(scene.race.is_finished(), "the rival is still racing")


func test_leaving_after_you_cross_the_line_first_keeps_the_win():
	var scene := _pink_race()
	_until_you_finish(scene)
	scene.go_to_garage()
	assert_eq(changed_to.size(), 1)
	assert_eq(Session.build.model.id, "vortek_stinger_gt")
	assert_eq(Session.career.cars.size(), 2, "won the rival's car")


func test_closing_the_window_after_you_finish_keeps_the_win():
	var scene := _pink_race()
	_until_you_finish(scene)
	scene.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_true(Session.load_career())
	assert_eq(Session.career.cars.size(), 2)
	assert_true(Session.career.night.is_empty())


func test_leaving_before_you_finish_still_loses():
	var scene := _pink_race()
	for i in 200:
		scene._step_event()
	scene.go_to_garage()
	_garage()
	assert_eq(Session.build.model.id, "kanzai_shiro")
	assert_eq(Session.career.cars.size(), 0)


func test_no_stakes_while_in_a_friends_room():
	var g := _garage()
	g.select_venue("mill_road")
	g.set_stake("bet:100")
	Net.my_id = 5
	Net.rooms = [{"id": 1, "members": [5]}]
	assert_string_contains(g.start_heads_up(rival.id), "friends room")
	assert_eq(Session.career.money, 60000)
	Net.rooms = []
	assert_eq(g.start_heads_up(rival.id), "")


func test_the_shift_light_does_not_move_the_odds():
	var g := _garage()
	g.select_venue("mill_road")
	var before: float = g.odds_against(rival)
	Session.build.tune.shift_light_rpm = 3000.0
	assert_almost_eq(g.odds_against(rival), before, 0.001)


func test_odds_use_the_driver_you_send():
	var g := _garage()
	g.select_venue("mill_road")
	var own: float = g.my_best_et()
	Session.career.contracts.append({"id": AiProfile.for_region("harlan")[0].id, "loyalty": 60})
	Session.driver_id = Session.career.contracts[0].id
	assert_ne(g.my_best_et(), own)


func test_taking_stock_parts_off_never_raises_the_value():
	var b := CarBuild.stock(CarCatalog.get_model("vortek_stinger_gt"))
	var whole := Career.car_value(b)
	b.wear["nos"] = 100.0
	var worn := Career.car_value(b)
	b.remove("nos")
	assert_lte(Career.car_value(b), worn, "a missing part counts at least as a worn-out one (a new one and its fitting)")
	assert_lt(Career.car_value(b), whole)


func test_friends_server_hears_about_the_lost_car():
	var sent: Array[Dictionary] = []
	var scene := _pink_race()
	for i in 5:
		scene._step_event()
	Net.transport = func(m): sent.append(m)
	Net.receive({"t": "welcome", "id": 5.0})
	assert_eq(Net.state, Net.State.ONLINE)
	Session.event.report([1, 0])
	scene._settle_if_career(Session.event)
	assert_eq(Session.build.model.id, "kanzai_shiro")
	assert_false(sent.is_empty())
	if not sent.is_empty():
		assert_eq(sent[-1].car.display_name, "Kanzai Shiro")


func test_career_over_says_why():
	Session.career.over = true
	Session.career.cars.clear()
	Session.career.over_why = "car"
	var g := _garage()
	assert_string_contains("\n".join(g.career_lines()), "last car")
	assert_eq(Career.from_dict(JSON.parse_string(JSON.stringify(Session.career.to_dict()))).over_why, "car")


func test_pink_refusal_says_everything_you_need():
	Session.career.cars.clear()
	Session.career.tools.clear()
	var why := Session.career.stake_refusal({"type": "pink"}, "mill_road", rival, Session.build)
	assert_string_contains(why, "second car")
	assert_string_contains(why, "bay")


func test_shop_tools_fit_the_tab():
	var g := _garage()
	g.select_tab("shop")
	g.show_section("shop", "tools")
	await wait_process_frames(3)
	for b in g._shop_box.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion() and b.is_visible_in_tree():
			assert_lte(b.get_global_rect().end.x, g._shop_box.get_parent().get_global_rect().end.x + 1.0, b.text)


func test_online_lane_draws_the_friends_model():
	Session.career = null
	Net.transport = func(_m): pass
	Net.receive({"t": "welcome", "id": 5.0})
	var car := NetProtocol.spec_to_dict(load("res://data/cars/vortek_stinger_gt.tres"))
	var theirs := NetProtocol.spec_to_dict(load(SHIRO))
	Net.receive({"t": "race", "race_id": 1.0, "label": "x", "seed": 1.0, "lanes": [
		{"name": "Me", "peer": 5.0, "profile": "", "car": car}, {"name": "Bo", "peer": 9.0, "profile": "", "car": theirs}]})
	var scene = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.scene_changer = func(_p): pass
	assert_eq(scene.lane_views[1].model_id, "kanzai_shiro")
