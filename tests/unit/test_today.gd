extends GutTest
## Today's run: the same for everybody from the date alone, three tries, the days in a row, the server's board and its checks, the
## next ghost up, and a career that never notices.

const RACE := "res://src/race/race.tscn"
const GARAGE := "res://src/garage/garage.tscn"
const TITLE := "res://src/menu/title.tscn"
const BOOK := "user://test_today.json"
const BOARD := "user://test_board.json"
const DAY := 20804  ## 17 December 2026

var sent: Array = []
var went: Array = []


func before_each():
	_set_day(DAY)
	_forget_files()
	TodayBook._mine = TodayBook.new(BOOK)
	Net.own_best = Hall.new("")
	Session.career = null
	Session.event = null
	Session.ghost = {}
	Session.test_against = NextGhost.NOBODY
	Session.reset_to_stock()
	sent.clear()
	went.clear()


func after_each():
	Session.end_today()
	Net.disconnect_from_server()
	Net.transport = Callable()
	Net.own_best = Hall.new("")
	TodaysRun.clock = Callable()
	TodayBook._mine = null
	Session.career = null
	Session.event = null
	Session.ghost = {}
	Session.venue_id = ""
	Session.test_drive_m = 0.0
	Session.test_bests.clear()
	Session.test_against = NextGhost.NOBODY
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.conditions = Conditions.standard()
	Session.livery = Livery.new()
	Session.reset_to_stock()
	_forget_files()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _forget_files() -> void:
	for p in [BOOK, BOARD, "user://test_hall19.json", "user://test_hall19_days.json"]:
		for e in ["", ".bad"]:
			if FileAccess.file_exists(p + e):
				DirAccess.remove_absolute(p + e)


func _set_day(day: int, s := 43200) -> void:
	TodaysRun.clock = func(): return day * TodaysRun.DAY_S + s


## A pass in the car of the day by a decent driver.
func _lap(day := DAY, error := 60.0, seed := 3) -> Dictionary:
	var p := AiProfile.new()
	p.shift_error_rpm = error
	p.nos_from_gear = 1
	p.reaction_mean_s = 0.05
	p.reaction_spread_s = 0.0
	var d := AiDriver.new(p, seed)
	var run := DragRun.new(TodaysRun.spec(day), ChristmasTree.TreeType.PRO, seed)
	run.finish_m = TodaysRun.plan(day).finish_m
	while run.phase != DragRun.Phase.FINISHED and run.time_s < 60.0:
		run.step(d.input_for(run), 1.0 / 120.0)
	return Ghost.of(run, TodaysRun.look(day))


func _slower(g: Dictionary, by: float) -> Dictionary:
	var out := g.duplicate(true)
	out.et = float(g.et) + by
	return out


func _wire(d: Dictionary) -> Dictionary:
	return NetProtocol.decode(NetProtocol.encode(d.merged({"t": "x"})))


# --- what the date gives -------------------------------------------------------------------

func test_the_date_alone_gives_the_run():
	var was := TodaysRun.plan(DAY)
	var spec := NetProtocol.spec_to_dict(TodaysRun.spec(DAY))
	Session.start_career("hardcore", 99)
	Session.conditions.air_c = 3.0
	TodaysRun._specs.clear()
	var now := TodaysRun.plan(DAY)
	for k in ["car", "parts", "tune", "venue", "finish_m"]:
		assert_eq(now[k], was[k], k)
	assert_eq(now.cond.to_dict(), was.cond.to_dict())
	assert_eq(NetProtocol.spec_to_dict(TodaysRun.spec(DAY)), spec)
	assert_eq(TodaysRun.date_text(DAY), "17 December 2026")


## These were written down when the list was made. If they change, two versions of the game drive different cars on one day.
func test_known_dates():
	for k in KNOWN:
		var p := TodaysRun.plan(k[0])
		assert_eq([p.day, p.car, p.venue, roundi(p.finish_m), p.cond.air_c], k)


const KNOWN := [
	[20804, "corvara_fulmine", "canyon_dam", 402, 34.0],
	[20805, "vortek_warden", "mill_road", 201, 23.0],
	[20830, "corvara_lancetta", "wangan", 805, 15.5],
	[20831, "vortek_interceptor", "container_yard", 201, 18.0],
	[21204, "vortek_hauler", "mill_road", 201, 22.5],
	[21804, "brennwald_sturm", "cane_road", 402, 30.5],
	[25804, "ashdown_falconer", "bayside", 402, 23.5],
]


func test_every_day_of_three_years_can_be_driven():
	var cars := {}
	var places := {}
	var far := {}
	for day in range(DAY, DAY + 1100):
		var p := TodaysRun.plan(day)
		cars[p.car] = cars.get(p.car, 0) + 1
		places[p.venue] = true
		far[p.finish_m] = true
		assert_ne(p.car, TodaysRun.plan(day + 1).car, "not the same car two days running")
		assert_between(p.cond.air_c, -15.0, 42.0)
		assert_false(p.cond.wet)
	assert_eq(cars.size(), TodaysRun.CARS.size(), "every car has its turn")
	assert_eq(places.size(), TodaysRun.PLACES.size())
	assert_eq(far.size(), 3)


