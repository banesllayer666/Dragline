extends GutTest
## Road Week: signing up, the road, the track, the evening, the end, what the rest of the career does meanwhile, and that
## closing the game anywhere in it loses nothing.

const DT := 1.0 / 120.0

var c: Career
var went: Array = []


func before_each():
	went.clear()
	_career()


func after_each():
	Net.disconnect_from_server()
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.place = "garage"
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _career(difficulty := "normal", region := "sundown") -> void:
	Session.start_career(difficulty, 11)
	c = Session.career
	c.money = 9000
	c.world.unlocked.assign(["harlan", "sundown", "minato", "alpenfeld", "puerto", "karsk", "finals"].slice(0, WorldData.region(region).number))
	c.world.region = region


func _b() -> CarBuild:
	return Session.build


func _sign(kit := ["toolbox", "spares", "water"], picks := []) -> void:
	assert_eq(RoadWeek.sign_up(c, _b(), kit, picks), "")


## Through the road's trouble, to the gate.
func _arrive(how := "steady") -> void:
	assert_eq(RoadWeek.drive(c, _b(), how), "")
	c.road.event = {}


func _times(list: Array) -> void:
	for t in list:
		assert_eq(RoadWeek.go_to_line(c, _b()), "")
		assert_eq(RoadWeek.line_up(c, _b()), "")
		RoadWeek.note_pass(c, t)
		RoadWeek.back(c)


func _reload() -> void:
	assert_eq(Session.save_build(), OK)
	assert_true(Session.load_career())
	c = Session.career


func _open() -> Node:
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(p): went.append(p)
	return g


# --- who may, and what it says before ---------------------------------------------------------------

func test_from_the_second_region_and_once_in_28_days():
	_career("normal", "harlan")
	assert_ne(RoadWeek.refusal(c, _b()), "", "nobody in the first region has heard of it")
	assert_false(RoadWeek.known(c))
	c.world.unlocked.append("sundown")
	assert_ne(RoadWeek.refusal(c, _b()), "", "it starts further on")
	c.world.region = "sundown"
	assert_eq(RoadWeek.refusal(c, _b()), "")
	_sign()
	var start: int = c.road.start
	RoadWeek.give_up(c, _b())
	assert_string_contains(RoadWeek.refusal(c, _b()), "day %d" % (start + 28))
	c.day = start + 27
	assert_ne(RoadWeek.refusal(c, _b()), "")
	c.day = start + 28
	assert_eq(RoadWeek.refusal(c, _b()), "")


func test_why_not_is_always_said():
	c.money = 10
	assert_string_contains(RoadWeek.refusal(c, _b()), "entry")
	c.money = 9000
	c.carry_hours = 3.0
	assert_string_contains(RoadWeek.refusal(c, _b()), "work to finish")
	c.carry_hours = 0.0
	c.world.impound_until = c.day
	assert_string_contains(RoadWeek.refusal(c, _b()), "impounded")
	c.world.impound_until = 0
	_b().origin = "hot"
	assert_string_contains(RoadWeek.refusal(c, _b()), "papers")
	_b().origin = ""
	c.inventory.append(Career.make_item("stock_short_block", 0.0, ""))
	assert_string_contains(RoadWeek.sign_up(c, _b(), ["toolbox"], [0]), "Too much for the boot")
	assert_false(c.on_road())
	assert_eq(c.inventory.size(), 1)


func test_the_boot_holds_what_it_says():
	assert_eq(RoadWeek.boot_kg(_b()), 150.0)
	_b().install(PartCatalog.get_part("stripped"))
	assert_eq(RoadWeek.boot_kg(_b()), 190.0, "no back seat")
	assert_lt(RoadWeek.part_kg("roll_cage"), 0.0, "nobody takes a cage along")
	for s in RoadWeek.PART_KG:
		assert_true(Part.SLOTS.has(s), s)
	for m in CarCatalog.all():
		assert_true(RoadWeek.BOOT.has(m.category), m.category)
		assert_gte(RoadWeek.boot_kg(CarBuild.stock(m)), RoadWeek.weight(RoadWeek.USUAL_KIT, []), "%s: the usual kit fits everywhere" % m.id)


func test_weight_slows_the_road_and_not_the_strip():
	for id in ["street_radial", "stock_clutch", "stock_ignition"]:
		c.inventory.append(Career.make_item(id, 0.0, ""))
	_sign(["toolbox"], [])
	var empty := RoadWeek.leg_hours(c, _b(), "steady")
	var kind := RoadWeek._hard_on(c, _b()).clutch as float
	var pass_before := float(Tuner.pass_of(Session.race_spec()).et)
	c.inventory.append_array(c.road.home.inventory)
	assert_gt(RoadWeek.leg_hours(c, _b(), "steady"), empty)
	assert_gt(RoadWeek._hard_on(c, _b()).clutch as float, kind)
	assert_eq(float(Tuner.pass_of(Session.race_spec()).et), pass_before)


