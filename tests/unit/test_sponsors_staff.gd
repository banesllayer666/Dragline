extends GutTest
## Sponsors who pay for wins under their decal, and staff who add garage hours.

var c: Career


func before_each():
	Session.start_career("normal", 4)
	c = Session.career
	c.money = 20000
	c.reputation = 50


func after_each():
	Session.career = null
	Session.event = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


## A street race night won or lost with these decals on the car.
func _race(won: bool, decals: Array) -> void:
	c.world.heat.clear()
	assert_eq(c.start_night("heads_up", "mill_road", "rookie"), "")
	c.finish_night(1 if won else 2, 2, 1 if won else 0, false, "", decals)


## Lets days pass until the bills are paid; returns how much money moved besides.
func _to_payday() -> int:
	while c.days_to_bills() != 0:
		c.end_day()
	var due := c.bills_due()
	var before := c.money
	c.end_day()
	return c.money - before + due


func test_signing_needs_reputation_and_a_free_deal():
	c.reputation = 15
	assert_string_contains(c.sign_sponsor("Stinger Fuel"), "reputation 20")
	assert_ne(c.sign_sponsor("Acme"), "")
	assert_eq(c.sign_sponsor("Redline Garage"), "")
	assert_ne(c.sign_sponsor("Redline Garage"), "", "already signed")
	assert_eq(c.sign_sponsor("Night Owl Energy"), "")
	c.reputation = 100
	assert_string_contains(c.sign_sponsor("Kanzai Tyres"), "two")


func test_every_sponsor_decal_offers_a_deal():
	assert_eq(Career.SPONSOR_DEALS.keys().size(), Livery.SPONSORS.size())
	for s in Livery.SPONSORS:
		assert_true(Career.SPONSOR_DEALS.has(s), s)


func test_pays_when_the_target_is_met_with_the_decal():
	c.sign_sponsor("Stinger Fuel")
	_race(true, ["Stinger Fuel"])
	_race(true, ["Stinger Fuel"])
	assert_eq(c.deals[0].wins, 2)
	assert_eq(_to_payday(), 250)
	assert_eq(c.deals[0].wins, 0, "a new week starts from zero")


func test_wins_without_the_decal_do_not_count():
	c.sign_sponsor("Redline Garage")
	_race(true, ["Vortex Oil"])
	assert_eq(c.deals[0].wins, 0)
	assert_eq(_to_payday(), 0)


func test_two_missed_weeks_lose_the_deal():
	c.sign_sponsor("Redline Garage")
	_to_payday()
	assert_eq(c.deals.size(), 1, "the first payday is free")
	assert_eq(c.deals[0].misses, 0)
	_to_payday()
	assert_eq(c.deals[0].misses, 1)
	_to_payday()
	assert_eq(c.deals.size(), 0)
	assert_eq(c.reputation, 45)
	assert_string_contains(c.sign_sponsor("Redline Garage"), "day")
	c.day += 14
	assert_eq(c.sign_sponsor("Redline Garage"), "")


func test_a_good_week_clears_a_miss():
	c.sign_sponsor("Redline Garage")
	_to_payday()
	_to_payday()
	_race(true, ["Redline Garage"])
	_to_payday()
	assert_eq(c.deals[0].misses, 0)


func test_dropping_a_sponsor_costs_reputation():
	c.sign_sponsor("Redline Garage")
	assert_eq(c.drop_sponsor("Redline Garage"), "")
	assert_eq(c.deals.size(), 0)
	assert_eq(c.reputation, 48)
	assert_ne(c.drop_sponsor("Redline Garage"), "")


func test_staff_add_hours_from_the_next_morning():
	assert_eq(c.hire_staff("apprentice"), "")
	assert_eq(c.hours_left, 10.0)
	c.end_day()
	assert_eq(c.hours_left, 13.0)
	assert_eq(c.hire_staff("mechanic"), "")
	assert_ne(c.hire_staff("mechanic"), "")
	assert_ne(c.hire_staff("wizard"), "")
	c.end_day()
	assert_eq(c.hours_left, 18.0)
	c.carry_hours = 20.0
	c.end_day()
	assert_eq(c.hours_left, 0.0)
	assert_eq(c.carry_hours, 2.0)
	assert_eq(c.fire_staff("mechanic"), "")
	assert_ne(c.fire_staff("mechanic"), "")


func test_mechanic_needs_reputation():
	c.reputation = 10
	assert_string_contains(c.hire_staff("mechanic"), "reputation 20")


func test_wages_are_on_the_weekly_bill():
	var due := c.bills_due()
	c.hire_staff("apprentice")
	c.hire_staff("mechanic")
	assert_eq(c.bills_due(), due + 950)
	assert_eq(_to_payday(), 0, "exactly the bills shown were paid")


func test_saved_and_cleaned():
	c.sign_sponsor("Redline Garage")
	c.hire_staff("apprentice")
	c.end_day()
	var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	var back := Career.from_dict(d)
	assert_eq(back.deals, c.deals)
	assert_eq(back.staff, c.staff)
	assert_eq(back.hours_left, 13.0)
	d.deals = [{"name": "Acme"}, 4, {"name": "Vortex Oil", "wins": -3, "misses": "x"}]
	d.staff = ["wizard", "apprentice", "apprentice"]
	back = Career.from_dict(d)
	assert_eq(back.deals.size(), 1)
	assert_eq(back.deals[0].wins, 0)
	assert_eq(back.staff.size(), 1)
	for k in ["deals", "staff", "sponsor_wait", "meet"]:
		d.erase(k)
	assert_not_null(Career.from_dict(d), "older saves have none")


func test_team_tab_signs_and_hires():
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	g.select_tab("drivers")
	var press := func(text: String):
		for b in g._drivers_box.find_children("*", "Button", true, false):
			if not b.is_queued_for_deletion() and b.text.contains(text):
				b.pressed.emit()
				return
		fail_test("no button " + text)
	press.call("Redline Garage")
	assert_true(Session.livery.sponsors.has("Redline Garage"), "their decal goes on the car")
	press.call("apprentice")
	assert_eq(c.staff, ["apprentice"] as Array[String])
	assert_string_contains("\n".join(g.career_lines()), "Redline Garage")


func test_wins_count_through_the_real_settlement():
	c.sign_sponsor("Redline Garage")
	Session.livery.sponsors = ["Redline Garage"] as Array[String]
	c.start_night("heads_up", "mill_road", "rookie")
	var ev := RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 1)
	ev.report([0, 1])
	Session.event = ev
	Session.settle_career_night()
	assert_eq(c.deals[0].wins, 1)
