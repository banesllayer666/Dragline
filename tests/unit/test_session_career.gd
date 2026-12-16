extends GutTest


func before_each():
	_clean()


func after_each():
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.workshop_money = 0
	Session.workshop_hours = 0.0
	_clean()


func _clean() -> void:
	for f in [Session.CAREER_SAVE, Session.CAREER_SAVE + ".bad"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func test_start_save_load_career():
	Session.build.add_fault("flat_spot", 1.0)
	Session.start_career("hardcore", 5)
	assert_not_null(Session.career)
	assert_eq(Session.save_path, Session.CAREER_SAVE)
	assert_true(Session.build.faults.is_empty(), "a career starts with a fresh stock car")
	assert_true(Session.career_exists())
	Session.career.spend(500, "x")
	Session.build.wear["tyres"] = 20.0
	Session.save_build()
	Session.career = null
	Session.reset_to_stock()
	assert_true(Session.load_career())
	assert_eq(Session.career.money, 3500)
	assert_eq(Session.career.difficulty, "hardcore")
	assert_eq(Session.build.wear.tyres, 20.0)


func test_sandbox_untouched():
	Session.start_career("normal", 1)
	Session.enter_sandbox()
	assert_null(Session.career)
	assert_eq(Session.save_path, Session.DEFAULT_SAVE)
	assert_eq(Session.can_work(99.0, 999999), "", "no limits in the sandbox")


func test_tonight_comes_from_the_career():
	Session.start_career("normal", 9)
	assert_eq(Session.tonight().to_dict(), Session.career.conditions.to_dict())
	Session.enter_sandbox()
	assert_eq(Session.tonight(), Session.conditions)


func test_charge_spends_in_career():
	Session.start_career("normal", 1)
	assert_eq(Session.can_work(1.0, 40), "")
	Session.charge(40, 1.0)
	assert_eq(Session.career.money, 3960)
	assert_eq(Session.career.hours_left, 9.0)
	assert_eq(Session.workshop_money, 0, "career money, not the sandbox tally")


func test_can_work_reasons():
	Session.start_career("normal", 1)
	assert_string_contains(Session.can_work(10.5), "Not enough hours left today")
	assert_string_contains(Session.can_work(1.0, 5000), "Not enough money")
	Session.career.over = true
	assert_eq(Session.can_work(0.0), "Career over")


func test_v2_save_loads_in_sandbox():
	var d := Session.build_to_dict()
	d.version = 2
	d.erase("career")
	assert_true(Session.build_from_dict(JSON.parse_string(JSON.stringify(d))))


func test_corrupt_career_file():
	var f := FileAccess.open(Session.CAREER_SAVE, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	assert_false(Session.load_career())
	assert_null(Session.career)
	var g := FileAccess.open(Session.CAREER_SAVE, FileAccess.WRITE)
	g.store_string(JSON.stringify(Session.build_to_dict()))  # a build without a career
	g.close()
	assert_false(Session.load_career())
	assert_null(Session.career)
