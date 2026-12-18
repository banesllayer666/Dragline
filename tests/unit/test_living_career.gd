extends GutTest
## Tools as a matter of time, parts by post, other work, challenges and statistics.

var c: Career


func before_each():
	Session.start_career("normal", 5)
	c = Session.career
	c.money = 50000


func after_each():
	Challenges.enabled = false
	Session.career = null
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _garage() -> Node:
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	return g


func test_without_the_tool_it_takes_a_day_or_more():
	var gearbox: Part = PartCatalog.all().filter(func(p): return p.slot == "gearbox" and p.required_tool == "lift" and p.fits_car(Session.build.model))[0]
	var h := gearbox.install_hours
	assert_eq(c.fit_hours(gearbox), maxf(10.0, h * 3.0))
	var g := _garage()
	c.inventory.append(Career.make_item(gearbox.id, 0.0, ""))
	assert_eq(g.install_part_id(gearbox.id), "", "it can be done without")
	assert_eq(Session.build.parts.gearbox.id, gearbox.id)
	assert_eq(c.hours_left, 0.0, "the whole day went")
	assert_almost_eq(c.carry_hours, maxf(10.0, h * 3.0) - 10.0, 0.001)
	c.tools.append("lift")
	assert_eq(c.fit_hours(gearbox), h)


func test_ordered_parts_come_tomorrow_for_less():
	var g := _garage()
	var p := PartCatalog.get_part("drag_radial")
	assert_eq(g.order_new("drag_radial"), "")
	assert_eq(c.money, 50000 - roundi(p.price * 0.9))
	assert_eq(c.inventory.size(), 0)
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.orders.size(), 1)
	c.end_day()
	assert_eq(c.orders.size(), 0)
	assert_eq(c.inventory[0].part, "drag_radial")


func test_other_work_every_morning():
	var kinds := {}
	for s in 12:
		var x := Career.create("normal", s + 1)
		for d in 10:
			assert_eq(x.work.size(), WorkOrders.OFFERS)
			for w in x.work:
				kinds[w.kind] = true
				assert_gt(int(w.pay), 0)
				assert_gt(float(w.hours), 0.0)
				assert_ne(w.text, "")
			x.end_day()
	assert_eq(kinds.size(), WorkOrders.KINDS.size(), "all kinds come up")


func test_a_restoration_takes_days_and_pays():
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	c.work = [WorkOrders.make("restore", c, dice)] as Array[Dictionary]
	var w := c.work[0]
	c.tools.append("welder")
	assert_eq(WorkOrders.accept(c, w.id), "")
	var money := c.money
	var pay: int = w.pay
	var days := 0
	while not c.work.filter(func(x): return x.id == w.id).is_empty() and days < 8:
		WorkOrders.work(c, w.id)
		assert_eq(c.hours_left >= 0.0, true)
		if not c.work.filter(func(x): return x.id == w.id).is_empty():
			assert_eq(c.hours_left, 0.0)
			c.hours_left = 10.0
			days += 1
	assert_eq(c.money, money + pay)
	assert_between(days, 1, 4)


func test_work_without_the_tool_takes_three_times_as_long():
	var dice := RandomNumberGenerator.new()
	var w := WorkOrders.make("restore", c, dice)
	assert_eq(WorkOrders.hours_left(c, w), float(w.hours) * 3.0)
	c.tools.append("welder")
	assert_eq(WorkOrders.hours_left(c, w), float(w.hours))


func test_late_work_is_lost():
	var dice := RandomNumberGenerator.new()
	c.work = [WorkOrders.make("service", c, dice)] as Array[Dictionary]
	WorkOrders.accept(c, c.work[0].id)
	var id: int = c.work[0].id
	for d in 4:
		c.end_day()
	assert_true(WorkOrders.find(c, id).is_empty())


# --- challenges -------------------------------------------------------------------------

func test_three_challenges_and_new_ones():
	Challenges.enabled = true
	Challenges.morning(c)
	assert_eq(c.challenges.size(), 3)
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.challenges, c.challenges)
	c.challenges = [{"id": "three_nights", "n": 0, "due": 99}] as Array[Dictionary]
	var money := c.money
	var win := {"won": true, "event_won": true, "kind": "heads_up"}
	assert_eq(Challenges.race(c, win), [] as Array[String])
	Challenges.race(c, {"won": false, "kind": "heads_up"})
	Challenges.race(c, win)
	assert_eq(c.challenges[0].n, 2)
	assert_eq(Challenges.race(c, win).size(), 1)
	assert_eq(c.money, money + 500)
	assert_eq(c.challenges.size(), 0)
	assert_eq(c.challenges_done, 1)