func test_what_stays_behind_is_told_and_true():
	c.staff.append("apprentice")
	c.staff_since["apprentice"] = 1
	c.day = 3  # Wednesday: Thursday to Monday on the road
	var say := str(RoadWeek.rules(c))
	assert_string_contains(say, "day 9")
	var bills := RoadWeek.bills_away(c, 4)
	assert_eq(bills, Career.RENT + Career.UTILITIES + roundi(300 * 3 / 7.0), "three days of work before leaving")
	assert_string_contains(say, Career.fmt_money(bills))
	_sign()
	var before := c.money
	for d in 5:
		_arrive()
		_times([12.5])
		RoadWeek.close_day(c, _b())
		RoadWeek.sleep(c, _b())
	assert_eq(c.day, 9)
	var paid := 0
	for e in c.ledger:
		if e.day == 7 and e.amount < 0:
			paid -= int(e.amount)
	assert_eq(paid, bills, "what the sheet said")
	assert_eq(c.money, before - bills + int(c.road.last.pay))
	# The rest of this week's wage: Tuesday to Sunday, the Monday away isn't paid.
	c.day = 14
	assert_eq(c.days_worked(1), 6)


func test_nobody_who_waits_loses_patience():
	c.accept_job(c.jobs[0].id)
	var job: Dictionary = c.jobs[0]
	WorkOrders.accept(c, int(c.work[0].id))
	var order: Dictionary = c.work[0]
	c.challenges.append({"id": "new_best", "n": 0, "due": 7})
	c.meet = {"region": "sundown", "until": 8, "et": 11.0, "order": ["player", "ivy_santos"]}
	c.deals.append({"name": "Night Owl Energy", "wins": 1, "misses": 1, "fresh": false})
	_b().warranty_day = 10
	c.day = 6  # over a Sunday
	job.due_day = 7
	order.due_day = 7
	_sign()
	for d in 5:
		_arrive()
		_times([12.5])
		RoadWeek.close_day(c, _b())
		RoadWeek.sleep(c, _b())
	assert_eq(c.day, 12)
	assert_eq(int(c.job(job.id).get("due_day", 0)), 12, "one day to go, as before")
	assert_eq(int(WorkOrders.find(c, int(order.id)).get("due_day", 0)), 12)
	assert_eq(int(c.challenges[0].due), 12)
	assert_eq(int(c.meet.until), 13)
	assert_eq(_b().warranty_day, 15)
	assert_eq([c.deal("Night Owl Energy").wins, c.deal("Night Owl Energy").misses], [1, 1], "that Sunday didn't count")


# --- the road -------------------------------------------------------------------------------------------

func test_five_different_strips_two_to_four_hours_apart():
	for region in WorldState.ORDER:
		var way := RoadWeek.route(region)
		assert_eq(way.size(), 5)
		for v in way:
			assert_true(WorldData.venue(v).legal)
			assert_eq(way.count(v), 1, v)
			assert_almost_eq(WorldData.venue(v).finish_m, Timeslip.QUARTER_M, 0.01)
	_sign([], [])
	for d in range(1, 6):
		c.road.day = d
		assert_between(RoadWeek.leg_hours(c, _b(), "steady"), 1.9, 4.1)
		assert_false(RoadWeek.weather(c).wet, "every day can be raced")
		assert_eq(RoadWeek.weather(c).to_dict(), RoadWeek.weather(c).to_dict())


func test_the_road_wears_the_car_by_how_it_is_driven_and_built():
	_sign()
	var sums := {}
	for how in RoadWeek.PACES:
		var b := CarSave.twin(_b())
		RoadWeek._wear(c, b, 200, RoadWeek.PACES[how].wear)
		sums[how] = float(b.wear.tyres)
	assert_lt(sums.easy, sums.steady)
	assert_lt(sums.steady, sums.hurry)
	assert_between(sums.steady, 1.0, 8.0, "a drive isn't the end of a set of tyres")
	var soft := CarSave.twin(_b())
	soft.install(PartCatalog.get_part("et_slick"))
	assert_gt(RoadWeek.soft_tyres(soft), 2.5)
	assert_eq(RoadWeek.soft_tyres(_b()), 1.0)
	assert_gt(RoadWeek.arrival(c, _b(), "easy"), RoadWeek.arrival(c, _b(), "hurry"))
	assert_gt(RoadWeek.risk(c, _b(), "hurry").p, RoadWeek.risk(c, _b(), "easy").p)


func test_trouble_is_earned():
	_sign()
	assert_lt(RoadWeek.risk(c, _b()).p, 0.05, "a sound car, a quiet road")
	for slot in _b().parts:
		_b().wear[slot] = 85.0
	assert_gt(RoadWeek.risk(c, _b()).p, 0.2)
	assert_lte(RoadWeek.risk(c, _b(), "hurry").p, RoadWeek.RISK_MOST)
	for slot in _b().parts:
		_b().wear[slot] = 0.0
	_b().wear["clutch"] = 90.0
	assert_eq(RoadWeek.risk(c, _b()).why[0][0], "clutch", "it says what it would be")


