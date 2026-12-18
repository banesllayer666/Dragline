extends GutTest
## Regression tests for the stage-6 final review findings.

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


## Human wins its races until `losing_round` (0-based), where it loses.
func _play(ev: RaceEvent, losing_round: int) -> void:
	var round := 0
	var guard := 0
	while ev.is_alive(0) and not ev.is_done() and guard < 16:
		guard += 1
		var r := ev.pending_human_race()
		if r.is_empty():
			break
		var order: Array = r.entrants.duplicate()
		var human_first := round != losing_round
		order.sort_custom(func(a, b): return (ev.entrants[a].is_human == human_first) and (ev.entrants[b].is_human != human_first))
		ev.report(order)
		round += 1


# 1: knocked out in the semi and left: still paid for P3/P4
func test_semi_finalist_who_leaves_is_paid():
	_garage().start_bracket()
	_play(Session.event, 1)
	assert_false(Session.event.is_alive(0))
	assert_false(Session.event.is_done(), "the final hasn't been run")
	var g := _garage()
	assert_eq(Session.career.money, 4000 - Career.ENTRY.bracket + 300)
	assert_true(g.race_message.contains("$300"), g.race_message)


# 2: settled on the race screen, before the garage (a quit there keeps the prize)
func test_prize_settled_on_the_race_screen():
	_garage().start_bracket()
	_play(Session.event, 99)
	assert_true(Session.event.is_done())
	var scene = add_child_autofree(load(RACE).instantiate())
	scene.scene_changer = func(path: String): changed_to.append(path)
	assert_true(Session.career.night.is_empty(), "settled without opening the garage")
	assert_eq(Session.career.money, 4000 - Career.ENTRY.bracket + 1500)
	assert_eq(Session.peek_career().money, 4000 - Career.ENTRY.bracket + 1500, "saved")
	_garage()
	assert_eq(Session.career.money, 4000 - Career.ENTRY.bracket + 1500, "not paid twice")


# 3: a new career over a live one needs a second click
func test_new_career_over_live_one_asks_first():
	Session.career.spend(1000, "x")
	Session.save_build()
	Session.career = null
	var t = add_child_autofree(load(TITLE).instantiate())
	t.scene_changer = func(path: String): changed_to.append(path)
	t.new_career("normal")
	assert_eq(changed_to.size(), 0)
	assert_true(t.status_text().contains("again"), t.status_text())
	assert_eq(Session.peek_career().money, 3000, "nothing overwritten yet")
	t.new_career("normal")
	t.starter.chosen.emit("vortek_stinger_gt")
	t.asking.close()
	assert_eq(changed_to.size(), 1)
	assert_eq(Session.career.money, 4000)


# 4: keyboard / gamepad focus lands on a visible button in the sandbox
func test_sandbox_focus_is_visible():
	Session.enter_sandbox()
	var g := _garage()
	await wait_process_frames(2)
	var f: Control = g.get_viewport().gui_get_focus_owner()
	assert_not_null(f)
	assert_true(f.is_visible_in_tree(), "focus on a visible button")


# 5: only parts that fit the car are sold
func test_market_only_offers_parts_that_fit():
	var c := Career.create("normal", 5)
	for d in 120:
		for o in c.used_offers:
			assert_true(PartCatalog.get_part(o.part).fits("vortek_v8"), o.part)
		c.end_day()
	var g := _garage()
	assert_eq(g.buy_new("kanzai_i6_manifold"), "Made for the Kanzai engine - the Vortek Stinger GT has a Vortek engine")
	assert_eq(Session.career.money, 4000)