func test_the_list_is_whole_and_has_pictures():
	for c in TodaysRun.CARS:
		var m := CarCatalog.get_model(c.id)
		assert_not_null(m, c.id)
		assert_false(m.secret or m.is_electric(), c.id)
		assert_gte(ArtLibrary.car_layers(c.id).size(), 4, c.id)
		for dir in ["fronts", "rears"]:
			assert_true(DirAccess.dir_exists_absolute("res://art/%s/%s" % [dir, c.id]), "%s %s" % [dir, c.id])
		for s in c.setups:
			var b := TodaysRun.build({"car": c.id, "parts": s[0], "tune": s[1]})
			for id in s[0]:
				var part := PartCatalog.get_part(id)
				assert_not_null(part, id)
				assert_eq(b.parts.get(part.slot), part, "%s fits a %s" % [id, c.id])
			for f in s[1]:
				assert_almost_eq(float(b.tune.get(f)), float(s[1][f]), 0.011, "%s %s is within its limits" % [c.id, f])
			assert_eq(b.faults.size(), 0)
	for at in TodaysRun.PLACES:
		var v := WorldData.venue(at[0])
		assert_not_null(v, at[0])
		assert_eq(v.legal, at[7], at[0])
		assert_false(v.flag_start or v.roofed, at[0])
		assert_not_null(ArtLibrary.backdrop(at[0]), at[0])


func test_no_breakdowns():
	Mishap.enabled = true
	Mishap.next = {}
	for day in range(DAY, DAY + 5):
		assert_eq(TodaysRun.spec(day).mishap, 0.0)
	Mishap.enabled = false


# --- tries ------------------------------------------------------------------------------------

func test_three_tries_and_a_left_one_is_used():
	var b := TodayBook.mine()
	assert_eq(b.tries_left(DAY), 3)
	assert_true(b.begin_try(DAY))
	assert_eq(TodayBook.new(BOOK).tries_left(DAY), 2, "written down at once: closing the game doesn't give it back")
	var g := _lap()
	assert_true(b.end_try(DAY, g))
	assert_false(b.end_try(DAY, _slower(g, -1.0)), "it is over")
	assert_true(b.begin_try(DAY))
	assert_true(b.begin_try(DAY), "started again")
	assert_false(b.end_try(DAY, {}, "red"))
	assert_false(b.begin_try(DAY), "a fourth")
	assert_eq(b.tries(DAY).map(func(t): return t.why), ["", "left", "red"])
	assert_almost_eq(b.best_et(DAY), float(g.et), 0.0001)
	_set_day(DAY + 1)
	assert_eq(b.tries_left(TodaysRun.today()), 3)


func test_players_of_one_browser_have_their_own_tries():
	assert_eq(TodayBook.path_for({}), TodayBook.PATH)
	assert_ne(TodayBook.path_for({"name": "Ana", "code": "a", "token": "t"}), TodayBook.path_for({"name": "Bo", "code": "b", "token": "t"}))


func test_the_best_try_counts():
	var b := TodayBook.mine()
	var g := _lap()
	b.begin_try(DAY)
	b.end_try(DAY, g)
	b.begin_try(DAY)
	var quick := _lap(DAY, 5.0, 8)
	var better: bool = quick.et < g.et
	assert_eq(b.end_try(DAY, quick), better)
	assert_almost_eq(b.best_et(DAY), minf(g.et, quick.et), 0.0001)
	var again := TodayBook.new(BOOK)
	assert_almost_eq(again.best_et(DAY), b.best_et(DAY), 0.001)
	assert_false(again.best(DAY).is_empty(), "the ghost is back with its car")
	assert_eq(again.best(DAY).name, "You")


func test_only_a_week_is_kept_and_a_wrong_clock_gives_no_tries():
	var b := TodayBook.mine()
	for d in range(DAY - 9, DAY + 1):
		b.begin_try(d)
	assert_eq(b.days.size(), TodaysRun.KEEP_DAYS)
	assert_eq(b.tries_left(DAY), 2)
	for d in range(DAY + 50, DAY + 57):
		b.begin_try(d)
	b.begin_try(DAY)
	b.begin_try(DAY)
	assert_eq(b.tries_left(DAY), 1, "a day that was pushed out starts again only once")