func test_settings_take_half_an_hour():
	_sign()
	_b().install(PartCatalog.get_part("t61_turbo"))
	c.road.tune = RoadWeek.engine_settings(_b())
	assert_false(RoadWeek.retuned(c, _b()))
	var at := RoadWeek.arrival(c, _b(), "steady")
	_b().tune.launch_rpm += 200.0
	assert_false(RoadWeek.retuned(c, _b()), "that is only the driver's foot")
	_b().tune.boost_psi += 2.0
	assert_true(RoadWeek.retuned(c, _b()))
	assert_almost_eq(RoadWeek.arrival(c, _b(), "steady"), at + 0.5, 0.001)
	_arrive()
	assert_false(RoadWeek.retuned(c, _b()), "done on the way")


func _stuck(slot: String, grave := false, kindness := false) -> void:
	c.road.stage = "track"
	c.hours_left = 12.0
	c.road.event = {"kind": "breakdown", "slot": slot, "grave": grave, "kindness": kindness}


func test_every_trouble_has_a_way_out_that_costs_no_money():
	_sign([], [])
	c.money = 0
	for slot in RoadWeek.KIND_OF:
		for grave in [false, true]:
			if grave and RoadWeek.NEVER_GRAVE.has(slot):
				continue
			_stuck(slot, grave)
			var open := RoadWeek.choices(c, _b()).filter(func(x): return RoadWeek.choice_refusal(c, x) == "")
			assert_gt(open.size(), 0, slot)
			assert_false(RoadWeek.event_text(c).contains("{"), RoadWeek.event_text(c))
			assert_gt(RoadWeek.event_text(c).length(), 20)
	_stuck("ignition")
	assert_eq(RoadWeek.answer(c, _b(), "lorry"), "", "no money for it")
	assert_false(c.road.event.is_empty())
	assert_ne(RoadWeek.answer(c, _b(), "nurse"), "")
	assert_eq(c.money, 0)
	assert_true(c.road.event.is_empty())


func test_a_spare_from_the_boot_settles_it():
	c.inventory.append(Career.make_item("stock_clutch", 5.0, ""))
	_sign(["toolbox"], [0])
	_b().wear["clutch"] = 70.0
	_stuck("clutch", true)
	assert_ne(RoadWeek.answer(c, _b(), "fit"), "")
	assert_almost_eq(float(_b().wear.clutch), 5.0, 0.01)
	assert_eq(c.inventory.size(), 1, "the old one lies in the boot")
	assert_gte(float(c.inventory[0].wear), 80.0)
	assert_lt(c.hours_left, 12.0)


func test_a_part_that_is_finished_keeps_the_car_in_the_pits():
	c.inventory.append(Career.make_item("stock_diff", 5.0, ""))
	_sign(["toolbox", "jack"], [0])
	_stuck("differential", true)
	c.hours_left = RoadWeek.BED - 8.0  # early: a factory diff takes hours to fit (Career.FACTORY_HOURS), and there is to be time for a pass after
	assert_lte(RoadWeek.BED - c.hours_left + 1.5 + Career.FACTORY_HOURS.differential * RoadWeek.work_factor(c), RoadWeek.CLOSES - RoadWeek.PASS_H)
	var money := c.money
	assert_ne(RoadWeek.answer(c, _b(), "lorry"), "")
	assert_eq(c.money, money - RoadWeek.lorry_price(c))
	assert_string_contains(RoadWeek.pass_refusal(c, _b()), "differential")
	var g := _open()
	assert_eq(g.fit_item(0) if g.has_method("fit_item") else "", "")
	# A differential takes its hours to change now (Repair.SLOT_HOURS): it may be too late for a pass today, but not for the part.
	assert_false(RoadWeek.pass_refusal(c, _b()).contains("differential"), "with the spare in it runs")


func test_hoses_water_and_kind_people():
	_sign(["toolbox", "spares", "water"], [])
	_stuck("fuel_system")
	assert_ne(RoadWeek.answer(c, _b(), "patch"), "")
	assert_eq(int(c.road.patches), 2)
	_stuck("heads")
	assert_ne(RoadWeek.answer(c, _b(), "water"), "")
	assert_false(c.road.water)
	_stuck("heads")
	assert_false(RoadWeek.choices(c, _b()).any(func(x): return x.id == "water"), "the can is empty")
	_stuck("gearbox", true, true)
	assert_ne(RoadWeek.answer(c, _b(), "kind"), "")
	assert_eq(RoadWeek.pass_refusal(c, _b()), "")
	assert_true(_b().faults.is_empty())
	_b().add_fault("ignition_coil", 100.0)
	_b().faults[0].diagnosed = true
	var h := c.hours_left
	assert_eq(RoadWeek.patch(c, _b(), "ignition_coil"), "")
	assert_true(_b().faults.is_empty())
	assert_almost_eq(c.hours_left, h - 1.0, 0.001)
	_b().add_fault("clutch_slip", 100.0)
	assert_ne(RoadWeek.patch(c, _b(), "clutch_slip"), "", "hoses don't mend a clutch")


