extends GutTest
## A car's wins: counted, worth a little on its value (with a cap, less for every one, nothing against easy cars), and
## shown on its side as the player chose (WinMarks), saved and sent with the look.

const STINGER := "vortek_stinger_gt"


func after_each():
	Session.career = null
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _car() -> CarBuild:
	return CarBuild.stock(CarCatalog.get_model(STINGER))


## A small picture as the game makes them, in base64.
func _png(w: int, h: int) -> String:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color("e0b020"))
	return Marshalls.raw_to_base64(img.save_png_to_buffer())


# --- what a win does for a car's name and value ---------------------------------------

func test_fame_by_how_strong_the_rival_was():
	assert_eq(CarWins.fame_for(500.0, 300.0), 0.0, "a much slower car: it counts, but does nothing for the name")
	assert_eq(CarWins.fame_for(500.0, 375.0), 0.0)
	assert_almost_eq(CarWins.fame_for(500.0, 500.0), 1.0, 0.001, "an even race")
	assert_almost_eq(CarWins.fame_for(500.0, 650.0), 2.0, 0.001, "a much quicker one")
	assert_almost_eq(CarWins.fame_for(500.0, 900.0), 2.0, 0.001, "never more than double")
	assert_almost_eq(CarWins.fame_for(500.0, 500.0, true), 2.0, 0.001, "a pink slip doubles it")
	assert_lt(CarWins.fame_for(500.0, 450.0), 1.0)
	assert_gt(CarWins.fame_for(500.0, 450.0), 0.0)
	for bad in [[0.0, 500.0], [500.0, 0.0], [-1.0, 500.0], [NAN, 500.0], [500.0, INF]]:
		assert_eq(CarWins.fame_for(bad[0], bad[1]), 0.0, str(bad))


func test_value_rises_less_with_every_win_and_never_past_the_cap():
	var b := _car()
	var plain := Career.car_value(b)
	var steps: Array[int] = []
	var last := 0
	for i in 40:
		CarWins.add(b, 1.0)
		steps.append(CarWins.bonus(b) - last)
		last = CarWins.bonus(b)
	assert_eq(b.wins, 40)
	assert_gt(steps[0], 0)
	assert_gt(steps[0], steps[20], "each win adds less")
	assert_gte(steps[20], steps[39])
	assert_gt(steps[0], steps[39])
	assert_eq(Career.car_value(b), plain + CarWins.bonus(b), "car_value already includes the wins")
	b.fame = CarWins.MAX_FAME
	assert_lte(CarWins.bonus(b), roundi(Career.plain_value(b) * CarWins.VALUE_CAP), "capped at a share of what the car is worth")
	assert_gt(CarWins.bonus(b), roundi(Career.plain_value(b) * CarWins.VALUE_CAP * 0.95))
	assert_almost_eq(CarWins.VALUE_CAP, 0.15, 0.001)


## A famous wreck is still a wreck: the name adds a share of what the car is worth, not of its model's price.
func test_a_worn_car_with_a_name_is_worth_less():
	var b := _car()
	b.fame = CarWins.MAX_FAME
	var fresh := CarWins.bonus(b)
	for slot in b.parts:
		b.wear[slot] = 90.0
	assert_lt(CarWins.bonus(b), fresh * 0.8, "less on a worn car")
	assert_eq(CarWins.bonus(b), CarWins.bonus_on(b, Career.plain_value(b)))


## A dial-in, a head start or the break made the race even: the win counts, as an even race at most.
func test_a_win_with_a_handicap_is_no_great_feat():
	var race_scene: Node = load("res://src/race/race.gd").new()
	var specs: Array[CarSpec] = [_car().to_spec(), _car().to_spec()]
	race_scene.race = MultiRace.new(specs, ChristmasTree.TreeType.PRO, 1, Timeslip.QUARTER_M, [0.0, 0.5], [12.0, 12.5])
	assert_true(race_scene._handicapped(), "dial-in")
	race_scene.race = GrudgeRace.new(specs, 1, Timeslip.QUARTER_M, [20.0, 0.0])
	assert_true(race_scene._handicapped(), "a head start")
	race_scene.race = GrudgeRace.new(specs, 1, Timeslip.QUARTER_M, [], 0)
	assert_true(race_scene._handicapped(), "the break")
	race_scene.race = MultiRace.new(specs, ChristmasTree.TreeType.PRO, 1)
	assert_false(race_scene._handicapped(), "an even race")
	race_scene.free()


## A car won from a friend brings its wins (for the marks), not its name.
func test_a_car_won_from_a_friend_brings_no_fame():
	Session.start_career("normal", 3)
	var c := Session.career
	var theirs := _car()
	for i in 30:
		CarWins.add(theirs, 2.0)
	c.friend_stake = {"id": "x1", "type": "pink", "amount": 0, "against": "Ana", "me": "Me"}
	Session.settle_friend_stake({"id": "x1", "winner": "Me", "car": CarSave.to_dict(theirs, Livery.new())})
	var won := CarSave.parse(c.cars[-1])
	assert_eq(won.wins, 30, "its wins came with it")
	assert_eq(won.fame, 0.0, "its name didn't")
	assert_eq(CarWins.bonus(won), 0)


