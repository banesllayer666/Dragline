extends GutTest

const GARAGE := "res://src/garage/garage.tscn"


func _c(seed := 1) -> Career:
	return Career.create("normal", seed)


func _offer(c: Career, i := 0) -> Dictionary:
	return c.jobs.filter(func(j): return not j.accepted)[i]


func test_three_offers_each_morning():
	var c := _c()
	assert_eq(c.jobs.size(), 3)
	for j in c.jobs:
		assert_false(j.accepted)
		assert_eq(j.due_day, 3)
		assert_between(j.pay, 80, 250)
		var f := FaultCatalog.get_fault(j.fault)
		assert_not_null(f)
		assert_true(CarBuild.stock(load(Session.MODEL_PATH)).parts.has(f.slot), "faults a stock car can have")
		assert_ne(j.complaint, "")
		assert_ne(j.customer, "")
	c.end_day()
	assert_eq(c.jobs.size(), 3, "unaccepted offers are replaced")


func test_accept_limit_two():
	var c := _c()
	assert_eq(c.accept_job(c.jobs[0].id), "")
	assert_eq(c.accept_job(c.jobs[1].id), "")
	assert_eq(c.accept_job(c.jobs[2].id), "Bay full - finish a job first")
	c.end_day()
	assert_eq(c.jobs.filter(func(j): return j.accepted).size(), 2, "accepted jobs stay")
	assert_eq(c.jobs.size(), 5)


func test_test_reveals_only_the_matching_kind():
	var c := _c()
	var j := _offer(c)
	c.accept_job(j.id)
	var kind: String = FaultCatalog.get_fault(j.fault).test
	var other: String = "scan" if kind != "scan" else "inspect"
	assert_true("\n".join(c.job_test(j.id, other)).contains("nothing found"))
	assert_false(j.diagnosed)
	assert_true("\n".join(c.job_test(j.id, kind)).contains("Found:"))
	assert_true(j.diagnosed)
	assert_lt(c.hours_left, 10.0)
	assert_eq(c.money, 4000, "tests on a customer car cost only hours")


func test_right_part_fixes_and_pays_with_refund():
	var c := _c()
	var j := _offer(c)
	c.accept_job(j.id)
	var slot: String = FaultCatalog.get_fault(j.fault).slot
	assert_eq(c.job_replace(j.id, slot), "")
	assert_eq(c.money, 4000 - 150)
	assert_true(j.fixed)
	var pay: int = j.pay
	assert_eq(c.deliver(j.id), "Paid %s" % Career.fmt_money(pay + 150))
	assert_eq(c.money, 4000 + pay)
	assert_true(c.jobs.filter(func(x): return x.id == j.id).is_empty())


func test_wrong_part_costs_and_unfixed_delivery_pays_nothing():
	var c := _c()
	var j := _offer(c)
	c.accept_job(j.id)
	var slot: String = FaultCatalog.get_fault(j.fault).slot
	var wrong := "tyres" if slot != "tyres" else "clutch"
	c.job_replace(j.id, wrong)
	assert_false(j.fixed)
	assert_eq(c.deliver(j.id), "Customer not happy - nothing paid")
	assert_eq(c.money, 4000 - 150)


func test_unaccepted_or_unknown_job_refused():
	var c := _c()
	var j := _offer(c)
	assert_ne(c.job_replace(j.id, "tyres"), "")
	assert_eq(c.job_test(999, "inspect"), ["No such job"] as Array[String])


func test_expiry():
	var c := _c()
	var j := _offer(c)
	c.accept_job(j.id)
	c.end_day()
	c.end_day()
	assert_eq(c.jobs.filter(func(x): return x.id == j.id).size(), 1, "due by the end of day 3")
	c.end_day()
	assert_eq(c.jobs.filter(func(x): return x.id == j.id).size(), 0)
	assert_true(c.ledger.any(func(e): return e.text.begins_with("Job lost")))


func test_jobs_survive_save():
	var c := _c()
	var j := _offer(c)
	c.accept_job(j.id)
	c.job_replace(j.id, "tyres")
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.jobs, c.jobs)
	assert_eq(back.to_dict(), c.to_dict())


func test_jobs_tab_in_garage():
	Session.start_career("normal", 3)
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(_p): pass
	g.select_tab("jobs")
	assert_eq(g.tab, "jobs")
	var j: Dictionary = Session.career.jobs[0]
	assert_true("\n".join(g.job_lines()).contains(j.complaint))
	assert_eq(g.accept_job(j.id), "")
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)
