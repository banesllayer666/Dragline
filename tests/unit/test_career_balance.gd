extends GutTest
## Stage-6 economy intent, measured with headless career bots over 8 weeks on Normal.

const WEEKS := 8


## A competent mechanic: knows the right test and part. A careless one replaces a random part.
func _play(seed: int, competent: bool) -> Career:
	var c := Career.create("normal", seed)
	var slots: Array = (load(Career.STOCK_MODEL) as CarModel).stock_parts.keys()
	for d in WEEKS * 7:
		var guard := 0
		while guard < 10:
			guard += 1
			var offers := c.jobs.filter(func(j): return not j.accepted)
			if not offers.is_empty() and c.jobs.filter(func(j): return j.accepted).size() < Career.JOB_BAY:
				c.accept_job(offers[0].id)
			var bay := c.jobs.filter(func(j): return j.accepted)
			if bay.is_empty():
				break
			var j: Dictionary = bay[0]
			var f := FaultCatalog.get_fault(j.fault)
			if c.hours_left < Career.JOB_TEST_HOURS[f.test] + Career.JOB_REPLACE_HOURS:
				break
			c.job_test(j.id, f.test)
			c.job_replace(j.id, f.slot if competent else slots[c.rng.randi_range(0, slots.size() - 1)])
			c.deliver(j.id)
		c.end_day()
	return c


func _income_per_week(c: Career) -> float:
	var total := 0
	for e in c.ledger:
		if e.text.ends_with("paid for the repair"):
			total += e.amount - Career.JOB_PART_COST
	return total / float(WEEKS)


func test_report():
	for seed in [1, 2, 3]:
		var good := _play(seed, true)
		var bad := _play(seed, false)
		gut.p("seed %d: competent %s after %d weeks (jobs %s/week); careless %s, loan %s" % [seed,
			Career.fmt_money(good.money), WEEKS, Career.fmt_money(roundi(_income_per_week(good))),
			Career.fmt_money(bad.money), Career.fmt_money(bad.loan)])
	assert_true(true)


func test_competent_mechanic_pays_the_bills_and_grows():
	for seed in [1, 2, 3]:
		var c := _play(seed, true)
		assert_gt(c.money, Career.START_MONEY, "seed %d" % seed)
		assert_false(c.ledger.any(func(e): return e.text == "Buyout loan"), "no buyout needed")


func test_careless_mechanic_never_ends_on_normal():
	var c := _play(4, false)
	assert_false(c.over)


func test_money_means_something():
	var c := _play(1, true)
	var per_day := _income_per_week(c) / 7.0
	assert_gte(Career.payout("bracket", 1, 8) / per_day, 4.0, "a bracket win is worth days of work")
	var race_build := 0
	for id in ["stroker_58", "race_cam", "race_heads", "single_plane", "race_fuel", "t76_turbo", "nos_triple",
			"drag_4spd", "spool_diff", "twin_disc", "ladder_bar", "drag_struts", "wheelie_bars", "et_slick"]:
		race_build += PartCatalog.get_part(id).price
	for t in ["lift", "welder", "engine_hoist"]:
		race_build += Career.TOOLS[t]
	assert_gte(race_build / _income_per_week(c), 6.0, "a race car takes many weeks")