func test_helping_somebody_is_paid_back():
	_sign()
	_arrive()
	var id: String = c.road.field[3].id
	c.road.event = {"kind": "stranded", "id": id}
	var h := c.hours_left
	var rep := c.reputation
	assert_ne(RoadWeek.answer(c, _b(), "pull"), "")
	assert_almost_eq(c.hours_left, h - 2.0, 0.001, "that is two passes fewer")
	assert_eq(c.road.favour, id)
	assert_gt(c.reputation, rep)
	_times([12.5])
	RoadWeek.close_day(c, _b())
	assert_eq(RoadWeek._rival(c, id).times.size(), 1, "they are still in it because of you")
	_b().wear["tyres"] = 80.0
	var gift := RoadWeek.favour_part(c, _b())
	assert_eq(PartCatalog.get_part(gift.part).slot, "tyres")
	RoadWeek.call_favour(c, _b())
	assert_eq(c.road.favour, "")
	assert_eq(c.inventory.size(), 1)
	assert_true(RoadWeek.favour_part(c, _b()).is_empty(), "once")
	_stuck("clutch")
	c.road.favour = id
	_b().wear["clutch"] = 90.0
	assert_ne(RoadWeek.answer(c, _b(), "favour"), "")
	assert_lte(float(_b().wear.clutch), 35.0)


func test_driving_on_has_its_price():
	var out := 0
	for s in 12:
		_career()
		c.rng.seed = s
		_sign()
		_arrive()
		c.road.event = {"kind": "stranded", "id": c.road.field[2].id}
		assert_ne(RoadWeek.answer(c, _b(), "pass"), "")
		assert_true(c.road.cold)
		out += int(int(c.road.field[2].out) > 0)
		assert_false(RoadWeek._breakdown(c, _b(), [["clutch", 1.0]], RoadWeek._dice(c, "x")).kindness, "nobody stops for you either")
	assert_between(out, 2, 10, "about half of them don't make it")


# --- the track -------------------------------------------------------------------------------------------

func test_an_hour_a_pass_from_noon_to_five():
	_sign()
	_arrive("hurry")
	c.hours_left = 24.0 - 10.5
	assert_eq(RoadWeek.passes_left(c, _b()), 5)
	_times([12.9])
	assert_almost_eq(c.clock_h(), 13.0, 0.001, "nobody runs before noon")
	_times([12.6, 12.8, 13.1])
	assert_eq(RoadWeek.passes_left(c, _b()), 1)
	_times([12.7])
	assert_ne(RoadWeek.go_to_line(c, _b()), "")
	assert_almost_eq(float(c.road.best), 12.6, 0.0001, "the best one counts")
	assert_eq(int(c.road.passes), 5)
	RoadWeek.close_day(c, _b())
	assert_eq(c.road.stage, "evening")
	assert_eq(c.road.mine, [12.6])
	assert_almost_eq(c.hours_left, 7.0, 0.001)


func test_lining_up_again_is_free_until_you_leave():
	_sign()
	_arrive()
	c.hours_left = 11.0
	RoadWeek.go_to_line(c, _b())
	RoadWeek.line_up(c, _b())
	assert_almost_eq(c.hours_left, 10.0, 0.001)
	RoadWeek.line_up(c, _b())
	RoadWeek.line_up(c, _b())
	assert_almost_eq(c.hours_left, 10.0, 0.001)
	RoadWeek.note_pass(c, 0.0)
	RoadWeek.line_up(c, _b())
	assert_almost_eq(c.hours_left, 9.0, 0.001)


func test_the_class_holds_all_week():
	_sign()
	assert_eq(c.road["class"], "Street")
	_arrive()
	for id in ["t76_turbo", "race_fuel", "roll_cage"]:
		_b().install(PartCatalog.get_part(id))
	_b().tune.boost_psi = 14.0
	assert_string_contains(RoadWeek.pass_refusal(c, _b()), "Too strong for Street")
	_b().tune.boost_psi = 0.0
	assert_false(RoadWeek.pass_refusal(c, _b()).contains("Street"), "turned down it may run")
	var worn := CarSave.twin(_b())
	for slot in worn.parts:
		worn.wear[slot] = 100.0
	assert_eq(RoadWeek.class_of(worn), RoadWeek.class_of(_b()), "a tired car can't hide in a lower class")


func _race() -> Node:
	var r: Node = load("res://src/race/race.tscn").instantiate()
	r.scene_changer = func(p): went.append(p)
	add_child_autofree(r)
	r.set_physics_process(false)
	return r


func _drive(r: Node) -> void:
	var ai := AiDriver.new(AiProfile.get_profile("veteran"), 5)
	r.human_input_override = func(run): return ai.input_for(run)
	var guard := 0
	while r.run != null and r.run.phase != DragRun.Phase.FINISHED and guard < 120 * 60:
		r._step_solo()
		guard += 1