func test_a_damaged_book_is_put_aside_and_every_field_is_checked():
	var b := TodayBook.mine()
	b.begin_try(DAY)
	b.end_try(DAY, _lap())
	var good: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BOOK))
	for k in [["last_day", "x"], ["in_a_row", -5], ["trophies", 1.0e18], ["missed", 3], ["against", "everybody"], ["longest", null]]:
		var d := good.duplicate(true)
		d[k[0]] = k[1]
		SafeFile.write(BOOK, JSON.stringify(d))
		var x := TodayBook.new(BOOK)
		assert_gte(x.in_a_row, 0)
		assert_gte(x.trophies, 0)
		assert_eq(x.tries_left(DAY), 2, k[0])
	var d := good.duplicate(true)
	d.days[str(DAY)].best.d[9] = 5000.0
	d.days[str(DAY)].tries.append_array([7, {}, {"et": "x"}, {"et": 1.0}])
	d.days["x"] = {}
	SafeFile.write(BOOK, JSON.stringify(d))
	var x := TodayBook.new(BOOK)
	assert_true(x.best(DAY).is_empty())
	assert_eq(x.tries_left(DAY), 0)
	SafeFile.write(BOOK, "{broken")
	assert_eq(TodayBook.new(BOOK).tries_left(DAY), 3)
	assert_true(FileAccess.file_exists(BOOK + ".bad"))


# --- days in a row ------------------------------------------------------------------------------

func _time_on(b: TodayBook, days: Array) -> void:
	for d in days:
		b._count_day(DAY + d)


func test_seven_days_in_a_row_make_a_trophy():
	var b := TodayBook.new("")
	_time_on(b, range(6))
	assert_eq([b.in_a_row, b.trophies], [6, 0])
	_time_on(b, [5, 6])
	assert_eq([b.in_a_row, b.trophies], [7, 1], "a second time on one day counts once")
	_time_on(b, range(7, 14))
	assert_eq(b.trophies, 2)


func test_one_missed_day_is_forgiven_but_not_two():
	var b := TodayBook.new("")
	_time_on(b, [0, 1, 3, 4])
	assert_eq(b.in_a_row, 4)
	assert_eq(b.row_on(DAY + 5), 4)
	assert_eq(b.row_on(DAY + 6), 0, "the second one isn't")
	_time_on(b, [6])
	assert_eq(b.in_a_row, 1)
	b = TodayBook.new("")
	_time_on(b, [0, 3])
	assert_eq(b.in_a_row, 1, "two days at once neither")
	b = TodayBook.new("")
	_time_on(b, [0, 1, 2, 4, 5, 6, 7])
	assert_eq([b.in_a_row, b.trophies, b.missed], [7, 1, false], "and after a trophy one is forgiven again")
	_time_on(b, [9])
	assert_eq(b.in_a_row, 8)


func test_only_a_time_counts():
	var b := TodayBook.mine()
	b.begin_try(DAY)
	b.end_try(DAY, {}, "red")
	assert_eq(b.row_on(DAY), 0)
	b.begin_try(DAY)
	b.end_try(DAY, _lap())
	assert_eq(b.row_on(DAY), 1)


# --- ghosts ----------------------------------------------------------------------------------------

func test_the_next_ghost_up():
	var pool := [{"name": "a", "et": 10.0}, {"name": "b", "et": 12.0}, {"name": "c", "et": 11.0}]
	assert_eq(NextGhost.after(pool, 0.0).name, "b", "no time yet: the slowest")
	assert_eq(NextGhost.after(pool, 11.5).name, "c")
	assert_eq(NextGhost.after(pool, 11.0).name, "a")
	assert_eq(NextGhost.after(pool, 10.0), {})
	var mine := {"name": "You", "et": 9.9}
	assert_eq(NextGhost.choose(NextGhost.NEXT, mine, pool), mine, "nobody is quicker: your own best")
	assert_eq(NextGhost.choose(NextGhost.BEST, {"name": "You", "et": 11.5}, pool).name, "You")
	assert_eq(NextGhost.choose(NextGhost.NOBODY, mine, pool), {})


func test_house_ghosts_are_three_in_order_and_always_the_same():
	var gaps := []
	for day in range(DAY, DAY + 12):
		var h := TodaysRun.house(day)
		assert_eq(h.map(func(g): return g.name), ["Easy ghost", "Good ghost", "Very good ghost"])
		assert_gt(float(h[0].et), float(h[1].et) + 0.02, "day %d" % day)
		assert_gt(float(h[1].et), float(h[2].et), "day %d" % day)
		gaps.append("%s %d m: %.3f  %.3f  %.3f" % [TodaysRun.plan(day).car, roundi(TodaysRun.plan(day).finish_m), h[0].et, h[1].et, h[2].et])
	gut.p("\n".join(gaps))
	var was: Array = TodaysRun.house(DAY).map(func(g): return g.et)
	TodaysRun._house.clear()
	assert_eq(TodaysRun.house(DAY).map(func(g): return g.et), was)


