extends GutTest

const GARAGE := "res://src/garage/garage.tscn"


func _c() -> Career:
	return Career.create("normal", 1)


func test_hireable_drivers_and_salaries():
	var harlan := AiProfile.for_region("harlan")
	var hireable := harlan.filter(func(p): return p.hireable).map(func(p): return p.id)
	assert_eq(hireable, ["rookie", "regular", "wildcard", "sharp", "hothead"])
	assert_eq(AiProfile.get_profile("rookie").salary, 210)
	assert_eq(AiProfile.get_profile("hothead").salary, 330)
	assert_false(AiProfile.get_profile("champ").hireable)


func test_hire_rules():
	var c := _c()
	assert_eq(c.hire("rookie"), "Needs reputation 10 (you have 0)")
	c.reputation = 30
	assert_eq(c.hire("rookie"), "")
	assert_eq(c.hire("rookie"), "Already on your team")
	assert_eq(c.hire("champ"), "Ren Takeda isn't looking for a team")
	assert_eq(c.hire("regular"), "")
	assert_eq(c.hire("wildcard"), "Your team is full (2 drivers)")
	assert_eq(c.contracts[0], {"id": "rookie", "loyalty": 60, "since": c.day})
	assert_eq(c.fire("rookie"), "")
	assert_eq(c.contracts.size(), 1)
	assert_ne(c.fire("rookie"), "")


func test_salary_in_bills():
	var c := _c()
	c.reputation = 30
	c.hire("rookie")
	assert_eq(c.bills_due(), 410 + 210)
	for i in 7:
		c.end_day()
	assert_eq(c.money, 4000 - 620)


func test_low_loyalty_quits_at_bills():
	var c := _c()
	c.reputation = 30
	c.hire("rookie")
	c.contracts[0].loyalty = 15
	for i in 7:
		c.end_day()
	assert_true(c.contracts.is_empty())
	assert_true(c.ledger.any(func(e): return e.text.contains("quit")))


func test_driver_and_team_results():
	var c := _c()
	c.reputation = 20
	c.hire("rookie")
	c.driver_result("rookie", true, false)
	assert_eq(c.contracts[0].loyalty, 68)
	c.driver_result("rookie", false, true)
	assert_eq(c.contracts[0].loyalty, 54)
	c.team_result(2, true, false)
	assert_eq(c.reputation, 20 + 2 + 2)
	c.team_result(0, false, true)
	assert_eq(c.reputation, 22)
	c.team_result(3, true, false, true)
	assert_eq(c.reputation, 22 + 3 + 4, "a whole field counts more")
	c.reputation = 22
	c.reputation = 99
	c.team_result(1, true, false)
	assert_eq(c.reputation, 100)


func test_contracts_saved():
	var c := _c()
	c.reputation = 40
	c.hire("sharp")
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.contracts, c.contracts)
	assert_eq(back.reputation, 40)
	var d := c.to_dict()
	d.contracts = [{"id": "nobody", "loyalty": 50}, {"id": "sharp", "loyalty": 900}]
	var fixed := Career.from_dict(d)
	assert_eq(fixed.contracts, [{"id": "sharp", "loyalty": 100, "since": 0}])


func test_drivers_tab():
	Session.start_career("normal", 1)
	Session.career.reputation = 30
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(_p): pass
	g.select_tab("drivers")
	assert_eq(g.tab, "drivers")
	assert_true("\n".join(g.driver_lines()).contains("Rusty Dekker"))
	assert_eq(g.hire_driver("rookie"), "")
	assert_true("\n".join(g.driver_lines()).contains("loyalty 60"))
	assert_eq(g.fire_driver("rookie"), "")
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)