func test_you_drive_the_passes_yourself():
	_sign()
	_arrive()
	c.hours_left = 24.0 - 14.0  # time for three
	var g := _open()
	assert_eq(g._road.to_the_line(), "")
	assert_eq(went, ["res://src/race/race.tscn"])
	var r := _race()
	assert_eq(r.backdrop.venue_id, RoadWeek.venue(c).id)
	assert_true(r.backdrop.has_art())
	assert_almost_eq(r.run.finish_m, Timeslip.QUARTER_M, 0.01)
	assert_almost_eq(c.hours_left, 9.0, 0.001, "the hour is gone when you roll to the line")
	var wear := float(_b().wear.get("tyres", 0.0))
	_drive(r)
	assert_true(r.run.timeslip.is_complete())
	assert_almost_eq(float(c.road.best), r.run.timeslip.et_s(), 0.001)
	assert_gt(float(_b().wear.tyres), wear, "a pass like any other for the car")
	assert_gt(_b().notebook.size(), 0)
	var races: int = c.records.sums.races
	r.restart()
	_drive(r)
	r.restart()
	_drive(r)
	assert_eq(int(c.road.passes), 3)
	r.restart()
	assert_null(r.run, "the track has closed")
	assert_true(r.timeslip_panel.visible)
	assert_eq(c.records.sums.races, races, "no race won, none lost")
	var day := c.day
	_open()
	assert_true(c.night.is_empty())
	assert_eq(c.day, day, "passes don't end the day")
	assert_eq(c.road.stage, "track")


func test_closing_the_game_at_the_line_costs_the_hour():
	_sign()
	_arrive()
	c.hours_left = 10.0
	var g := _open()
	g._road.to_the_line()
	_race()
	_reload()  # the window is closed before the light
	assert_almost_eq(c.hours_left, 9.0, 0.001)
	var again := _open()
	assert_true(c.night.is_empty())
	assert_eq(again.tab, "roadweek")
	assert_eq(RoadWeek.pass_refusal(c, _b()), "")


# --- evening and end --------------------------------------------------------------------------------------

func test_only_what_is_in_the_boot():
	c.tools.assign(["lift", "welder", "dyno"])
	for id in ["street_radial", "race_cam"]:
		c.inventory.append(Career.make_item(id, 10.0, ""))
	_sign(["toolbox"], [0])
	assert_eq(c.inventory.size(), 1)
	assert_eq(c.tools, [] as Array[String], "the lift stays at home")
	assert_string_contains(Session.can_work(0.5, 50), "boot")
	var g := _open()
	for t in g.TABS:
		g.close_window()
		g.open_window(t)
		assert_eq(g.window_open, RoadWeekPage.OPEN.has(t), t)
	assert_eq(g.run_test("multimeter"), ["The test instruments stayed at home"])
	assert_string_contains(g.replace_part("clutch"), "boot")
	assert_ne(g.buy_new("race_cam"), "")
	assert_ne(Session.drive_car(0), "")
	assert_ne(g.test_drive(Timeslip.QUARTER_M), "")
	assert_ne(c.start_night("heads_up", "sundown_speedway", "ivy_santos"), "")
	assert_ne(c.travel("harlan"), "")
	var day := c.day
	g.rest()
	g.wait_until("night")
	assert_eq(c.day, day)
	assert_false(c.midnight)
	var h := c.hours_left
	assert_eq(g.fit_item(0), "")
	assert_eq(_b().parts.tyres.id, "street_radial")
	assert_lt(c.hours_left, h)
	RoadWeek.give_up(c, _b())
	assert_eq(c.tools, ["lift", "welder", "dyno"] as Array[String])
	assert_eq(c.inventory.size(), 2, "everything is back on the shelf")


func test_a_tool_box_and_a_jack():
	c.inventory.append(Career.make_item("street_clutch", 0.0, ""))
	var p := PartCatalog.get_part("street_clutch")
	_sign([], [0])
	assert_almost_eq(c.fit_hours(p), maxf(Career.NO_TOOL_MIN, p.install_hours * 2.0 * Career.NO_TOOL_FACTOR), 0.01)
	c.road.kit = ["toolbox", "jack"]
	c.tools.append("lift")
	assert_almost_eq(c.fit_hours(p), p.install_hours, 0.01)


func test_the_table_ranks_by_average_and_days():
	_sign()
	var f: Array = c.road.field
	assert_eq(f.size(), 7)
	for i in 7:
		f[i].times = [12.0 + i * 0.1, 12.0 + i * 0.1]
	f[0].out = 3
	f[0].times = [11.0, 11.0]
	f[1].out = 2
	f[1].times = [10.5]
	c.road.mine = [12.25, 12.25]
	var rows := RoadWeek.table(c)
	assert_eq(rows.map(func(x): return x.id), [f[2].id, "you", f[3].id, f[4].id, f[5].id, f[6].id, f[0].id, f[1].id])
	assert_eq(RoadWeek.place_of(rows), 2)


