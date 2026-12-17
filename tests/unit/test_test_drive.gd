extends GutTest
## The test drive from the garage: a quarter, a half and a whole mile, alone, at any hour.

var g: Node
var went: Array = []


func before_each():
	went.clear()
	Session.start_career("normal", 3)
	g = load("res://src/garage/garage.tscn").instantiate()
	g.scene_changer = func(p): went.append(p)
	add_child_autofree(g)
	await wait_process_frames(2)


func after_each():
	Session.test_drive_m = 0.0
	Session.event = null


func _race() -> Node:
	var r: Node = load("res://src/race/race.tscn").instantiate()
	r.scene_changer = func(p): went.append(p)
	add_child_autofree(r)
	await wait_process_frames(2)
	r.set_physics_process(false)
	return r


func _drive(r: Node) -> void:
	var ai := AiDriver.new(AiProfile.get_profile("veteran"), 5)
	r.human_input_override = func(run): return ai.input_for(run)
	var guard := 0
	while r.run.phase != DragRun.Phase.FINISHED and guard < 120 * 120:
		r._step_solo()
		guard += 1


func test_the_button_is_in_the_garage():
	assert_true(Places.ALL.garage.exits.any(func(e): return e.get("open") == "testdrive"))
	g.open_window("testdrive")
	await wait_process_frames(1)
	assert_eq(g.find_children("*", "Button", true, false).filter(func(b): return b.text == "Drive it").size(), 3)


func test_a_whole_mile_by_day_without_a_fee():
	var money := Session.career.money
	assert_eq(Session.career.phase(), "morning")
	assert_eq(g.test_drive(Timeslip.MILE_M), "")
	assert_eq(went, ["res://src/race/race.tscn"])
	var r := await _race()
	assert_eq(r.run.finish_m, Timeslip.MILE_M)
	assert_eq(r.backdrop.venue_id, TestGround.ID)
	assert_true(r.backdrop.has_art())
	_drive(r)
	var s: Timeslip = r.run.timeslip
	assert_true(s.is_complete())
	assert_gt(s.et_s(), s.half_et_s() + 5.0)
	assert_gt(s.half_et_s(), s.quarter_et_s() + 3.0)
	assert_gt(s.mph(), s.quarter_mph(), "a mile is long enough to go faster")
	assert_true(r.timeslip_panel.lines().any(func(l): return "1609 m" in l))
	assert_eq(Session.career.money, money, "nothing to pay")
	assert_almost_eq(float(Session.test_best(Timeslip.MILE_M).et), s.et_s(), 0.001)
	assert_true(Session.career.night.is_empty(), "it isn't a race night")


func test_again_and_again_and_home():
	Career.free_trips = false
	var before := Session.career.hours_left
	g.test_drive(Timeslip.HALF_M)
	var gone := Session.career.hours_left
	assert_lt(gone, before, "half an hour to get there")
	var r := await _race()
	r.start_new_run(4)
	r.start_new_run(5)
	r.start_new_run(6)
	assert_eq(r.run.finish_m, Timeslip.HALF_M, "more than three are fine")
	assert_lt(Session.career.hours_left, gone)
	Career.free_trips = true


func test_a_car_in_pieces_stays_home():
	Session.build.apart = true
	Session.career.carry_hours = 3.0
	assert_string_contains(g.test_drive(Timeslip.QUARTER_M), "pieces")
	assert_eq(went, [])


func test_it_looks_like_the_time_of_day():
	var seen := {}
	for p in Career.PHASES:
		var img := TestGround.picture(p).get_image()
		seen[img.get_pixel(160, 40).to_html()] = true
	assert_eq(seen.size(), Career.PHASES.size())
