extends GutTest

const GARAGE := "res://src/garage/garage.tscn"


func _c(seed := 1) -> Career:
	var c := Career.create("normal", seed)
	c.money = 50000
	return c


func test_zero_heat_never_raids():
	var c := _c()
	for i in 50:
		assert_eq(c.start_night("wide", "mill_road"), "")
		assert_true(c.pending_raid.is_empty())
		c.night = {}
		c.world.heat.clear()


func test_full_heat_raids_about_half():
	var raids := 0
	for seed in 200:
		var c := _c(seed)
		c.world.heat["mill_road"] = 100.0
		if c.start_night("heads_up", "mill_road") == Career.RAIDED:
			raids += 1
			assert_false(c.pending_raid.is_empty())
	assert_between(raids, 70, 130)


func test_legal_strip_never_raided():
	var c := _c()
	c.world.heat["harlan_dragway"] = 100.0
	for i in 30:
		assert_eq(c.start_night("bracket", "harlan_dragway"), "")
		c.night = {}


func _raided(seed := 1) -> Career:
	for s in range(seed, seed + 500):
		var c := _c(s)
		c.world.heat["mill_road"] = 100.0
		if c.start_night("wide", "mill_road") == Career.RAIDED:
			return c
	return null


func test_pay_fine_ends_the_night():
	var c := _raided()
	var money := c.money
	assert_eq(c.raid_pay_fine(), "")
	assert_eq(c.money, money - 400)
	assert_true(c.night.is_empty())
	assert_true(c.pending_raid.is_empty())
	assert_eq(c.day, 2)


func test_run_escape_or_caught():
	var escaped := 0
	var caught := 0
	for s in range(1, 400, 3):
		var c := _raided(s)
		var money := c.money
		var day := c.day
		var msg := c.raid_run()
		assert_true(c.night.is_empty())
		assert_eq(c.day, day + 1)
		if msg.begins_with("You got away"):
			escaped += 1
			assert_eq(c.money, money)
			assert_false(c.impounded())
		else:
			caught += 1
			assert_eq(c.money, money - 800)
			assert_eq(c.world.impound_until, day + 2)
			assert_true(c.impounded())
	assert_gt(escaped, caught, "60 % get away")
	assert_gt(caught, 0)


func test_impound_blocks_races_not_work():
	var c := _c()
	c.world.impound_until = 3
	assert_eq(c.start_night("heads_up", "harlan_dragway"), "Your car is impounded until the end of day 3")
	assert_true(c.use_hours(1.0), "garage work goes on")
	c.end_day()
	c.end_day()
	c.end_day()
	assert_false(c.impounded())
	assert_eq(c.start_night("heads_up", "harlan_dragway"), "")


func test_fine_on_credit_when_broke():
	var caught := false
	for s in range(1, 200):
		var c := _raided(s)
		c.money = 100
		c.raid_run()
		if c.impounded():
			assert_eq(c.money, 0)
			assert_eq(c.loan, 700)
			caught = true
			break
	assert_true(caught)


func test_garage_raid_flow():
	Session.start_career("normal", 1)
	var c := _raided()
	Session.career = c
	var g = add_child_autofree(load(GARAGE).instantiate())
	var went := []
	g.scene_changer = func(p): went.append(p)
	assert_true("\n".join(g.race_lines()).contains("Police"), "\n".join(g.race_lines()))
	assert_eq(g.raid_pay_fine(), "")
	assert_eq(went.size(), 0)
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func test_raid_state_saved():
	var c := _raided()
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.pending_raid, c.pending_raid)
