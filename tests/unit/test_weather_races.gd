extends GutTest

const GARAGE := "res://src/garage/garage.tscn"
const RACE := "res://src/race/race.tscn"
const SAVE := "user://test_weather_races.json"

var changed_to: Array[String] = []


func before_each():
	Session.save_path = SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.conditions = Conditions.standard()
	Session.event = null
	changed_to.clear()


func after_each():
	Session.conditions = Conditions.standard()
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func _garage() -> Node:
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(path: String): changed_to.append(path)
	return g


func _hot() -> Conditions:
	var c := Conditions.standard()
	c.air_c = 35.0
	c.humidity_pct = 90.0
	c.altitude_m = 1200.0
	return c


func test_standard_by_default():
	Session.reset_to_stock()
	assert_eq(Conditions.new().to_dict(), Session.conditions.to_dict())


func test_next_night_changes_and_saves():
	var g := _garage()
	g.next_night(77)
	var rolled := Session.conditions.to_dict()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	assert_eq(rolled, Conditions.roll(rng).to_dict())
	Session.conditions = Conditions.standard()
	Session.load_build()
	assert_eq(Session.conditions.to_dict(), rolled, "saved with the build")
	g.select_tab("race")
	assert_has(g.race_lines(), "Tonight: " + Session.conditions.summary())


func test_wet_refuses_legal_events():
	Session.conditions.wet = true
	var g := _garage()
	g.start_bracket()
	g.start_heads_up("rookie")
	assert_eq(changed_to.size(), 0)
	assert_null(Session.event)
	assert_eq(g.race_message, "Rained out - legal events need a dry night")
	g.start_wide()
	assert_eq(changed_to, [RACE] as Array[String], "street racing goes on in the wet")
	assert_false(Session.event.conditions.prepped)
	assert_true(Session.event.conditions.wet)


func test_legal_event_uses_prepped_conditions():
	Session.conditions = _hot()
	var g := _garage()
	g.start_bracket()
	assert_true(Session.event.conditions.prepped)
	assert_eq(Session.event.conditions.air_c, 35.0)


func test_event_ai_sim_uses_conditions():
	var p := AiProfile.get_profile("veteran")
	var ev := RaceEvent.bracket([RaceEvent.ai_entrant(p), RaceEvent.ai_entrant(AiProfile.get_profile("rookie"))], 3)
	var std := ev.race_spec(0)
	ev.conditions = _hot()
	var hot := ev.race_spec(0)
	assert_lt(hot.torque_at(4000.0), std.torque_at(4000.0))
	assert_eq(ev.entrant_spec(0).torque_at(4000.0), std.torque_at(4000.0), "entrant spec stays raw")


func test_race_scene_applies_conditions():
	Session.conditions = _hot()
	var scene = add_child_autofree(load(RACE).instantiate())
	scene.scene_changer = func(path: String): changed_to.append(path)
	var raw := Session.build.to_spec()
	assert_lt(scene.run.car.spec.torque_at(4000.0), raw.torque_at(4000.0))
	Session.event = RaceEvent.wide([RaceEvent.human_entrant("You", Session.build),
		RaceEvent.ai_entrant(AiProfile.get_profile("rookie"))], 2)
	Session.event.conditions = _hot().street()
	var ev_scene = add_child_autofree(load(RACE).instantiate())
	ev_scene.scene_changer = func(path: String): changed_to.append(path)
	for lane in ev_scene.race.lanes:
		assert_almost_eq(lane.car.spec.tyre_grip, Session.build.to_spec().tyre_grip * 0.88, 0.01)


func test_dyno_tonight_line():
	Session.conditions = _hot()
	var g := _garage()
	g.select_tab("dyno")
	assert_true(g.dyno_text().contains("tonight"), g.dyno_text())