func test_a_ghost_that_leaves_with_you_is_at_the_line_after_its_own_time():
	var g := _lap()
	var you := DragRun.new(TodaysRun.spec(DAY), ChristmasTree.TreeType.PRO, 1)
	you.finish_m = TodaysRun.plan(DAY).finish_m
	var r := GhostRun.new(TodaysRun.spec(DAY), g)
	r.you = you
	r.finish_m = you.finish_m
	var d := AiDriver.new(AiProfile.get_profile("rookie"), 4)
	var there := 0.0
	while there == 0.0 and you.time_s < 60.0:
		you.step(d.input_for(you), 1.0 / 120.0)
		r.tree = you.tree
		r.step(null, 1.0 / 120.0)
		if you.phase < DragRun.Phase.RUNNING:
			assert_eq(r.front_m, float(g.front0))
		if r.phase == DragRun.Phase.FINISHED:
			there = r.time_s - you.launch_time_s()
	assert_almost_eq(there, float(g.et) + _roll(g), 0.06)


func _roll(g: Dictionary) -> float:
	return Ghost._passes(g, Timeslip.ROLLOUT_M)


# --- the server's checks ---------------------------------------------------------------------------

func _lobby(hall: Hall = null) -> Lobby:
	var lb := Lobby.new("k", hall if hall != null else Hall.new(""))
	for p in [1, 2]:
		lb.handle(p, {"t": "hello", "name": ["", "Ana", "Bo"][p], "key": "k", "version": NetProtocol.VERSION})
	lb.outbox.clear()
	return lb


func _told(lb: Lobby, t: String, peer := 0) -> Array:
	return lb.outbox.filter(func(o): return o.msg.t == t and (peer == 0 or o.to == peer)).map(func(o): return o.msg)


func _post(lb: Lobby, peer: int, run, day = DAY) -> void:
	lb.handle(peer, _wire({"run": run, "day": day}).merged({"t": "post_day"}, true))


func test_the_server_keeps_a_board_and_tells_who_asked():
	var lb := _lobby()
	var g := _lap()
	lb.handle(2, {"t": "get_day", "day": DAY})
	assert_eq(_told(lb, "day_board", 2)[0].rows, [])
	lb.outbox.clear()
	_post(lb, 1, g)
	assert_eq(_told(lb, "day_board").size(), 1, "only Bo asked: an older game gets nothing it doesn't know")
	var b: Dictionary = _told(lb, "day_board", 2)[0]
	assert_eq([b.day, b.of, b.place, b.rows.size(), b.rows[0].name], [DAY, 1, 0, 1, "Ana"])
	assert_false(b.rows[0].has("d"))
	lb.outbox.clear()
	lb.handle(2, {"t": "get_day_ghost", "day": DAY, "et": 0.0})
	var r: Dictionary = _wire(_told(lb, "day_ghost", 2)[0]).run
	assert_false(r.has("car"))
	assert_false(TodaysRun.whole(r, DAY).is_empty(), "the date gives it its car")
	lb.outbox.clear()
	lb.handle(1, {"t": "get_day_ghost", "day": DAY, "et": 0.0})
	assert_eq(_told(lb, "day_ghost", 1)[0].run, {}, "not your own")
	lb.handle(2, {"t": "get_day_ghost", "day": DAY, "et": float(g.et) - 0.5})
	assert_eq(_told(lb, "day_ghost", 2)[0].run, {}, "nobody is ahead")


func test_the_server_refuses_what_cant_be():
	var lb := _lobby()
	var g := _lap()
	var bad := {}
	for day in range(DAY + 1, DAY + 9):
		if TodaysRun.plan(day).car != TodaysRun.plan(DAY).car:
			bad["another car"] = _lap(day)
			break
	var x := g.duplicate(true)
	x.car.mass_kg -= 40.0
	bad["a lighter car"] = x
	x = g.duplicate(true)
	x.car.tyre_grip *= 1.01
	bad["better tyres"] = x
	x = g.duplicate(true)
	x.car.torque_curve[2][1] += 5.0
	bad["more power"] = x
	bad["a time its samples don't tell"] = _slower(g, -0.2)
	x = g.duplicate(true)
	x.d = range(g.d.size()).map(func(i): return g.d[i] * 1.5)
	x.v = range(g.v.size()).map(func(i): return g.v[i] * 1.5)
	x.mph = g.mph * 1.5
	x.et = Ghost.sampled_et(x, TodaysRun.plan(DAY).finish_m)
	bad["too quick, samples and all"] = x
	x = g.duplicate(true)
	x.v[30] = 400.0
	bad["a jump in speed"] = x
	x = g.duplicate(true)
	x.d.resize(40)
	x.v.resize(40)
	bad["only the start"] = x
	for k in ["et", "rt", "mph", "car", "d", "v", "start", "front0"]:
		x = g.duplicate(true)
		x.erase(k)
		bad["without " + k] = x
	bad["no run"] = 7
	for k in bad:
		_post(lb, 1, bad[k])
		assert_eq(lb.hall.days.runs(DAY).size(), 0, k)
	for day in [DAY - 2, DAY + 1, -1, 0.5, "x", null, INF, 1.0e300]:
		lb.handle(1, {"t": "post_day", "day": day, "run": g})
		lb.handle(1, {"t": "get_day", "day": day})
		lb.handle(1, {"t": "get_day_ghost", "day": day, "et": 1.0})
	lb.handle(1, {"t": "get_day_ghost", "day": DAY, "et": "x"})
	assert_eq(lb.hall.days.days.size(), 0)
	assert_eq(lb.outbox.size(), 0)
	_post(lb, 1, g)
	assert_eq(lb.hall.days.runs(DAY).size(), 1, "the honest one")


