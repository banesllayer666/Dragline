extends GutTest

const DT := 1.0 / 120.0


## Constant 10 m/s car, front at 0.0 m at t = 1.0 s, fed until `stop_m`.
func _feed(slip: Timeslip, stop_m: float) -> void:
	var t := 1.0
	var front := 0.0
	while front < stop_m:
		var t2 := t + DT
		var f2 := front + 10.0 * DT
		slip.record(t, front, t2, f2)
		t = t2
		front = f2


func test_constant_speed_splits():
	var slip := Timeslip.new(0.6, 1.0)
	_feed(slip, 410.0)
	assert_almost_eq(slip.reaction_time_s(), 0.4 + 0.0292, 1e-4)
	assert_false(slip.red_light())
	assert_almost_eq(slip.sixty_ft_s(), (18.288 - 0.292) / 10.0, 1e-4)
	assert_almost_eq(slip.three_thirty_ft_s(), (100.584 - 0.292) / 10.0, 1e-4)
	assert_almost_eq(slip.eighth_et_s(), (201.168 - 0.292) / 10.0, 1e-4)
	assert_almost_eq(slip.thousand_ft_s(), (304.8 - 0.292) / 10.0, 1e-4)
	assert_almost_eq(slip.quarter_et_s(), (402.336 - 0.292) / 10.0, 1e-4)
	assert_almost_eq(slip.eighth_mph(), 22.36936, 1e-3)
	assert_almost_eq(slip.quarter_mph(), 22.36936, 1e-3)
	assert_true(slip.is_complete())


func test_red_light_when_leaving_before_green():
	var slip := Timeslip.new(0.6, 1.5)
	_feed(slip, 410.0)
	assert_true(slip.red_light())


func test_unreached_marks_are_minus_one():
	var slip := Timeslip.new(0.6, 1.0)
	_feed(slip, 50.0)
	assert_gt(slip.sixty_ft_s(), 0.0)
	assert_eq(slip.quarter_et_s(), -1.0)
	assert_eq(slip.quarter_mph(), -1.0)
	assert_eq(slip.eighth_mph(), -1.0)
	assert_false(slip.is_complete())


func test_not_left_yet():
	var slip := Timeslip.new(0.6, 1.0)
	assert_eq(slip.reaction_time_s(), -1.0)
	assert_false(slip.red_light())
	assert_eq(slip.sixty_ft_s(), -1.0)


func test_jump_start_reaction_time_is_shown():
	var slip := Timeslip.new(2.0, 2.4)  # car leaves at ~1.03 s, long before the tree
	_feed(slip, 50.0)
	assert_true(slip.has_left())
	var text := TimeslipPanel.rt_text(slip)
	assert_true(text.begins_with("-0.97"), text)
	assert_true(text.ends_with("RED"), text)


func test_rt_text_before_leaving():
	var slip := Timeslip.new(0.6, 1.0)
	assert_false(slip.has_left())
	assert_eq(TimeslipPanel.rt_text(slip), "-")