## Every challenge can be done, and not by losing.
func test_every_challenge_has_a_race_that_does_it():
	var ace := {"won": true, "finished": true, "red_light": false, "reaction": 0.41, "used_nos": false, "perfect": true, "shifts": 3, "km": 150000, "origin": "junkyard",
		"category": "Classic", "kind": "bracket", "event_won": true, "best": true, "margin": 0.05, "rival_skill": 5, "street": true}
	for id in Challenges.ALL:
		if id == "busy_hands":
			continue
		var f := ace.duplicate()
		if id == "strip_regular":
			f.street = false
		if id == "truck_night":
			f.category = "Truck"
		assert_true(Challenges._fits(id, f), id)
		assert_false(Challenges._fits(id, {"won": false}), id)
	c.challenges = [{"id": "busy_hands", "n": 0, "due": 99}] as Array[Dictionary]
	Challenges.customer_paid(c, 400)
	assert_eq(c.challenges.size(), 1)
	assert_eq(Challenges.customer_paid(c, 250).size(), 1)


func test_missed_challenges_go():
	Challenges.enabled = true
	c.challenges = [{"id": "smooth", "n": 0, "due": 2}] as Array[Dictionary]
	c.day = 3
	Challenges.morning(c)
	assert_false(c.challenges.any(func(x): return x.id == "smooth" and x.due == 2))
	assert_eq(c.challenges.size(), 3)


# --- statistics ----------------------------------------------------------------------------

func test_money_is_kept_by_what_it_is_for():
	var b := c.records.books
	b.clear()
	c.earn(500, "Prize money (heads-up, P1)")
	c.spend(200, "Bought Drag radials")
	c.spend(150, "Heads-up entry")
	c.spend(80, "Ordered Race heads")
	assert_eq(b["Prize money"], [500, 0])
	assert_eq(b["Parts and tools"], [0, 280])
	assert_eq(b["Race entries"], [0, 150])
	var into := 0
	for g in b:
		into += b[g][0] - b[g][1]
	assert_eq(into, 70)


func test_real_ledger_lines_have_a_group():
	for t in ["Rent", "Utilities", "Wages: apprentice", "Salary: Lou Marsh", "Loan", "Loan repaid", "Buyout loan", "Won the bet", "Bet on tonight's race", "Travel to Minato Bay",
			"Police fine", "Sold the Kanzai Shiro", "Bought a Kanzai Shiro (classified)", "Bought a new Kanzai Shiro", "Part for Coach Briggs's car (cams)", "Coach Briggs paid for the repair",
			"Sponsor: Vortex Oil", "Body shop: wing", "Inspected a Kanzai Kite", "Challenge: Win three races", "Replace Stock cams", "Bought a welder", "Lou Marsh's share", "Let the apprentice go (3 days' wages)"]:
		assert_ne(Records.group_of(t), "Other", t)


## A race driven for real goes into the books with its time, its rival and its money.
func test_a_driven_race_is_recorded():
	var g := _garage()
	c.conditions = Conditions.standard()
	g.select_venue("mill_road")
	var pot := RaceTerms.pot(c, "heads_up", WorldData.venue("mill_road"), "rookie")
	assert_eq(g.start_heads_up("rookie"), "")
	var r: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	r.scene_changer = func(_p): pass
	r.set_physics_process(false)
	var ai := AiDriver.new(AiProfile.get_profile("champ"), 3)
	r.human_input_override = func(run): return ai.input_for(run)
	for i in 120 * 60:
		r._step_event()
		if r._results_shown:
			break
	assert_eq(c.records.races.size(), 1)
	var x: Dictionary = c.records.races[0]
	assert_eq([x.rival, x.venue, x.kind, x.car], ["rookie", "mill_road", "heads_up", "vortek_stinger_gt"])
	assert_gt(x.et, 5.0)
	assert_eq(x.pay, Career.CALLOUT_PRIZE + pot if x.won else 0, "the first win over somebody pays best, and the pot comes on top")
	assert_eq(c.records.against("rookie"), [int(x.won), int(not x.won)])
	assert_eq(c.records.days.size(), 1)
	var back := Records.from_dict(JSON.parse_string(JSON.stringify(c.records.to_dict())))
	assert_eq([back.races.size(), back.days, back.books], [1, c.records.days, c.records.books])
	assert_almost_eq(float(back.races[0].et), float(x.et), 0.001)


func test_bests_and_streaks():
	for i in 5:
		c.records.add_race({"day": i, "venue": "mill_road", "kind": "heads_up", "rival": "rookie", "won": i != 2, "place": 1, "of": 2, "et": 9.0 - i * 0.1, "rt": 0.5, "mph": 80.0,
			"finish": Timeslip.EIGHTH_M, "car": "kanzai_shiro" if i > 2 else "vortek_deuce", "pay": 10})
	assert_almost_eq(float(c.records.best(Timeslip.EIGHTH_M).et), 8.6, 0.001)
	assert_almost_eq(float(c.records.best(Timeslip.EIGHTH_M, "vortek_deuce").et), 8.8, 0.001)
	assert_true(c.records.best(Timeslip.QUARTER_M).is_empty())
	assert_eq(c.records.streaks(), [2, 2])
	assert_eq(c.records.by_car().size(), 2)


func test_old_careers_start_counting_now():
	var d := c.to_dict()
	for k in ["work", "challenges", "orders", "records", "next_work_id", "last_challenges", "challenges_done"]:
		d.erase(k)
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_not_null(back)
	assert_eq(back.records.races.size(), 0)