func test_small_differences_between_machines_are_let_through():
	var g := _lap()
	g.car.tyre_grip *= 1.0 + 1e-7
	g.car.torque_curve[1][1] *= 1.0 - 1e-7
	assert_true(TodaysRun.is_the_car(g.car, DAY))


func test_midnight():
	_set_day(DAY, 60)
	assert_true(TodaysRun.is_open(DAY - 1), "begun before midnight")
	assert_false(TodaysRun.is_open(DAY + 1))
	_set_day(DAY, 86400 - 60)
	assert_true(TodaysRun.is_open(DAY + 1), "their clock is ahead")
	assert_false(TodaysRun.is_open(DAY + 2))


func test_nobody_gets_better_more_often_than_they_have_tries():
	var b := DayBoard.new("")
	var g := _lap()
	assert_true(b.submit(DAY, "Ana", _slower(g, 0.3)))
	assert_false(b.submit(DAY, "ana", _slower(g, 0.4)), "slower")
	assert_true(b.submit(DAY, "ANA", _slower(g, 0.2)))
	assert_true(b.submit(DAY, "Ana", _slower(g, 0.1)))
	assert_false(b.submit(DAY, "Ana", g), "a fourth")
	assert_eq(b.rows(DAY).size(), 1)


func test_the_board_stays_small_and_survives_a_restart():
	var b := DayBoard.new(BOARD)
	var g := _lap()
	for i in DayBoard.KEEP_RUNS + 5:
		b.submit(DAY, "P%d" % i, _slower(g, 0.0005 * i))
	assert_eq(b.runs(DAY).size(), DayBoard.KEEP_RUNS)
	assert_false(b.submit(DAY, "Late", _slower(g, 0.045)), "slower than all that are kept")
	assert_eq(b.rows(DAY).size(), DayBoard.TOP)
	var m := b.message(DAY, "P30")
	assert_eq([m.place, m.of], [31, DayBoard.KEEP_RUNS])
	assert_eq(b.ahead(DAY, "P5", float(g.et) + 0.0025).name, "P4")
	var again := DayBoard.new(BOARD)
	assert_eq(again.runs(DAY).size(), DayBoard.KEEP_RUNS)
	assert_eq(again.rows(DAY)[0].name, "P0")
	gut.p("the file of %d runs: %d kB" % [DayBoard.KEEP_RUNS, FileAccess.get_file_as_bytes(BOARD).size() / 1024])
	_set_day(DAY + 6)
	assert_eq(DayBoard.new(BOARD).before(DAY + 6).map(func(r): return [r.day, r.name]), [[DAY, "P0"]])
	_set_day(DAY + 7)
	assert_eq(DayBoard.new(BOARD).days.size(), 0, "seven days are kept")
	_set_day(DAY)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BOARD))
	d.days[str(DAY)].runs.p0.et = 3.0
	d.days[str(DAY)].runs.p1 = "x"
	SafeFile.write(BOARD, JSON.stringify(d))
	assert_eq(DayBoard.new(BOARD).runs(DAY).size(), DayBoard.KEEP_RUNS - 2)
	SafeFile.write(BOARD, "[")
	assert_eq(DayBoard.new(BOARD).days, {})


func test_the_ladder_file_is_left_alone():
	var h := Hall.new("user://test_hall19.json")
	h.days.submit(DAY, "Ana", _lap())
	assert_true(FileAccess.file_exists("user://test_hall19_days.json"))
	assert_false(FileAccess.get_file_as_string("user://test_hall19.json").contains("days"))


func test_costly_messages_are_counted():
	for t in ["get_day", "post_day", "get_day_ghost"]:
		assert_true(NetServer.COSTLY.has(t))


func test_on_a_real_server_the_check_runs_beside():
	var lb := _lobby()
	lb.threaded = true
	lb.handle(1, {"t": "get_day", "day": DAY})
	_post(lb, 1, _lap())
	_post(lb, 1, _lap(DAY, 5.0, 8))
	assert_eq(lb.checks, 1, "one at a time")
	for i in 600:
		lb.tick(0.01)
		if not lb.hall.days.runs(DAY).is_empty():
			break
		OS.delay_msec(10)
	assert_eq(lb.hall.days.rows(DAY).map(func(r): return r.name), ["Ana"])


# --- the client ------------------------------------------------------------------------------------

func _online() -> void:
	Net.transport = func(m): sent.append(m)
	Net.receive({"t": "welcome", "id": 1.0, "server": "s"})
	Net.receive({"t": "lobby", "players": [{"id": 1.0, "name": "Ana", "room": 0.0}], "rooms": []})
	sent.clear()


func _of(t: String) -> Array:
	return sent.filter(func(m): return m.t == t)


