extends GutTest

const GARAGE := "res://src/garage/garage.tscn"
const RACE := "res://src/race/race.tscn"
const TITLE := "res://src/menu/title.tscn"

var changed_to: Array[String] = []


func before_each():
	changed_to.clear()
	Session.start_career("normal", 1)
	Session.career.conditions.wet = false


func after_each():
	Session.career = null
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _garage() -> Node:
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(path: String): changed_to.append(path)
	return g


func _human_wins(ev: RaceEvent) -> void:
	var guard := 0
	while not ev.is_done() and guard < 16:
		guard += 1
		var r := ev.pending_human_race()
		if r.is_empty():
			break
		var order: Array = r.entrants.duplicate()
		order.sort_custom(func(a, b): return ev.entrants[a].is_human and not ev.entrants[b].is_human)
		ev.report(order)


func test_venues_of_the_region():
	var g := _garage()
	assert_eq(g.venue_ids(), ["harlan_dragway", "mill_road", "truck_stop", "quarry_road", "county_fair"])
	assert_eq(g.current_venue().id, "harlan_dragway")
	assert_eq(g.select_venue("mill_road"), "")
	assert_ne(g.select_venue("wangan"), "", "not in this region")


func test_callout_only_targets_above():
	var g := _garage()
	var lad: Array = Session.career.world.ladder("harlan")
	assert_eq(g.start_heads_up(lad[0]), "Call out a driver one or two places above you")
	assert_eq(changed_to.size(), 0)
	assert_eq(g.start_heads_up(lad[7]), "")
	assert_eq(Session.career.night.opponent, lad[7])


func test_callout_win_moves_up_the_ladder():
	var g := _garage()
	var lad: Array = Session.career.world.ladder("harlan").duplicate()
	g.start_heads_up(lad[6])
	_human_wins(Session.event)
	_garage()
	assert_eq(Session.career.world.rank_of_player("harlan"), 7)


func test_bracket_win_climbs_and_bracket_only_at_the_strip():
	var g := _garage()
	g.start_bracket()
	_human_wins(Session.event)
	_garage()
	assert_eq(Session.career.world.rank_of_player("harlan"), 7)
	var g2 := _garage()
	g2.select_venue("mill_road")
	assert_eq(g2.start_bracket(), "Brackets run at the strip")
	g2.select_venue("harlan_dragway")
	assert_eq(g2.start_wide(), "8-wide is a street race")


func test_street_event_uses_venue_distance_and_heat():
	var g := _garage()
	g.select_venue("mill_road")
	assert_eq(g.start_wide(), "")
	assert_eq(Session.event.finish_m, Timeslip.EIGHTH_M)
	assert_false(Session.event.conditions.prepped)
	_garage()
	assert_eq(Session.career.world.heat_at("mill_road"), 30.0 - 5.0, "added, then a day of decay")


func test_region_bracket_field_and_purse_scaling():
	Session.career.world.unlocked.append("sundown")
	Session.career.money = 20000
	Session.career.travel("sundown")
	var g := _garage()
	assert_eq(g.current_venue().id, "sundown_speedway")
	g.start_bracket()
	assert_eq(Session.career.money, 20000 - 600 - roundi(Career.ENTRY.bracket * 1.5), "entry x1.5 in region 2")
	var ids := Session.event.entrants.slice(1).map(func(e): return e.profile.region)
	for r in ids:
		assert_eq(r, "sundown")
	_human_wins(Session.event)
	_garage()
	assert_eq(Session.career.money, 20000 - 600 - roundi(Career.ENTRY.bracket * 1.5) + 2250)


func test_finals_win_makes_you_number_one():
	Session.career.world.unlocked.append("finals")
	Session.career.money = 20000
	Session.career.travel("finals")
	var g := _garage()
	assert_eq(g.venue_ids(), ["finals_raceway"])
	g.start_bracket()
	assert_eq(Session.event.entrants.size(), 8)
	_human_wins(Session.event)
	_garage()
	assert_true(Session.career.world.won)
	Session.save_build()
	Session.career = null
	var t = add_child_autofree(load(TITLE).instantiate())
	t.scene_changer = func(_p): pass
	assert_true(t.status_text().contains("Number 1"), t.status_text())


func test_race_lines_show_ladder():
	var g := _garage()
	var text := "\n".join(g.race_lines())
	assert_true(text.contains("Harlan County ladder: #9 of 9"), text)


func test_sandbox_keeps_free_choice():
	Session.enter_sandbox()
	var g := _garage()
	assert_eq(g.venue_ids().size(), 29)
	assert_eq(g.start_wide(), "")
	assert_eq(changed_to, [RACE] as Array[String])