func test_a_whole_week_ends_with_a_cup_a_line_and_the_money():
	_sign()
	var start := c.day
	for d in 5:
		assert_eq(c.day, start + d)
		assert_eq(int(c.road.day), d + 1)
		_arrive("easy")
		_times([9.0])
		RoadWeek.close_day(c, _b())
		assert_eq(c.road.mine.size(), d + 1)
		RoadWeek.sleep(c, _b())
	assert_false(c.on_road())
	assert_eq(c.day, start + 5)
	var last: Dictionary = c.road.last
	assert_eq([int(last.place), int(last.days)], [1, 5])
	assert_eq(int(last.pay), RoadWeek.prize("sundown", "Street", 1))
	assert_eq(c.records.cups.size(), 1)
	assert_string_contains(RoadWeek.honour_text(_b().honours[0]), "Finished Road Week, day 5")
	assert_almost_eq(c.hours_left, c.day_hours(), 0.001, "a normal morning")
	assert_almost_eq(c.clock_h(), 8.0, 0.001)
	# For ever: in storage, saved, and in another career's garage.
	var back := CarSave.parse(Career.clean_car(CarSave.to_dict(_b(), Session.livery)))
	assert_eq(back.honours, _b().honours)
	var g := _open()
	assert_true(g.place_view.things.any(func(t): return t.id == "cups"))
	g.open_window("car", "mine")
	assert_true(g.find_children("*", "Label", true, false).any(func(l): return l.text.begins_with("Finished Road Week, day 5")))


func test_no_time_ends_it_with_something_for_the_days_before():
	_sign()
	_arrive()
	_times([12.5])
	RoadWeek.close_day(c, _b())
	RoadWeek.sleep(c, _b())
	_arrive()
	_times([0.0])
	var money := c.money
	var day := c.day
	RoadWeek.close_day(c, _b())
	assert_false(c.on_road())
	assert_eq(c.day, day + 1)
	assert_eq(int(c.road.last.place), 0)
	assert_gt(RoadWeek.consolation("sundown", "Street", 1), 0)
	assert_eq(int(c.road.last.pay), RoadWeek.consolation("sundown", "Street", 1))
	assert_gte(c.money, money)
	assert_true(_b().honours.is_empty())
	assert_true(c.records.cups.is_empty())


func test_giving_up_works_at_any_hour():
	for when in ["morning", "road", "track", "evening"]:
		_career()
		c.inventory.append(Career.make_item("race_cam", 0.0, ""))
		c.inventory.append(Career.make_item("stock_clutch", 0.0, ""))
		_sign(["toolbox"], [1])
		if when != "morning":
			_arrive()
		if when == "road":
			c.road.event = {"kind": "breakdown", "slot": "clutch", "grave": true, "kindness": false}
		if when == "evening":
			_times([12.5])
			RoadWeek.close_day(c, _b())
		var day := c.day
		RoadWeek.give_up(c, _b())
		assert_false(c.on_road(), when)
		assert_eq(c.day, day + 1, when)
		assert_eq(c.inventory.size(), 2, when)
		assert_eq(c.start_night("heads_up", "sundown_speedway", "ivy_santos"), "", "the career goes on")


func test_no_money_at_all_still_gets_you_there():
	_sign([], [])
	c.money = 0
	c.day = 6
	_arrive()
	_times([12.5])
	RoadWeek.close_day(c, _b())
	RoadWeek.sleep(c, _b())
	c.day = 7  # and now the bills
	_arrive()
	_times([12.5])
	RoadWeek.close_day(c, _b())
	RoadWeek.sleep(c, _b())
	assert_true(c.on_road(), "the bank pays, as at home")
	assert_gt(c.loan, 0)
	assert_string_contains(str(c.road.said), "bank")
	assert_eq(RoadWeek.drive(c, _b(), "easy"), "")


func test_hardcore_can_end_on_the_road():
	_career("hardcore")
	c.day = 6
	_sign()
	c.money = 0
	c.loan = Career.LOAN_LIMIT[c.difficulty]
	_arrive()
	_times([12.5])
	RoadWeek.close_day(c, _b())
	RoadWeek.sleep(c, _b())
	assert_true(c.over)
	assert_false(c.on_road())
	var g := _open()
	assert_false(g.window_open)


# --- saving --------------------------------------------------------------------------------------------------

## The whole week with the game closed and loaded at every step, against the same week played in one go.
func test_saving_and_loading_on_every_day():
	var ends := []
	for closing in [false, true]:
		_career()
		c.inventory.append(Career.make_item("stock_clutch", 5.0, ""))
		c.inventory.append(Career.make_item("race_cam", 5.0, ""))
		c.tools.assign(["lift", "dyno"])
		_sign(["toolbox", "spares", "jack"], [0])
		for d in 5:
			if closing:
				_reload()
			assert_true(c.on_road())
			assert_eq(int(c.road.day), d + 1)
			assert_eq(RoadWeek.drive(c, _b(), "steady"), "")
			if closing:
				_reload()
			while not c.road.event.is_empty():
				var ways := RoadWeek.choices(c, _b()).filter(func(x): return RoadWeek.choice_refusal(c, x) == "" and x.id != "home")
				RoadWeek.answer(c, _b(), ways[0].id)
				if closing:
					_reload()
			c.road.laid = ""
			_times([12.0 + d * 0.1])
			if closing:
				_reload()
			RoadWeek.close_day(c, _b())
			if closing:
				_reload()
			assert_eq(c.road.stage, "evening")
			RoadWeek.sleep(c, _b())
		if closing:
			_reload()
		assert_false(c.on_road())
		assert_eq(c.tools, ["lift", "dyno"] as Array[String])
		assert_eq(c.inventory.size(), 2)
		ends.append([c.day, c.money, c.road.last.place, snappedf(c.road.last.avg, 0.0001), c.road.last.rows.map(func(x): return [x.id, snappedf(x.avg, 0.001), x.out]), c.records.cups.size(), _b().honours.size(), _b().km])
	assert_eq(ends[0], ends[1], "closing the game changes nothing")