func test_a_time_from_before_the_connection_is_sent_once():
	var b := TodayBook.mine()
	b.begin_try(DAY)
	b.end_try(DAY, _lap())
	_online()
	Net.receive({"t": "day_board", "day": float(DAY), "of": 0.0, "place": 0.0, "et": 0.0, "rows": [], "before": []})
	assert_eq(_of("post_day").size(), 1)
	assert_true(TodaysRun.is_the_car(_wire(_of("post_day")[0]).run.car, DAY))
	Net.receive({"t": "day_board", "day": float(DAY), "of": 0.0, "place": 0.0, "et": 0.0, "rows": [], "before": []})
	assert_eq(_of("post_day").size(), 1)


func test_a_bad_board_is_ignored():
	_online()
	for m in [{}, {"day": "x"}, {"day": DAY, "of": 1, "place": 1, "et": 1.0, "rows": 5, "before": []}]:
		Net.receive(m.merged({"t": "day_board"}))
		assert_eq(Net.day_board, {})
	Net.receive({"t": "day_board", "day": DAY, "of": 1, "place": 0, "et": 0.0, "rows": [3, {}, {"name": "x".repeat(99), "et": 9.0, "mph": 99.0}, {"name": "y", "et": INF, "mph": 1.0}], "before": [{"day": "x"}]})
	assert_eq(Net.day_board.rows.size(), 1)
	assert_eq(Net.day_board.rows[0].name.length(), 16)
	Net.receive({"t": "day_ghost", "day": DAY, "run": {"et": 1}})
	assert_eq(Net.day_ghost.run, {})


func test_the_screen_says_whose_board_it_is():
	assert_string_contains(TodayPage.whose(DAY), "Only your own times")
	_online()
	assert_string_contains(TodayPage.whose(DAY), "Only your own times")
	Net.receive({"t": "day_board", "day": DAY, "of": 4, "place": 2, "et": 12.0, "rows": [], "before": []})
	assert_eq(TodayPage.whose(DAY), "From the friends server. You are number 2 of 4.")


func test_the_friend_just_ahead_is_the_next_ghost():
	var h := TodaysRun.house(DAY)
	_online()
	var g := TodaysRun.bare(h[0])
	g.name = "Bo"
	g.et = float(h[0].et) + 0.02
	Net.receive(_wire({"day": DAY, "run": g}).merged({"t": "day_ghost"}, true))
	assert_eq(TodayTry.ghost_for(DAY).name, "Bo", "slower than the easy ghost, so the first to beat")
	TodayBook.mine().against = NextGhost.NOBODY
	assert_eq(TodayTry.ghost_for(DAY), {})


## With words a third longer than in English nothing runs out of its box.
func test_the_page_holds_longer_words():
	_online()
	var h := TodaysRun.house(DAY)
	TodayBook.mine().begin_try(DAY)
	TodayBook.mine().end_try(DAY, _lap())
	var rows := []
	for i in DayBoard.TOP:
		rows.append({"name": "WWWWWWWWWWWWWWWW", "et": float(h[0].et) + i, "mph": 99.0})
	Net.receive({"t": "day_board", "day": DAY, "of": 14, "place": 2, "et": 12.0, "rows": rows, "before": [{"day": DAY - 1, "name": "WWWWWWWWWWWWWWWW", "et": 12.0}]})
	var s: TodayScreen = add_child_autofree(TodayScreen.new())
	await wait_process_frames(2)
	for c in s.find_children("*", "", true, false):
		if (c is Label or c is Button) and c.text.length() > 3:
			c.text += " " + "lorem ipsum dolor sit amet consectetur adipiscing elit sed do eiusmod tempor incididunt ut labore et dolore magna aliqua".left(ceili(c.text.length() * 0.3))
	await wait_process_frames(3)
	var seen := 0
	for c: Control in s.find_children("*", "Control", true, false):
		if c is Label or c is Button:
			seen += 1
			assert_lte(c.get_global_rect().end.x, 436.0, c.text)
			assert_false(c.clip_text and c.get_minimum_size().x > c.size.x, c.text)
	assert_gt(seen, 30)
	assert_eq(s._scroll.scroll_vertical, 0, "the page starts at its top")


# --- the race ----------------------------------------------------------------------------------------

func _open_race() -> Node:
	var r: Node = add_child_autofree(load(RACE).instantiate())
	r.scene_changer = func(p): went.append(p)
	r.set_physics_process(false)
	return r


var _driver: AiDriver


func _drive(r: Node, nos := 1, error := 30.0) -> void:
	var p := AiProfile.new()
	p.shift_error_rpm = error
	p.nos_from_gear = nos
	p.reaction_mean_s = 0.05
	p.reaction_spread_s = 0.0
	_driver = AiDriver.new(p, 5)  # (a Callable doesn't keep it)
	r.human_input_override = _driver.input_for
	var guard := 0
	while r.run.phase != DragRun.Phase.FINISHED and guard < 120 * 60:
		r._physics_process(1.0 / 120.0)
		guard += 1
	r._physics_process(1.0 / 120.0)


