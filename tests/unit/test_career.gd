extends GutTest


func _c(diff := "normal") -> Career:
	return Career.create(diff, 1)


func _end_days(c: Career, n: int) -> void:
	for i in n:
		c.end_day()


func test_create_defaults():
	var c := _c()
	assert_eq(c.money, 4000)
	assert_eq(c.day, 1)
	assert_eq(c.weekday(), "Mon")
	assert_eq(c.hours_left, 10.0)
	assert_eq(c.loan, 0)
	assert_false(c.over)
	assert_eq(c.days_to_bills(), 6)
	assert_eq(c.bills_due(), 410)
	assert_eq(c.loan_limit(), 1500, "the bank lends little to somebody nobody knows")
	assert_eq(_c("hardcore").loan_limit(), 1500)
	c.reputation = 100
	assert_eq(c.loan_limit(), 8000)
	var h := _c("hardcore")
	h.reputation = 100
	assert_eq(h.loan_limit(), 4000)


func test_spend_earn_and_ledger():
	var c := _c()
	assert_true(c.spend(1000, "Turbo"))
	c.earn(250, "Job")
	assert_eq(c.money, 3250)
	assert_eq(c.ledger[-1], {"day": 1, "text": "Job", "amount": 250})
	assert_eq(c.ledger[-2].amount, -1000)
	assert_false(c.spend(5000, "Too much"))
	assert_eq(c.money, 3250)
	assert_false(c.spend(-5, "Negative"))


func test_hours():
	var c := _c()
	assert_true(c.use_hours(9.5))
	assert_false(c.use_hours(1.0))
	assert_eq(c.hours_left, 0.5)
	c.end_day()
	assert_eq(c.hours_left, 10.0)
	assert_eq(c.day, 2)
	assert_eq(c.weekday(), "Tue")


func test_bills_on_day_seven():
	var c := _c()
	_end_days(c, 6)
	assert_eq(c.day, 7)
	assert_eq(c.money, 4000)
	assert_eq(c.days_to_bills(), 0)
	c.end_day()
	assert_eq(c.money, 4000 - 410)
	assert_eq(c.day, 8)
	assert_eq(c.days_to_bills(), 6)


func test_loan_interest_and_payment():
	var c := _c()
	c.reputation = 30
	assert_eq(c.borrow(2000), "")
	assert_eq(c.money, 6000)
	assert_eq(c.bills_due(), 410 + 210)  # interest 100 → 2100, payment 10 % = 210
	_end_days(c, 7)
	assert_eq(c.loan, 2100 - 210)
	assert_eq(c.money, 6000 - 410 - 210)


func test_small_loan_payment_minimum_and_rest():
	var c := _c()
	c.borrow(500)
	c.repay(470)
	assert_eq(c.loan, 30)
	_end_days(c, 7)
	assert_eq(c.loan, 0, "interest 1 → 31, minimum 50 capped at the rest")


func test_borrow_rules():
	var c := _c()
	assert_ne(c.borrow(300), "", "steps of 500")
	assert_ne(c.borrow(0), "")
	assert_ne(c.borrow(2000), "", "nobody knows you yet")
	c.reputation = 100
	assert_eq(c.borrow(8000), "")
	assert_ne(c.borrow(500), "", "limit")
	assert_eq(c.loan, 8000)


func test_repay_rules():
	var c := _c()
	c.borrow(1000)
	assert_ne(c.repay(1500), "", "more than owed")
	assert_eq(c.repay(400), "")
	assert_eq(c.loan, 600)
	c.spend(c.money - 100, "spent")
	assert_ne(c.repay(500), "", "not enough money")


func test_normal_buyout_never_over():
	var c := _c()
	c.spend(4000, "everything")
	for w in 30:
		_end_days(c, 7)
	assert_false(c.over)
	assert_gte(c.money, 0)
	assert_gt(c.loan, c.loan_limit(), "buyout loans go past the limit")


func test_hardcore_over_when_cannot_cover():
	var c := _c("hardcore")
	c.spend(4000, "everything")
	var weeks := 0
	while not c.over and weeks < 30:
		_end_days(c, 7)
		weeks += 1
	assert_true(c.over)
	assert_lte(c.loan, Career.LOAN_LIMIT.hardcore)
	assert_gt(weeks, 1, "the loan room covers the first weeks")


func test_actions_refused_when_over():
	var c := _c("hardcore")
	c.over = true
	assert_false(c.spend(1, "x"))
	assert_false(c.use_hours(1.0))
	assert_ne(c.borrow(500), "")


func test_dict_roundtrip():
	var c := _c("hardcore")
	c.borrow(1000)
	c.spend(300, "x")
	c.use_hours(2.5)
	c.tools.append("lift")
	c.inventory.append({"part": "t61_turbo", "wear": 12.5, "fault": "boost_leak"})
	c.rng.randi()
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.to_dict(), c.to_dict())
	assert_eq(back.rng.randi(), c.rng.randi(), "random state survives the save")


func test_bad_dict():
	assert_null(Career.from_dict(null))
	assert_null(Career.from_dict({"money": "lots"}))
	var d := _c().to_dict()
	d.inventory = [{"part": "nope", "wear": 1, "fault": ""}, {"part": "t61_turbo", "wear": 500, "fault": "nope"}]
	d.tools = ["lift", "laser"]
	var c := Career.from_dict(d)
	assert_eq(c.inventory.size(), 1)
	assert_eq(c.inventory[0].wear, 100.0)
	assert_eq(c.inventory[0].fault, "")
	assert_eq(c.tools, ["lift"] as Array[String])


func test_carry_hours_over_several_days():
	var c := _c()
	assert_true(c.use_hours_spanning(26.0))
	assert_eq(c.hours_left, 0.0)
	c.end_day()
	assert_eq(c.hours_left, 0.0)
	c.end_day()
	assert_eq(c.hours_left, 4.0)
	var d := _c()
	d.use_hours(10.0)
	assert_false(d.use_hours_spanning(1.0), "nothing left today to start with")
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.carry_hours, c.carry_hours)
