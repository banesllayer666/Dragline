extends GutTest


func test_long_shift_log_fits_on_the_slip():
	var run := DragRun.new(load("res://data/cars/vortek_stinger_gt.tres"), ChristmasTree.TreeType.PRO, 1)
	run.timeslip = Timeslip.new(0.0, 0.4)
	for i in 20:
		run.car.shift_log.append({"time_s": 0.0, "from_gear": 2, "to_gear": 3, "rpm": 6600.0, "quality": "perfect"})
	var panel: TimeslipPanel = autofree(TimeslipPanel.new())
	panel.show_slip(run)
	assert_lte(panel.text_bottom_y(), TimeslipPanel.ORIGIN.y + TimeslipPanel.SIZE.y)
	assert_true(panel.lines().has("R - again  T - tree  G - garage"))
	assert_true(panel.lines().any(func(l): return l.begins_with("+") and l.ends_with("more shifts")))


func test_short_shift_log_is_listed_in_full():
	var run := DragRun.new(load("res://data/cars/vortek_stinger_gt.tres"), ChristmasTree.TreeType.PRO, 1)
	run.timeslip = Timeslip.new(0.0, 0.4)
	for i in 4:
		run.car.shift_log.append({"time_s": 0.0, "from_gear": i + 1, "to_gear": i + 2, "rpm": 6600.0, "quality": "perfect"})
	var panel: TimeslipPanel = autofree(TimeslipPanel.new())
	panel.show_slip(run)
	assert_eq(panel.lines().filter(func(l): return l.ends_with("perfect")).size(), 4)
