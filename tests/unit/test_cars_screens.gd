extends GutTest
## The CAR tab's car list and market, the RACE tab's stakes, and each lane drawing its own model.

var garage: Node


func _open() -> void:
	garage = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	garage.scene_changer = func(_p): pass


func before_each():
	Session.start_career("normal", 3)
	Session.career.money = 60000


func after_each():
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _buttons(box: Node) -> Array:
	var out := []
	for b in box.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion():
			out.append(b)
	return out


func test_buy_drive_and_sell_by_mouse():
	_open()
	garage.select_tab("car")
	var offer: Dictionary = Session.career.car_offers[0].duplicate(true)
	var buy: Array = _buttons(garage._cars_box).filter(func(b): return b.get_meta("offer", -1) == 0)
	buy[0].pressed.emit()
	assert_eq(garage.cars_message, "")
	assert_eq(Session.career.cars.size(), 1)
	_buttons(garage._cars_box).filter(func(b): return b.text == "Drive")[0].pressed.emit()
	assert_eq(Session.build.model.id, offer.car.model)
	garage.buy_car(0)
	assert_string_contains(garage.cars_message, "No free garage place")
	var sell: Button = _buttons(garage._cars_box).filter(func(b): return b.text.begins_with("Sell"))[0]
	sell.pressed.emit()
	sell.pressed.emit()  # it asks first
	assert_eq(Session.career.cars.size(), 0)


func test_sandbox_picks_any_model():
	Session.enter_sandbox()
	Session.reset_to_stock()
	_open()
	garage.select_tab("car")
	_buttons(garage._cars_box).filter(func(b): return b.text == "Kanzai Shiro")[0].pressed.emit()
	assert_eq(Session.build.model.id, "kanzai_shiro")
	assert_string_contains(garage.summary_lines()[0], "Kanzai Shiro")


func test_stake_picker_on_the_strip_and_on_the_street():
	_open()
	garage.select_venue("harlan_dragway")
	garage.select_tab("race")
	assert_true(garage._stake_pick.visible)
	garage.select_venue("mill_road")
	assert_true(garage._stake_pick.visible)
	garage.set_stake("bet:250")
	assert_string_contains(garage._odds_label.text, "win pays x")
	garage.set_stake("pink")
	assert_string_contains(garage._odds_label.text, "their car")


func test_bet_goes_with_the_race():
	_open()
	garage.select_venue("mill_road")
	garage.set_stake("bet:250")
	var rival: AiProfile = AiProfile.for_region("harlan")[0]
	assert_eq(garage.start_heads_up(rival.id), "")
	var st: Dictionary = Session.career.night.stake
	assert_eq(int(st.amount), 250)
	assert_between(float(st.odds), Career.ODDS_MIN, Career.ODDS_MAX)
	assert_eq(Session.career.money, 60000 - 300)


func test_refused_pink_slip_costs_nothing():
	_open()
	garage.select_venue("mill_road")
	garage.set_stake("pink")
	assert_string_contains(garage.start_heads_up(AiProfile.for_region("harlan")[0].id), "second car")
	assert_eq(Session.career.money, 60000)
	assert_true(Session.career.night.is_empty())


func test_a_bet_counts_at_the_strip_too():
	_open()
	garage.select_venue("harlan_dragway")
	var id: String = Session.career.world.callout_targets("harlan", [])[0]
	garage.set_stake("pink")
	assert_string_contains(garage.start_heads_up(id), "second car", "not with your only car")
	garage.set_stake("bet:100")
	assert_eq(garage.start_heads_up(id), "")
	assert_eq(int(Session.career.night.stake.amount), 100)


func test_opponent_choice_survives_a_refresh():
	_open()
	garage.select_venue("mill_road")
	garage.select_tab("race")
	garage._opponent.select(2)
	var id = garage._opponent.get_item_metadata(2)
	garage._refresh()
	assert_eq(garage._opponent.get_item_metadata(garage._opponent.selected), id)


func test_each_lane_draws_its_own_model():
	Session.build = CarBuild.stock(CarCatalog.get_model("kanzai_shiro"))
	var rival: AiProfile = AiProfile.for_region("harlan")[0]
	Session.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(rival), 1)
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	await wait_physics_frames(2)
	assert_eq(scene.car_view.model_id, "kanzai_shiro")
	var others: Array = scene.lane_views.filter(func(v): return v != scene.car_view)
	assert_eq(others[0].model_id, "vortek_stinger_gt")


func test_models_without_art_have_their_own_shape():
	var roofs := {}
	for id in ["vortek_hauler", "brennwald_kurz", "vortek_stinger_gt", "kanzai_shiro"]:
		var v: CarView = add_child_autofree(CarView.new())
		v.model_id = id
		roofs[str(v.silhouette()[1])] = true
	assert_eq(roofs.size(), 4)
