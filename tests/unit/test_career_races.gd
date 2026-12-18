extends GutTest

const GARAGE := "res://src/garage/garage.tscn"
const RACE := "res://src/race/race.tscn"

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


## Plays the event with the human winning every race they are in.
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


func test_payouts():
	assert_eq(Career.payout("heads_up", 1, 2), Career.STREET_PRIZE)
	assert_eq(Career.payout("heads_up", 2, 2), 0)
	assert_eq(Career.payout("bracket", 1, 8), 1500)
	assert_eq(Career.payout("bracket", 2, 8), 700)
	assert_eq(Career.payout("bracket", 3, 8), 300)
	assert_eq(Career.payout("bracket", 4, 8), 300)
	assert_eq(Career.payout("bracket", 5, 8), 0)
	assert_eq(Career.payout("wide", 1, 8), 1440)
	assert_eq(Career.payout("wide", 2, 8), 600)
	assert_eq(Career.payout("wide", 3, 8), 360)
	assert_eq(Career.payout("wide", 4, 8), 0)
	assert_eq(Career.payout("test", 1, 1), 0)
	assert_eq(Career.payout("bracket", 0, 8), 0, "no place = left early")


func test_entry_charged_and_refused():
	var g := _garage()
	g.start_bracket()
	assert_eq(Session.career.money, 4000 - Career.ENTRY.bracket)
	assert_eq(Session.career.night.kind, "bracket")
	assert_eq(changed_to, [RACE] as Array[String])
	Session.career.night = {}
	Session.career.money = 100
	g.select_venue("mill_road")
	g.start_wide()
	assert_string_contains(g.race_message, "Not enough money")
	assert_eq(changed_to.size(), 1)
	assert_eq(Session.career.money, 100)


func test_one_event_per_night():
	var g := _garage()
	Session.career.night = {"kind": "heads_up"}
	g.start_heads_up("rookie")
	assert_eq(g.race_message, "You're already racing tonight")


func test_bracket_champion_paid_once_and_day_ends():
	_garage().start_bracket()
	_human_wins(Session.event)
	assert_true(Session.event.is_done())
	assert_eq(Session.event.champion(), 0)
	var g := _garage()
	assert_eq(Session.career.money, 4000 - Career.ENTRY.bracket + 1500)
	assert_eq(Session.career.day, 2)
	assert_true(Session.career.night.is_empty())
	assert_null(Session.event)
	assert_true(g.race_message.contains("$1,500"), g.race_message)
	_garage()
	assert_eq(Session.career.money, 4000 - Career.ENTRY.bracket + 1500, "paid once")
	assert_eq(Session.career.day, 2)


func test_abandoned_event_pays_nothing_but_ends_the_day():
	_garage().start_bracket()
	_garage()
	assert_eq(Session.career.money, 4000 - Career.ENTRY.bracket)
	assert_eq(Session.career.day, 2)


func test_test_night():
	var g := _garage()
	g.start_race()
	assert_eq(Session.career.money, 3960)
	assert_eq(Session.career.night.kind, "test")
	_garage()
	assert_eq(Session.career.day, 2)


func test_finish_night_without_one_is_noop():
	assert_eq(Session.career.finish_night(1, 8), 0)
	assert_eq(Session.career.day, 1)


func test_race_lines_show_entries_in_career():
	var g := _garage()
	assert_true("\n".join(g.race_lines()).contains("Bracket entry $300"), "\n".join(g.race_lines()))
