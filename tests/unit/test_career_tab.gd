extends GutTest

const GARAGE := "res://src/garage/garage.tscn"
const TITLE := "res://src/menu/title.tscn"

var garage: Node
var changed_to: Array[String] = []


func before_each():
	changed_to.clear()
	Session.start_career("normal", 1)
	garage = add_child_autofree(load(GARAGE).instantiate())
	garage.scene_changer = func(path: String): changed_to.append(path)


func after_each():
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func test_career_tab_and_lines():
	garage.select_tab("career")
	assert_eq(garage.tab, "career")
	Session.career.spend(250, "Tyres")
	var text := "\n".join(garage.career_lines())
	for s in ["Day 1 Mon", "$3,750", "10.0 h", "Bills in 6 days: $410", "Loan: $0", "Tyres", "-$250"]:
		assert_true(text.contains(s), "%s missing in:\n%s" % [s, text])


func test_rest_advances_day_and_rolls_offers():
	var jobs_before: Array = Session.career.jobs.map(func(j): return j.id)
	garage.rest()
	assert_eq(Session.career.day, 2)
	assert_ne(Session.career.jobs.map(func(j): return j.id), jobs_before)
	assert_eq(Session.peek_career().day, 2, "saved")


func test_borrow_and_repay_via_tab():
	assert_eq(garage.borrow(1000), "")
	assert_eq(Session.career.loan, 1000)
	assert_eq(garage.repay(400), "")
	assert_eq(Session.career.loan, 600)
	assert_ne(garage.borrow(333), "")


func test_next_night_not_in_career():
	var day := Session.career.day
	var cond := Session.career.conditions.to_dict()
	garage.next_night(5)
	assert_eq(Session.career.conditions.to_dict(), cond)
	assert_eq(Session.career.day, day)


func test_over_state():
	Session.career.over = true
	assert_true("\n".join(garage.career_lines()).contains("Career over"))
	garage.rest()
	assert_eq(Session.career.day, 1)


func test_menu_goes_to_title():
	garage.to_title()
	assert_eq(changed_to, [TITLE] as Array[String])