func test_beating_easy_cars_prints_no_money():
	var b := _car()
	var plain := Career.car_value(b)
	for i in 200:
		CarWins.add(b, CarWins.fame_for(500.0, 300.0))
	assert_eq(b.wins, 200)
	assert_eq(Career.car_value(b), plain)
	var first := _car()
	CarWins.add(first, CarWins.fame_for(500.0, 500.0))
	assert_lt(CarWins.bonus(first), roundi(first.model.price * 0.03), "one even win: a couple of percent")


func test_wins_are_saved_with_the_car_and_bad_ones_cleaned():
	var b := _car()
	for i in 3:
		CarWins.add(b, 1.5)
	var d := CarSave.to_dict(b, Livery.new())
	assert_eq(d.livery.wins, 3, "the marks on its side count them")
	var back := CarSave.parse(JSON.parse_string(JSON.stringify(d)))
	assert_eq(back.wins, 3)
	assert_almost_eq(back.fame, 4.5, 0.001)
	assert_eq(Livery.from_dict(d.livery).wins, 3)
	for bad in [{"wins": -5, "fame": 3.0}, {"wins": "lots", "fame": "x"}, {"wins": 1e12, "fame": 1e12}, {"wins": 2, "fame": 900.0}, {"wins": 2, "fame": -4.0}]:
		var e := CarSave.to_dict(_car(), Livery.new())
		e.merge(bad, true)
		var p := CarSave.parse(e)
		assert_not_null(p, str(bad))
		assert_between(p.wins, 0, CarWins.MAX_WINS, str(bad))
		assert_between(p.fame, 0.0, minf(CarWins.MAX_FAME, p.wins * 4.0), str(bad))
	var none := CarSave.to_dict(_car(), Livery.new())
	assert_false(none.has("wins"), "a car without wins saves as before")
	var stale := Livery.new()
	stale.wins = 9
	assert_false(CarSave.to_dict(_car(), stale).livery.has("wins"), "the car says how many, not an old look")


func test_session_counts_a_win_on_the_car_you_drive_and_it_survives_a_reload():
	Session.start_career("normal", 4)
	Session.livery.mark = "logo"
	Session.livery.mark_logo = "skull"
	Session.livery.mark_spot = "rear"
	Session.count_win(1.0)
	Session.count_win(2.0)
	assert_eq(Session.build.wins, 2)
	assert_eq(Session.livery.wins, 2)
	assert_eq(Session.save_build(), OK)
	Session.reset_to_stock()
	Session.livery = Livery.new()
	assert_true(Session.load_career())
	assert_eq(Session.build.wins, 2)
	assert_almost_eq(Session.build.fame, 3.0, 0.001)
	assert_eq(Session.livery.wins, 2)
	assert_eq([Session.livery.mark, Session.livery.mark_logo, Session.livery.mark_spot], ["logo", "skull", "rear"])


func test_wins_go_with_a_car_into_the_garage_and_back():
	Session.start_career("normal", 4)
	Session.career.tools.append("bay_3")
	Session.career.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new()))
	Session.count_win(1.0)
	assert_eq(Session.drive_car(0), "")
	assert_eq(Session.build.wins, 0)
	assert_eq(Session.livery.wins, 0, "the other car has no marks to show")
	assert_eq(Session.drive_car(0), "")
	assert_eq(Session.build.wins, 1)
	assert_eq(Session.livery.wins, 1)


func test_sell_price_and_car_line_show_the_wins():
	var b := _car()
	for i in 12:
		CarWins.add(b, 1.0)
	assert_gt(Career.car_sell_price(b), Career.car_sell_price(_car()))
	assert_string_contains(CarWins.text(b), "12 wins")
	assert_string_contains(CarWins.text(b), "+$")
	var easy := _car()
	CarWins.add(easy, 0.0)
	assert_string_contains(CarWins.text(easy), "1 win")
	assert_eq(CarWins.text(_car()), "")


# --- the marks ------------------------------------------------------------------------------

func test_marks_round_trip_and_bad_choices_keep_defaults():
	var l := Livery.new()
	l.mark = "tally"
	l.mark_logo = "crown"
	l.mark_spot = "front"
	l.mark_image = _png(8, 6)
	l.wins = 7
	var back := Livery.from_dict(JSON.parse_string(JSON.stringify(l.to_dict())))
	assert_eq([back.mark, back.mark_logo, back.mark_spot, back.mark_image, back.wins], ["tally", "crown", "front", l.mark_image, 7])
	var bad := Livery.from_dict({"mark": "huge", "mark_logo": 5, "mark_spot": "roof", "mark_image": 12, "wins": -3})
	assert_eq([bad.mark, bad.mark_logo, bad.mark_spot, bad.mark_image, bad.wins], ["count", "star", "door", "", 0])
	assert_false(Livery.new().to_dict().has("mark_image"), "no picture, nothing to send")