## All of a career that is kept or shown.
func _snapshot() -> String:
	return JSON.stringify(Session.build_to_dict())


func test_a_career_never_notices():
	Session.start_career("normal", 7)
	Session.career.money = 4321
	Session.build.wear["tyres"] = 33.0
	Session.ghost = {"x": 1}
	Session.last_slip_lines = ["mine"] as Array[String]
	Session.save_build()
	Session.career.money = 4322  # not saved yet, and not our business
	var before := _snapshot()
	var file := FileAccess.get_file_as_string(Session.CAREER_SAVE)
	var b := Session.build
	var best := Net.own_best.runs.size()
	assert_eq(Session.begin_today(GARAGE), "")
	assert_null(Session.career)
	assert_ne(Session.build, b)
	var r := _open_race()
	_drive(r)
	assert_false(TodayBook.mine().tries(DAY).is_empty())
	assert_eq(TodayBook.mine().tries(DAY)[0].why, "", r.run.disqualified_reason)
	r.restart()
	_drive(r)
	Session.save_build()
	r.go_to_garage()
	assert_eq(went, [GARAGE])
	assert_eq(FileAccess.get_file_as_string(Session.CAREER_SAVE), file, "nothing was saved")
	assert_true(Session.end_today())
	assert_eq(Session.build, b)
	assert_eq(_snapshot(), before)
	assert_eq(Session.last_slip_lines, ["mine"] as Array[String])
	assert_eq(Session.ghost, {"x": 1})
	assert_eq(Net.own_best.runs.size(), best, "and it is no run of yours for the ladder")
	assert_false(Session.end_today())


func test_the_garage_is_as_it_was_after_it():
	Session.start_career("normal", 7)
	Session.place = "office"
	Session.last_stop = "garage"
	var g: Node = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(p): went.append(p)
	g.open_window("computer")
	g.open_window("today")
	var before := _snapshot()
	g.start_today()
	assert_eq(went, ["res://src/race/race.tscn"])
	assert_true(Session.is_today())
	var r := _open_race()
	r.go_to_garage()
	assert_eq(went.size(), 1, "the first press only asks")
	r.go_to_garage()
	assert_eq(went[-1], GARAGE)
	var back: Node = add_child_autofree(load(GARAGE).instantiate())
	assert_false(Session.is_today())
	assert_eq(_snapshot(), before)
	assert_true(back.window_open)
	assert_eq(back.tab, "today")
	assert_eq(TodayBook.mine().tries(DAY).map(func(t): return t.why), ["left"], "leaving used it")


func test_from_the_title_without_a_career():
	var sandbox := FileAccess.file_exists(Session.DEFAULT_SAVE)
	var t: Node = add_child_autofree(load(TITLE).instantiate())
	t.scene_changer = func(p): went.append(p)
	t.buttons.today.pressed.emit()
	assert_not_null(t.today)
	t.today.page.start_button.pressed.emit()
	assert_eq(went, ["res://src/race/race.tscn"])
	var r := _open_race()
	assert_eq(r.run.finish_m, TodaysRun.plan(DAY).finish_m)
	assert_eq(r.backdrop.venue_id, TodaysRun.plan(DAY).venue)
	assert_eq(NetProtocol.spec_to_dict(r.run.car.spec), NetProtocol.spec_to_dict(TodaysRun.spec(DAY)))
	_drive(r)
	r.go_to_garage()
	assert_eq(went[-1], TITLE)
	var back: Node = add_child_autofree(load(TITLE).instantiate())
	assert_not_null(back.today, "back at the board")
	assert_false(Session.career_exists())
	assert_eq(FileAccess.file_exists(Session.DEFAULT_SAVE), sandbox, "no sandbox save either")


func test_restarting_uses_a_try_and_the_last_one_cant_be_restarted():
	Session.begin_today(TITLE)
	var r := _open_race()
	var first: DragRun = r.run
	r.ask_restart()
	assert_eq(r.run, first, "asks first")
	r.ask_restart()
	assert_ne(r.run, first)
	r.ask_restart()
	r.ask_restart()
	assert_eq(TodayBook.mine().tries_left(DAY), 0)
	var last: DragRun = r.run
	r.ask_restart()
	r.ask_restart()
	r.toggle_tree()
	assert_eq(r.run, last)
	_drive(r)
	assert_eq(TodayBook.mine().tries(DAY).map(func(t): return t.why), ["left", "left", ""])
	r.restart()
	assert_eq(r.run, last, "no fourth")
	assert_null(r._today.card.next)
	assert_eq(Session.begin_today(TITLE), "No tries left today")


