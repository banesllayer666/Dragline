extends GutTest
## After a race from a meet: back to the meet for another (the night goes on, and the next event pays less), or home,
## where the day ends. Not from a test drive, a lesson or online, and in a career only while the night lasts.

var changed_to: Array = []
var rival: AiProfile


func before_each():
	changed_to = []
	Session.start_career("normal", 6)
	Session.career.money = 20000
	Session.career.conditions.wet = false
	rival = AiProfile.for_region("harlan")[0]


func after_each():
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.place = "garage"
	Session.night_open = false
	Session.test_drive_m = 0.0
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


## A heads-up tonight in the race scene, entered from `from`; the human wins it.
func _won_heads_up(from := "meet", stake := {}) -> Node:
	Session.place = from
	assert_eq(Session.career.start_night("heads_up", "mill_road", rival.id, stake), "")
	Session.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(rival), 1)
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.set_physics_process(false)
	scene.scene_changer = func(p): changed_to.append(p)
	Session.event.report([0, 1])
	scene._results_shown = true
	scene._settle_if_career(Session.event)
	scene._update_buttons()
	return scene


func test_after_a_race_from_the_meet_you_can_go_back():
	var day := Session.career.day
	var money := Session.career.money
	var scene := _won_heads_up()
	assert_eq(scene.meet_place(), "meet")
	assert_true(scene.buttons.meet.visible)
	assert_true(Session.night_open, "the event is paid, the night goes on")
	assert_gt(Session.career.money, money, "paid")
	assert_eq(Session.career.day, day, "no new day yet")
	scene.back_to_meet()
	assert_eq(changed_to, ["res://src/garage/garage.tscn"])
	assert_eq(Session.place, "meet")
	assert_eq(Session.career.day, day)
	assert_eq(Session.career.races_tonight, 1)


func test_home_ends_the_day():
	var day := Session.career.day
	var scene := _won_heads_up()
	scene.go_to_garage()
	assert_eq(changed_to, ["res://src/garage/garage.tscn"])
	assert_false(Session.night_open)
	assert_eq(Session.career.day, day + 1)
	assert_eq(Session.place, "garage")
	assert_eq(Session.career.races_tonight, 0)


func test_home_to_bed_from_the_meet():
	var day := Session.career.day
	var scene := _won_heads_up()
	scene.back_to_meet()
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	assert_eq(g.place, "meet")
	assert_true(g.place_view._signs.get_children().any(func(b): return b.text == "Home to bed"))
	g.go_home()
	assert_eq(g.place, "garage")
	assert_eq(Session.career.day, day + 1)
	assert_false(Session.night_open)


func test_the_next_event_of_the_night_pays_less_and_three_is_the_most():
	_won_heads_up()
	assert_almost_eq(Session.career.later_pay(), 0.7, 0.001)
	var before := Session.career.money
	assert_eq(Session.career.start_night("heads_up", "harlan_dragway", AiProfile.for_region("harlan")[1].id), "")
	var entry := before - Session.career.money
	var n := Session.career.night.duplicate()
	var full := Career.payout("heads_up", 1, 2, Session.career.pays_well("harlan_dragway", str(n.opponent))) * float(n.mult)
	var pay := Session.career.finish_night(1, 2, 1, false, "", [], true)
	assert_eq(pay, roundi(full * 0.7) + int(n.get("pot", 0)), "the second event of the night pays 70 %")
	assert_gt(pay, 0)
	assert_eq(Session.career.races_tonight, 2)
	assert_almost_eq(Session.career.later_pay(), 0.5, 0.001)
	assert_gt(entry, 0)
	Session.career.night = {"kind": "heads_up"}
	assert_false(Session.career.night_goes_on(), "the third is the last of the night")
	Session.career.night = {}
	Session.career.races_tonight = Career.NIGHT_EVENTS
	assert_string_contains(Session.career.start_night("heads_up", "harlan_dragway", rival.id), "enough racing")