func test_custom_pictures_are_checked_before_anything_reads_them():
	assert_eq(WinMarks.clean_image(_png(8, 8)), _png(8, 8))
	assert_eq(WinMarks.clean_image(_png(1, 5)), _png(1, 5))
	assert_eq(WinMarks.clean_image(_png(9, 4)), "", "too wide")
	assert_eq(WinMarks.clean_image(_png(64, 64)), "", "a big picture from the network")
	assert_eq(WinMarks.clean_image("not base64 at all!"), "")
	assert_eq(WinMarks.clean_image(Marshalls.utf8_to_base64("GIF89a and some more bytes to make it long enough....")), "", "not a PNG")
	assert_eq(WinMarks.clean_image("A".repeat(WinMarks.MAX_B64 + 4)), "", "too long")
	assert_eq(WinMarks.clean_image(""), "")
	assert_eq(WinMarks.clean_image(null), "")
	assert_null(WinMarks.texture("####"))
	assert_not_null(WinMarks.texture(_png(4, 4)))


func test_a_big_picture_is_made_small():
	var img := Image.create(300, 120, false, Image.FORMAT_RGBA8)
	img.fill(Color.RED)
	var r := WinMarks.from_image(img)
	assert_true(r.has("b64"), str(r))
	var small := Image.new()
	small.load_png_from_buffer(Marshalls.base64_to_raw(r.b64))
	assert_eq(small.get_width(), WinMarks.CUSTOM_SIDE)
	assert_lte(small.get_height(), WinMarks.CUSTOM_SIDE)
	assert_lte(r.b64.length(), WinMarks.MAX_B64)
	assert_true(WinMarks.from_image(Image.create(5000, 10, false, Image.FORMAT_RGBA8)).has("error"), "too big to even look at")


func test_picture_files():
	var path := "user://mark_test.png"
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLUE)
	img.save_png(path)
	var r := WinMarks.from_file(ProjectSettings.globalize_path(path))
	assert_true(r.has("b64"), str(r))
	assert_true(WinMarks.from_file("user://nothing_here.png").has("error"))
	assert_true(WinMarks.from_file("user://notes.txt").has("error"), "not a picture")
	var junk := FileAccess.open("user://junk.png", FileAccess.WRITE)
	junk.store_string("this is not a png")
	junk.close()
	assert_true(WinMarks.from_file("user://junk.png").has("error"))
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute("user://junk.png")


func test_shapes_per_kind():
	var rect := Rect2(-107, -36, 107, 36)
	var l := Livery.new()
	l.mark = "logo"
	assert_eq(WinMarks.shapes(l, rect), [], "no wins, no marks")
	l.wins = 3
	var three := WinMarks.shapes(l, rect)
	l.wins = 1
	assert_eq(three.size(), WinMarks.shapes(l, rect).size() * 3, "a picture a win")
	l.wins = 25
	var many := WinMarks.shapes(l, rect)
	assert_true(many.any(func(m): return m.get("text", "") == "x25"), "past ten: one picture and the number")
	l.mark = "count"
	assert_eq(WinMarks.shapes(l, rect)[0].text, "25 WINS")
	l.mark = "tally"
	l.wins = 7
	assert_false(WinMarks.shapes(l, rect).is_empty())
	l.mark = "none"
	assert_eq(WinMarks.shapes(l, rect), [])
	l.mark = "logo"
	l.mark_logo = "custom"
	l.mark_image = _png(5, 5)
	l.wins = 2
	assert_eq(WinMarks.shapes(l, rect).filter(func(m): return m.has("tex")).size(), 2, "your own picture")
	for spot in WinMarks.SPOTS:
		l.mark_spot = spot
		for m in WinMarks.shapes(l, rect):
			assert_true(rect.grow(2).encloses(m.rect), "%s stays on the car" % spot)


func test_the_car_draws_its_marks():
	var l := Livery.new()
	l.mark = "logo"
	l.wins = 4
	var v: CarView = add_child_autofree(CarView.new())
	v.livery = l
	v.queue_redraw()
	await wait_process_frames(2)
	assert_gt(v.draw_count, 0)
	assert_gt(v.drew_marks, 0)


func test_style_page_sets_marks_for_free():
	Session.start_career("normal", 4)
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	var money := Session.career.money
	assert_eq(g.set_look("mark", "tally"), "")
	assert_eq(g.set_look("mark_spot", "window"), "")
	assert_eq(g.set_look("mark_logo", "trophy"), "")
	assert_eq(g.set_look("mark", "fireworks"), "Not an option")
	assert_eq(Session.livery.mark, "tally")
	assert_eq(Session.livery.mark_spot, "window")
	assert_eq(Session.career.money, money, "marks are free, like decals")
	var path := "user://mark_test2.png"
	var img := Image.create(40, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color.GREEN)
	img.save_png(path)
	assert_eq(g.set_mark_image(ProjectSettings.globalize_path(path)), "")
	assert_eq(Session.livery.mark_logo, "custom")
	assert_ne(Session.livery.mark_image, "")
	assert_ne(g.set_mark_image("user://none.png"), "")
	g.clear_mark_image()
	assert_eq(Session.livery.mark_image, "")
	assert_eq(Session.livery.mark_logo, "star")
	DirAccess.remove_absolute(path)
	g.select_tab("style")
	await wait_process_frames(2)
