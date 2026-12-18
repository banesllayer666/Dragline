extends GutTest
## The save is version 5 since 0.20 (land, wins, the night's events): a 0.18 save (version 4) still loads, also in the
## middle of a night with its car in pieces, and a save from a newer game is never read nor saved over.


func before_each():
	Session.start_career("normal", 4)


func after_each():
	Session.career = null
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	for p in [Session.CAREER_SAVE, Session.CAREER_SAVE + ".bad"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _write(d: Dictionary) -> void:
	var f := FileAccess.open(Session.CAREER_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


## A save as 0.18.1 wrote it: version 4, none of what 0.20 added.
func _old_save() -> Dictionary:
	var c := Session.career
	c.midnight = true
	c.night_min = 40
	c.hours_left = 0.0
	c.carry_hours = 14.5
	Session.build.apart = true
	Session.build.wear["short_block"] = 61.0
	c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.random_for(3)))
	c.night = {"kind": "heads_up", "venue": "mill_road", "opponent": AiProfile.for_region("harlan")[0].id, "mult": 1.0, "pot": 50}
	var d: Dictionary = JSON.parse_string(JSON.stringify(Session.build_to_dict()))
	d.version = 4
	for k in ["land", "races_tonight", "bracket_tonight", "climbed_tonight"]:
		d.career.erase(k)
	for k in ["wins", "fame"]:
		d.erase(k)
	for k in ["mark", "mark_logo", "mark_spot", "mark_image", "wins"]:
		d.livery.erase(k)
	for car in d.career.cars:
		car.erase("wins")
		car.erase("fame")
	return d


func test_the_version_is_five():
	assert_eq(Session.SAVE_VERSION, 5)
	assert_eq(int(Session.build_to_dict().version), 5)


func test_a_018_save_loads_in_the_middle_of_a_night_with_the_car_in_pieces():
	_write(_old_save())
	Session.career = null
	assert_not_null(Session.peek_career())
	assert_true(Session.load_career(), "a version-4 save loads")
	var c := Session.career
	assert_eq(c.night.kind, "heads_up", "the night it was saved in")
	assert_true(c.midnight)
	assert_eq(c.night_min, 40)
	assert_almost_eq(c.carry_hours, 14.5, 0.001)
	assert_true(Session.build.apart, "still in pieces")
	assert_eq(c.ready_day(), c.day + 2)
	assert_almost_eq(float(Session.build.wear.short_block), 61.0, 0.001)
	assert_eq(c.cars.size(), 1)
	assert_true(c.land.is_empty(), "no land in 0.18")
	assert_eq(c.races_tonight, 0)
	assert_false(c.bracket_tonight)
	assert_false(c.climbed_tonight)
	assert_eq(Session.build.wins, 0)
	assert_eq(Session.livery.mark, Livery.new().mark)
	Session.save_build()
	var again: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Session.CAREER_SAVE))
	assert_eq(int(again.version), 5, "saved again as version 5")
	assert_true(again.career.has("land"))


func test_a_save_from_a_newer_game_is_refused_and_kept():
	var d: Dictionary = JSON.parse_string(JSON.stringify(Session.build_to_dict()))
	d.version = Session.SAVE_VERSION + 1
	_write(d)
	Session.career = null
	assert_true(Session.career_too_new())
	assert_null(Session.peek_career(), "not read")
	assert_false(Session.load_career())
	assert_null(Session.career)
	Session.start_career("normal", 5)
	assert_true(FileAccess.file_exists(Session.CAREER_SAVE + ".bad"), "a new career keeps it aside before saving over it")
	var kept: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Session.CAREER_SAVE + ".bad"))
	assert_eq(int(kept.version), Session.SAVE_VERSION + 1)


func test_the_title_says_why():
	var d: Dictionary = JSON.parse_string(JSON.stringify(Session.build_to_dict()))
	d.version = Session.SAVE_VERSION + 1
	_write(d)
	Session.career = null
	var t: Control = add_child_autofree(load("res://src/menu/title.tscn").instantiate())
	t._refresh()
	assert_string_contains(t.status_text(), "newer version")
	assert_true(t.buttons.continue.disabled)


func test_the_friends_protocol_is_020():
	assert_eq(NetProtocol.VERSION, "rg-0.20")


func test_a_night_saved_between_two_events_is_still_open():
	var c := Session.career
	c.midnight = true
	c.races_tonight = 1
	c.night = {}
	Session.save_build(Session.CAREER_SAVE)
	Session.night_open = false
	assert_true(Session.load_career())
	assert_true(Session.night_open, "back at the meet after a reload: home to bed is still there")
	assert_eq(Session.night_open_day, Session.career.day)
	Session.career.races_tonight = 0
	Session.save_build(Session.CAREER_SAVE)
	assert_true(Session.load_career())
	assert_false(Session.night_open)
