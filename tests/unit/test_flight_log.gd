extends GutTest
## The flight recorder: a session that didn't end properly leaves a report; a normal one leaves nothing.

const LIVE := "user://test_live.txt"
const REPORT := "user://test_report.txt"
const ENGINE := "user://test_engine.log"


func after_each():
	FlightLog.on = false
	for f in [LIVE, REPORT, ENGINE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func test_normal_end_leaves_nothing():
	assert_false(FlightLog.start(LIVE, REPORT))
	FlightLog.mark("tab car")
	FlightLog.stop()
	assert_false(FlightLog.start(LIVE, REPORT))
	assert_false(FileAccess.file_exists(REPORT))
	FlightLog.stop()


func test_crash_leaves_a_report_with_the_last_action():
	var f := FileAccess.open(ENGINE, FileAccess.WRITE)
	f.store_string("SCRIPT ERROR: something")
	f.close()
	FlightLog.start(LIVE, REPORT)
	for i in 100:
		FlightLog.mark("step %d" % i)
	FlightLog.mark("car kanzai_shiro")
	# No stop(): the program died here.
	assert_true(FlightLog.start(LIVE, REPORT, ENGINE))
	var text := FileAccess.get_file_as_string(REPORT)
	assert_string_contains(text, "Redline Garage")
	assert_string_contains(text, "car kanzai_shiro")
	assert_string_contains(text, "SCRIPT ERROR")
	assert_false(text.contains("step 3\n"), "only the last actions")
	FlightLog.stop()


func test_nothing_recorded_in_tests():
	assert_false(FlightLog.on)
	FlightLog.mark("x")
	assert_false(FileAccess.file_exists(FlightLog.LIVE))