func test_a_red_light_has_no_time():
	Session.begin_today(TITLE)
	var r := _open_race()
	r.human_input_override = func(run):
		match run.phase:
			DragRun.Phase.STAGING:
				return RunInput.make(1.0, false)
			DragRun.Phase.RUNNING:
				return RunInput.make(1.0, false, run.car.engine_rpm >= run.car.spec.shift_light_rpm and not run.car.is_shifting)
		return RunInput.make(1.0, run.tree == null)
	var guard := 0
	while r.run.phase != DragRun.Phase.FINISHED and guard < 7200:
		r._physics_process(1.0 / 120.0)
		guard += 1
	r._physics_process(1.0 / 120.0)
	assert_eq(TodayBook.mine().tries(DAY)[0].why, "red")
	assert_eq(TodayBook.mine().best_et(DAY), 0.0)


func test_beat_a_ghost_and_the_next_one_is_loaded():
	var h := TodaysRun.house(DAY)
	Session.begin_today(TITLE)
	var r := _open_race()
	assert_eq(Session.ghost.name, "Easy ghost")
	assert_not_null(r._ghost_run)
	assert_eq(r.lane_views.size(), 2)
	_drive(r)
	var mine := TodayBook.mine().best_et(DAY)
	assert_lt(mine, float(h[0].et), "a decent driver beats the easy one")
	r.restart()
	assert_eq(Session.ghost, NextGhost.choose(NextGhost.NEXT, TodayBook.mine().best(DAY), h))
	assert_ne(Session.ghost.name, "Easy ghost")


func test_a_friends_race_takes_over_and_gives_everything_back():
	Session.start_career("normal", 7)
	var c := Session.career
	Session.begin_today(GARAGE)
	var r := _open_race()
	Net.pending_race = {"race_id": 1}
	r._physics_process(1.0 / 120.0)
	assert_eq(went, ["res://src/race/race.tscn"])
	Net.pending_race = {}
	Session.end_today()
	assert_eq(Session.career, c)


# --- test drives ---------------------------------------------------------------------------------------

func test_a_test_drive_against_the_next_ghost():
	Session.test_against = NextGhost.NEXT
	Session.test_drive_m = Timeslip.EIGHTH_M
	var r := _open_race()
	assert_eq(Session.ghost.name, "Easy ghost")
	_drive(r)
	var mine := float(Session.test_best(Timeslip.EIGHTH_M).et)
	var beaten := mine < float(Session.ghost.et)
	assert_not_null(r._ghost_card)
	r.restart()
	assert_true(Session.ghost.name == "You" or float(Session.ghost.et) < mine)
	assert_true(beaten)
	Session.test_against = NextGhost.BEST
	r.restart()
	assert_eq(Session.ghost.name, "You")
	assert_almost_eq(float(Session.ghost.et), mine, 0.0001)
	Session.test_against = NextGhost.NOBODY
	Session.ghost = {}
	r.restart()
	assert_null(r._ghost_run)
	assert_null(r._ghost_card)


func test_the_ladders_ghost_just_ahead_is_asked_for():
	_online()
	Net.receive({"t": "ladder", "classes": {"Street": [{"name": "Bo", "et": 10.0, "mph": 99.0}, {"name": "Cy", "et": 12.0, "mph": 99.0}, {"name": "Ana", "et": 12.5, "mph": 99.0}]}})
	NextGhost.ask_ladder("Street", 13.0)
	assert_eq(_of("get_ghost").map(func(m): return m.name), ["Cy"], "not your own")
	NextGhost.ask_ladder("Street", 9.0)
	NextGhost.ask_ladder("Open", 9.0)
	assert_eq(_of("get_ghost").size(), 1)


func test_lines_put_together_can_be_translated():
	var t := Lang.Lines.new()
	t.take({"Try %d of %d. %s": "Tentativa %d de %d. %s", "You race %s: %.3f s": "Corres contra %s: %.3f s", "Easy ghost": "o fantasma fácil", "%s. This try has no time.": "%s. Sem tempo.",
		"Red light": "Vermelho", "Next time you race %s: %.3f s.": "A seguir, %s: %.3f s.", "%d December %d": "%d de dezembro de %d", "Best: %.3f s at %.0f km/h": "Melhor: %.3f s a %.0f km/h",
		"Fitted: %s": "Montado: %s", "ET slicks": "Slicks", "Roll bar": "Arco", "From the friends server. You are number %d of %d.": "Do servidor. És o número %d de %d."})
	for l in [["Try 1 of 3. You race Easy ghost: 10.189 s", "Tentativa 1 de 3. Corres contra o fantasma fácil: 10.189 s"], ["Red light. This try has no time.", "Vermelho. Sem tempo."],
			["Next time you race Easy ghost: 8.748 s.", "A seguir, o fantasma fácil: 8.748 s."], ["17 December 2026", "17 de dezembro de 2026"], ["Best: 8.866 s at 255 km/h", "Melhor: 8.866 s a 255 km/h"],
			["Fitted: ET slicks, Roll bar", "Montado: Slicks, Arco"], ["From the friends server. You are number 2 of 14.", "Do servidor. És o número 2 de 14."]]:
		assert_eq(t.line(l[0]), l[1])