func test_a_spoilt_save_comes_home_with_everything():
	c.inventory.append(Career.make_item("stock_clutch", 5.0, ""))
	c.inventory.append(Career.make_item("race_cam", 5.0, ""))
	c.tools.assign(["lift"])
	_sign(["toolbox"], [0])
	var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	for spoil in [["route", []], ["field", "x"], ["class", 4], ["stage", "moon"], ["day", "two"]]:
		var bad := d.duplicate(true)
		bad.road[spoil[0]] = spoil[1]
		var back := Career.from_dict(bad)
		assert_false(back.on_road(), spoil[0])
		assert_eq(back.inventory.size(), 2, spoil[0])
		assert_eq(back.tools, ["lift"] as Array[String], spoil[0])
	assert_true(Career.from_dict(d).on_road())
	for junk in [null, 3, "x", [], {}, {"on": true}]:
		var bad := d.duplicate(true)
		bad.road = junk
		assert_not_null(Career.from_dict(bad))


func test_twice_saved_is_the_same():
	_sign()
	_arrive()
	_times([12.4])
	var one := JSON.stringify(Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict()))).to_dict())
	var two := JSON.stringify(Career.from_dict(JSON.parse_string(one)).to_dict())
	assert_eq(one, two)


# --- a career without it, and the money -------------------------------------------------------------------------

func test_a_career_that_never_signs_up_is_the_same():
	_career("normal", "minato")
	for d in 16:
		if d == 3:
			c.staff.append("apprentice")
			c.staff_since["apprentice"] = c.day
		assert_eq(c.days_worked(0), (c.day - 1) % 7 + 1)
		c.end_day()
	assert_eq(c.road, {})
	assert_eq(c.to_dict().road, {})
	assert_true(c.records.cups.is_empty())
	var g := _open()
	assert_false(g.place_view.things.any(func(t): return t.id == "cups"))
	assert_eq(g.place_view.get_children().filter(func(n): return n.has_meta("road_cup")).size(), 0)


func test_new_game_plus_keeps_the_cups():
	c.records.cups.append({"what": "road_week", "day": 40, "region": "minato", "class": "Open", "place": 2, "avg": 10.1, "car": "vortek_stinger_gt"})
	c.world.won = true
	assert_eq(Session.start_new_game_plus(3), "")
	assert_eq(Session.career.records.cups.size(), 1)
	assert_eq(Session.career.road, {})


## Against five ordinary days of a decent player (RoadWeekBot.ORDINARY), in the class most cars of a region run in.
func test_prizes_are_worth_the_week_and_not_much_more():
	for region in WorldState.ORDER.slice(1):
		var normal: int = RoadWeekBot.ORDINARY[region]
		var first := RoadWeek.prize(region, "Open", 1) - roundi(RoadWeek.ENTRY * RoadWeek.region_mult(region))
		var middle := RoadWeek.prize(region, "Open", 4) - roundi(RoadWeek.ENTRY * RoadWeek.region_mult(region))
		gut.p("%s: a normal five days %s, Road Week first %s (x%.2f), fourth %s (x%.2f)" % [region, Career.fmt_money(normal), Career.fmt_money(first), float(first) / normal, Career.fmt_money(middle), float(middle) / normal])
		assert_between(float(first) / normal, 1.15, 1.55, region)
		assert_between(float(middle) / normal, 0.7, 1.1, region)
	for cls in Ghost.CLASSES:
		for place in range(1, 8):
			assert_gt(RoadWeek.prize("sundown", cls, place), RoadWeek.prize("sundown", cls, place + 1))
		assert_gt(RoadWeek.prize("sundown", cls, 8), RoadWeek.consolation("sundown", cls, 4), "getting there always pays more")


## Three kinds of car, driven and tuned softly and hard: soft gets there more often, hard is quicker, and which of them pays depends on the
## car. ROAD_WEEKS=200 for the long version.
func test_soft_and_hard_both_have_their_moments():
	var n := OS.get_environment("ROAD_WEEKS").to_int() if OS.get_environment("ROAD_WEEKS") != "" else 8
	var all := {}
	for kind in RoadWeekBot.CARS:
		var seen := {}
		for how in RoadWeekBot.WAYS:
			var r := RoadWeekBot.many(kind, how, n)
			assert_false(r.has("no"), str(r.get("no", "")))
			if r.has("no"):
				continue
			seen[how] = r
			gut.p("%s, %s (%s): finished %d%%, place %.1f, won %d%%, %.1f days, %s a week %s" % [kind, how, r["class"], roundi(r.finished * 100.0), r.place, roundi(r.wins * 100.0), r.days, Career.fmt_money(roundi(r.pay)), r.ends])
			assert_between(r.place, 1.0, 7.5)
			assert_gt(r.finished, 0.3)
		all[kind] = seen
	if n >= 50:
		for kind in all:
			assert_gt(all[kind].soft.finished, all[kind].hard.finished, "%s: soft gets there" % kind)
		assert_true(all.values().any(func(x): return x.soft.pay > x.hard.pay), "soft is the better way for one of them")
		assert_true(all.values().any(func(x): return x.hard.pay > x.soft.pay), "and hard for another")
	Session.reset_to_stock()