func test_the_night_runs_out():
	Session.career.midnight = true
	Session.career.night_min = Career.NIGHT_END_MIN - Career.EVENT_MIN - 10
	Session.career.night = {"kind": "bracket"}
	assert_false(Session.career.night_goes_on(), "not enough night left for another")
	Session.career.night_min = 30
	assert_true(Session.career.night_goes_on())
	var day := Session.career.day
	Session.career.finish_night(1, 8, 3, false, "", [], true)
	assert_eq(Session.career.day, day)
	assert_eq(Session.career.night_min, 30 + Career.EVENT_MIN, "an event takes an hour and a half")


func test_not_after_a_stake_or_a_main_event():
	for kind in ["main_event", "grudge", "cash_days", "road_week", "qualifying"]:
		Session.career.night = {"kind": kind}
		assert_false(Session.career.night_goes_on(), kind)
	Session.career.night = {"kind": "heads_up", "stake": {"type": "pink"}}
	assert_false(Session.career.night_goes_on(), "pink slips")
	Session.career.night = {}
	var day := Session.career.day
	var scene := _won_heads_up("meet", {"type": "bet", "amount": 100, "odds": 1.0})
	assert_eq(scene.meet_place(), "")
	assert_false(scene.buttons.meet.visible)
	assert_eq(Session.career.day, day + 1, "a bet ends the night as before")


func test_not_when_the_race_came_from_elsewhere():
	var scene := _won_heads_up("garage")
	assert_eq(scene.meet_place(), "")
	assert_false(scene.buttons.meet.visible)
	scene.back_to_meet()
	assert_eq(changed_to, [], "the key does nothing")


func test_races_tonight_is_saved_and_cleaned():
	Session.career.races_tonight = 2
	var d := Session.career.to_dict()
	assert_eq(Career.from_dict(JSON.parse_string(JSON.stringify(d))).races_tonight, 2)
	for bad in [-4, 99, "two", null]:
		d.races_tonight = bad
		var c := Career.from_dict(d)
		assert_not_null(c, str(bad))
		assert_between(c.races_tonight, 0, Career.NIGHT_EVENTS, str(bad))


func test_sandbox_meet_and_home():
	Session.career = null
	Session.enter_sandbox()
	Session.place = "meet"
	Session.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(rival), 1)
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.set_physics_process(false)
	scene.scene_changer = func(p): changed_to.append(p)
	scene._results_shown = true
	scene.run.disqualify("Forfeit")
	scene._update_buttons()
	assert_eq(scene.meet_place(), "meet")
	assert_true(scene.buttons.meet.visible)
	scene.go_to_garage()
	assert_eq(Session.place, "garage", "leave goes home now that the meet has its own button")
	Session.place = "under"
	assert_eq(scene.meet_place(), "under")
	scene._update_buttons()
	assert_string_contains(scene.buttons.meet.text, "market")


func test_the_meet_key_is_a_control():
	assert_true(KeyBinds.ACTIONS.has("meet"))
	assert_true(KeyBinds.has_any("meet"))
	assert_eq(KeyBinds.hint("meet"), "M")


func test_the_new_lines_are_in_portuguese():
	var before := Settings.language
	Settings.language = "pt_PT"
	Lang.apply()
	assert_string_contains(Lang.t("Champion: Rusty   G - garage   M - back to the meet"), "voltar ao encontro")
	assert_string_contains(Lang.t("G - garage   M - back to the market"), "voltar ao mercado")
	assert_eq(Lang.t("Home to bed"), "Para casa, dormir")
	assert_eq(Lang.t("12 WINS"), "12 VITÓRIAS")
	assert_eq(Lang.t("7 wins: +$860 on its value"), "7 vitórias: +$860 no valor")
	assert_string_contains(Lang.t("Race over (heads-up): won $250"), "Corrida acabada")
	Settings.language = before
	Lang.apply()


func test_a_day_ended_some_other_way_is_not_ended_twice():
	_won_heads_up()
	var day := Session.career.day
	Session.career.end_day()  # on the highway, say
	Session.place = "meet"
	assert_eq(_won_heads_up_scene_meet_place(), "", "that night is over")
	Session.close_night()
	assert_eq(Session.career.day, day + 1)
	assert_false(Session.night_open)


func _won_heads_up_scene_meet_place() -> String:
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.set_physics_process(false)
	return scene.meet_place()