# --- screens -----------------------------------------------------------------------------------------------------

func test_the_screen_leads_through_a_week():
	var g := _open()
	g.go_to("diner")
	g._use_thing(Places.ALL.diner.exits[0])
	assert_eq(g.tab, "roadweek")
	var page: RoadWeekPage = g._road
	page.toggle_kit("rope")
	assert_true(page.kit.has("rope"))
	assert_eq(page.sign_up(), "")
	assert_true(c.on_road())
	assert_eq(g.place, "garage")
	assert_true(g.window_open)
	g.go_to("town")
	assert_eq(g.place, "garage", "there is no town out there")
	g.open_window("roadweek", "today")
	for d in 5:
		page.drive("steady")
		while not c.road.event.is_empty():
			page.answer(RoadWeek.choices(c, _b()).filter(func(x): return RoadWeek.choice_refusal(c, x) == "" and x.id != "home")[0].id)
		c.road.laid = ""
		_times([12.2])
		g._refresh()
		g.open_window("service")
		assert_true(g._test_buttons.scan.disabled, "no instruments along")
		g.go_back()
		assert_eq(g.tab, "roadweek", "back to the road book")
		page.close_day()
		page.sleep()
	assert_false(c.on_road())
	assert_eq(g._pages.roadweek.now, "table")
	assert_string_contains(g.race_message, "Road Week")
	g.go_back()
	assert_false(g.window_open)
	g.open_window("service")
	assert_false(g._test_buttons.scan.disabled, "at home they are where they were")
	assert_string_contains(g._test_buttons.scan.text, "$60")
	g.go_to("town")
	assert_eq(g.place, "town")


## Nothing sticks out at the side, with every text a third longer too: other languages need more room.
func test_every_stage_fits_the_screen():
	var g := _open()
	for id in ["street_radial", "stock_diff", "ceramic_clutch"]:
		c.inventory.append(Career.make_item(id, 33.0, "", "kessler"))
	var looks: Array[String] = []
	for s in g.sections("roadweek"):
		g.open_window("roadweek")
		g.show_section("roadweek", s)
		looks.append_array(await _sticking_out(g, "home " + s))
	g._road.sign_up()
	for stage in ["morning", "track", "evening", "trouble", "stranded"]:
		c.road.event = {}
		c.road.stage = stage if stage in ["morning", "track", "evening"] else "track"
		c.road.mine = [12.345] if stage == "evening" else []
		c.road.favour = c.road.field[1].id
		if stage == "trouble":
			c.road.event = {"kind": "breakdown", "slot": "suspension_front", "grave": true, "kindness": true}
		elif stage == "stranded":
			c.road.event = {"kind": "stranded", "id": c.road.field[0].id}
		for s in g.sections("roadweek"):
			g.open_window("roadweek")
			g.show_section("roadweek", s)
			looks.append_array(await _sticking_out(g, "%s %s" % [stage, s]))
		g.close_window()
		looks.append_array(await _sticking_out(g, stage + " place"))
	for l in looks:
		gut.p(l)
	assert_eq(looks.size(), 0)


func _sticking_out(g: Node, where: String) -> Array[String]:
	await wait_process_frames(2)
	var page: Control = g._panels.roadweek if g.window_open else g.place_view
	for x in page.find_children("*", "Control", true, false):
		if (x is Label or x is Button) and not x.is_queued_for_deletion() and RegEx.create_from_string("[a-z]{3}").search(x.text) != null and not x.has_meta("longer"):
			x.set_meta("longer", true)
			x.text += " " + x.text.left(x.text.length() / 3)
	await wait_process_frames(2)
	var out: Array[String] = []
	for x: Control in g.find_children("*", "Control", true, false):
		if not (x is BaseButton or x is Label) or not x.is_visible_in_tree() or x.is_queued_for_deletion() or x.has_meta("thing"):
			continue
		if g.window_open and g.place_view.is_ancestor_of(x):
			continue
		var r := x.get_global_rect()
		if r.position.x < -1.0 or r.end.x > (441.0 if g.window_open and r.position.y > 22.0 else 481.0):
			out.append("%s: '%s' x %d..%d" % [where, x.text.left(40), r.position.x, r.end.x])
	return out


func test_everything_can_be_reached_without_a_mouse():
	_sign()
	var g := _open()
	for stage in ["morning", "track", "evening"]:
		c.road.stage = stage
		c.road.mine = [12.3] if stage == "evening" else []
		g.open_window("roadweek", "today")
		await wait_process_frames(2)
		var stops: Array = g._stops()
		assert_gt(stops.size(), 4, stage)
		assert_true(get_viewport().gui_get_focus_owner() != null and stops.has(get_viewport().gui_get_focus_owner()), stage)
		assert_false(get_viewport().gui_get_focus_owner().get_meta("risky", false), "not on something that can't be undone")
