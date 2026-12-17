extends GutTest
## The List: who is on it, who is next, who is crossed out and since when, what is under a cloth, and that a race from the wall
## goes by the rules of the meet.

var c: Career
var g: Node
var went: Array = []


func before_each():
	Career.any_hour = false  # by the real rules: midnight, and one place after the other
	WorldState.all_open = false
	went.clear()
	Session.start_career("normal", 11)
	c = Session.career
	c.money = 9000
	c.conditions = Conditions.standard()


func after_each():
	Career.any_hour = true
	WorldState.all_open = true
	TranslationServer.set_locale("en")
	Net.disconnect_from_server()
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.driver_id = ""
	Session.underground = false
	Session.place = "garage"
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _reload() -> void:
	assert_eq(Session.save_build(), OK)
	assert_true(Session.load_career())
	c = Session.career


func _open() -> void:
	g = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(p): went.append(p)


## A race as the race screen records it.
func _raced(id: String, won: bool, et: float, kind := "heads_up", venue := "harlan_dragway", day := -1) -> void:
	c.records.add_race({"day": c.day if day < 0 else day, "venue": venue, "kind": kind, "rival": id, "won": won, "place": 1 if won else 2, "of": 2, "et": et, "rt": 0.5, "mph": 90.0,
		"finish": WorldData.venue(venue).finish_m, "car": "vortek_stinger_gt", "pay": 0})


func _beat_region(region: String, leave := 0) -> void:
	var all := AiProfile.for_region(region)
	for p in all.slice(0, all.size() - leave):
		c.world.beat(p.id)


# --- who is on it --------------------------------------------------------------------------------------

func test_everybody_is_on_it_with_the_strongest_on_top():
	for r in WorldState.LADDER_REGIONS:
		var all := TheList.people(c, r)
		assert_eq(all.size(), 8, r)
		assert_eq(all[0].id, TheList.boss(r), r)
		for i in all.size():
			assert_eq(int(all[i].place), i + 1)
	assert_eq(TheList.boss("harlan"), "champ")


func test_the_place_is_the_ladders():
	assert_true(c.world.apply_callout_win("harlan", c.world.callout_targets("harlan")[0]))
	var all := TheList.people(c, "harlan")
	assert_eq(all[-1].id, "rookie")
	assert_eq(int(all[-1].place), 9, "you are above them now")
	assert_eq(c.world.rank_of_player("harlan"), 7)


func test_the_next_one_is_the_weakest_left():
	assert_eq(TheList.next(c, "harlan"), "rookie")
	c.world.beat("regular")
	assert_eq(TheList.next(c, "harlan"), "rookie", "jumping over somebody doesn't cross them out")
	c.world.beat("rookie")
	assert_eq(TheList.next(c, "harlan"), "wildcard")
	_beat_region("harlan", 1)
	assert_eq(TheList.next(c, "harlan"), "champ")
	assert_eq(TheList.people(c, "harlan").filter(func(p): return p.next).size(), 1)
	_beat_region("harlan")
	assert_eq(TheList.next(c, "harlan"), "")


func test_what_you_have_not_reached_is_covered():
	assert_false(TheList.covered(c, "harlan"))
	for r in ["sundown", "minato", "alpenfeld", "puerto", "karsk", "finals"]:
		assert_true(TheList.covered(c, r))
		assert_ne(TheList.BOSSES[r].hint, "")
		assert_eq(TheList.next(c, r), "")
	_beat_region("harlan")
	assert_false(TheList.covered(c, "sundown"))


func test_nobody_hears_of_the_place_under_the_town():
	assert_false(TheList.pages(c).has("under"))
	c.world.found_under = true
	assert_true(TheList.pages(c).has("under"))
	assert_eq(TheList.people(c, "under").size(), 5)
	assert_eq(TheList.people(c, "under").map(func(p): return [p.id, p.place])[0], ["mister_night", 1])
	c.world.beat("moth", {"day": 9, "et": 7.5, "finish": Timeslip.EIGHTH_M, "how": ""})
	assert_eq(TheList.next(c, "under"), "sal_crane")
	assert_eq(TheList.crossed_text(c, "moth"), "Day 9, 7.500 s, 201 m")


func test_the_finals_are_crossed_out_at_once():
	var all := TheList.people(c, "finals")
	assert_eq(all.size(), 7)
	for id in all.map(func(p): return p.id):
		c.world.beat(id)
	assert_false(TheList.people(c, "finals")[0].beaten)
	c.world.won = true
	assert_true(TheList.people(c, "finals").all(func(p): return p.beaten))


func test_every_boss_has_a_line_before_and_after():
	for r in TheList.BOSSES:
		if r == "finals":
			continue
		for k in ["before", "after"]:
			var line: String = TheList.BOSSES[r][k]
			assert_between(line.length(), 15, 70)
			assert_false(line.contains(" - ") or line.contains("—") or line.contains("–"), line)


# --- crossed out --------------------------------------------------------------------------------------------

func test_beaten_with_the_day_and_the_time():
	c.day = 12
	c.midnight = true
	assert_eq(c.start_night("heads_up", "harlan_dragway", "rookie"), "")
	_raced("rookie", false, 15.1)
	_raced("rookie", true, 14.9)
	_raced("rookie", true, 14.567)
	c.finish_night(1, 2, 2)
	assert_true(c.world.has_beaten("rookie"))
	assert_eq(c.world.crossed.rookie, {"day": 12, "et": 14.567, "finish": Timeslip.QUARTER_M, "how": ""})
	assert_eq(TheList.crossed_text(c, "rookie"), "Day 12, 14.567 s, 402 m")
	_reload()
	assert_eq(TheList.crossed_text(c, "rookie"), "Day 12, 14.567 s, 402 m")


func test_losing_crosses_nobody_out_and_winning_again_changes_nothing():
	c.midnight = true
	assert_eq(c.start_night("heads_up", "harlan_dragway", "rookie"), "")
	_raced("rookie", true, 14.9)
	c.finish_night(2, 2)
	assert_true(c.world.crossed.is_empty(), "one of three isn't enough")
	for et in [14.5, 13.1]:
		c.midnight = true
		assert_eq(c.start_night("friendly", "harlan_dragway", "rookie"), "")
		_raced("rookie", true, et, "friendly")
		c.finish_night(1, 2)
	assert_almost_eq(float(c.world.crossed.rookie.et), 14.5, 0.0001)


func test_without_clocks_and_without_a_race():
	_raced("rookie", true, -1.0, GrudgeNight.KIND, "mill_road")
	c.world.beat("rookie", TheList.tonight(c, "rookie"))
	assert_eq(TheList.crossed_text(c, "rookie"), "Day 1, no clocks")
	c.reputation = 100
	assert_eq(c.hire("pro") if AiProfile.get_profile("pro").hireable else c.hire("regular"), "")
	var id: String = c.contracts[0].id
	assert_eq(TheList.crossed_text(c, id), "On your team")
	c.fire(id)
	assert_eq(TheList.crossed_text(c, id), "Day 1, signed")


func test_an_old_career_is_filled_in_from_its_races():
	_raced("rookie", true, 14.2, "heads_up", "harlan_dragway", 3)  # one of a series that was lost
	_raced("rookie", false, 14.3, "heads_up", "harlan_dragway", 3)
	_raced("rookie", false, 14.3, "heads_up", "harlan_dragway", 3)
	_raced("rookie", true, 14.1, "heads_up", "harlan_dragway", 5)
	_raced("rookie", true, 13.9, "heads_up", "harlan_dragway", 5)
	_raced("regular", true, 9.5, "heads_up", "mill_road", 6)
	for id in ["rookie", "regular", "wildcard"]:
		c.world.beat(id)
	Session.save_build()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Session.CAREER_SAVE))
	d.career.world.erase("crossed")
	var f := FileAccess.open(Session.CAREER_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	assert_true(Session.load_career())
	c = Session.career
	assert_eq(TheList.crossed_text(c, "rookie"), "Day 5, 13.900 s, 402 m")
	assert_eq(TheList.crossed_text(c, "regular"), "Day 6, 9.500 s, 201 m")
	assert_eq(TheList.crossed_text(c, "wildcard"), "Beaten", "nobody knows when")


func test_another_career_before_this_one_does_not_count():
	_raced("rookie", true, 8.1, "heads_up", "mill_road", 90)
	_raced("rookie", true, 9.2, "heads_up", "mill_road", 2)
	c.world.beat("rookie")
	TheList.fill_in(c)
	assert_eq(int(c.world.crossed.rookie.day), 2)
	c.records.races[1].rival = "regular"
	c.world.crossed.clear()
	TheList.fill_in(c)
	assert_false(c.world.crossed.has("rookie"))


func test_broken_notes_are_left_out():
	c.world.beat("rookie")
	var w := c.world.to_dict()
	for bad in [null, 5, [1], {"rookie": 3}, {"rookie": {"day": 1}}, {"rookie": {"day": 0, "et": 9.0, "finish": 201.0, "how": ""}}, {"rookie": {"day": 1, "et": 9.0, "finish": 201.0, "how": "magic"}},
			{"regular": {"day": 1, "et": 9.0, "finish": 201.0, "how": ""}}]:
		w.crossed = bad
		assert_true(WorldState.from_dict(w).crossed.is_empty(), str(bad))
	w.crossed = {"rookie": {"day": 4.0, "et": 9.0, "finish": 201.168, "how": ""}}
	assert_eq(int(WorldState.from_dict(JSON.parse_string(JSON.stringify(w))).crossed.rookie.day), 4)


# --- by the rules of the meet -----------------------------------------------------------------------------------

func test_where_they_would_race_you():
	assert_eq(TheList.place_for(c, "rookie", "harlan"), "harlan_dragway", "for their place on the ladder")
	c.conditions.wet = true
	assert_eq(TheList.place_for(c, "rookie", "harlan"), "harlan_dragway", "no street is open yet")
	assert_string_contains(TheList.wants(c, "rookie", "harlan"), "rain")
	c.world.beat("rookie")
	for p in WorldData.crew("harlan_dragway"):
		c.world.beat(p)
	var street: String = WorldData.venues_in("harlan")[1].id
	assert_true(c.world.is_open(street))
	assert_eq(TheList.place_for(c, WorldData.crew(street)[0], "harlan"), street)
	assert_eq(TheList.place_for(c, "champ", "harlan"), "", "nobody sees them before their place is open")
	assert_eq(TheList.place_for(c, "mei_tanabe", "harlan"), "")


func test_it_says_what_they_want_and_how_quick_they_are():
	var said := TheList.wants(c, "rookie", "harlan")
	assert_string_contains(said, "best of three at Harlan Dragway")
	assert_string_contains(said, Career.fmt_money(RaceTerms.entry("heads_up", WorldData.venue("harlan_dragway"))))
	assert_eq(TheList.speed(c, "rookie", 250), "About 250 hp. At the lights: half asleep.")
	c.difficulty = Legend.DIFFICULTY
	c.round_no = 1
	assert_string_contains(TheList.speed(c, "rookie", 250), "matches yours")


func test_no_race_by_day_nor_with_somebody_who_is_not_there():
	_open()
	assert_ne(TheList.why_not(c, "rookie", "harlan", "harlan_dragway"), "")
	var was := c.to_dict()
	assert_ne(g.challenge("rookie"), "")
	c.midnight = true
	assert_eq(TheList.why_not(c, "rookie", "harlan", "harlan_dragway"), "")
	for id in ["champ", "mei_tanabe", "mister_night"]:
		assert_ne(TheList.why_not(c, id, "harlan", "harlan_dragway"), "", id)
		Session.venue_id = "harlan_dragway"
		assert_ne(g.challenge(id), "", id)
	assert_true(c.night.is_empty())
	assert_eq(c.money, int(was.money))
	assert_true(went.is_empty())


func test_the_wall_leads_to_the_card_and_to_the_race():
	_open()
	assert_true(g.place_view.things.any(func(t): return t.id == "list"))
	assert_true(g.place_view.press("list"))
	assert_true(g.window_open)
	assert_eq(g.tab, "list")
	g.the_list.look_at("rookie")
	assert_eq(g.tab, "rival")
	assert_eq(g.rival_id, "rookie")
	assert_null(_challenge(), "by day it only says when")
	assert_true(g._panels.rival.find_children("*", "Label", true, false).any(func(l): return l.text.contains("midnight")))
	g.go_back()
	assert_eq(g.tab, "list", "back to the wall")
	g.go_back()
	assert_false(g.window_open)
	c.midnight = true
	g.open_window("list")
	g.the_list.look_at("rookie")
	assert_false(_challenge().disabled)
	_challenge().pressed.emit()
	assert_eq(str(c.night.get("opponent", "")), "rookie")
	assert_eq(str(c.night.get("venue", "")), "harlan_dragway")
	assert_eq(went, ["res://src/race/race.tscn"])


func _challenge() -> Button:
	for b in g._panels.rival.find_children("*", "Button", true, false):
		if not g._going(b) and b.text.begins_with("Challenge"):
			return b
	return null


func test_turning_the_pages():
	_open()
	g.open_window("list")
	assert_eq(g.the_list.region, "harlan")
	var seen := []
	for i in TheList.pages(c).size():
		seen.append(g.the_list.region)
		g.the_list.turn(1)
	assert_eq(seen, Array(TheList.pages(c)))
	assert_eq(g.the_list.region, "harlan", "round and round")
	g.the_list.turn(1)
	var shown := _texts()
	assert_false(shown.any(func(s): return s.contains("Ivy Santos")), "covered")
	assert_true(shown.any(func(s): return s.contains(TheList.BOSSES.sundown.hint)))
	assert_eq(g.the_list.photos.size(), 0, "nobody to press")
	_beat_region("harlan")
	g._refresh()
	assert_true(_texts().any(func(s): return s.contains("Ivy Santos")))
	assert_eq(g.the_list.photos.size(), 8)


func _texts() -> Array:
	return g._panels.list.find_children("*", "Label", true, false).filter(func(l): return not g._going(l)).map(func(l): return l.text)


func test_the_boss_speaks_before_and_after():
	_open()
	g.open_window("list")
	assert_true(_texts().any(func(s): return s.contains(TheList.BOSSES.harlan.before)))
	_beat_region("harlan")
	g._refresh()
	assert_true(_texts().any(func(s): return s.contains(TheList.BOSSES.harlan.after)))
	assert_false(_texts().any(func(s): return s.contains(TheList.BOSSES.harlan.before)))


func test_you_are_on_it_too_and_the_next_one_gets_the_focus():
	_open()
	g.open_window("list")
	await wait_process_frames(3)
	assert_eq(get_viewport().gui_get_focus_owner(), g.the_list.photos.rookie)
	assert_true(_texts().has("Next"), "in a word, not only in light")
	assert_true(_texts().any(func(s): return s.contains("number 9 of 9")))


func test_no_wall_in_the_sandbox():
	Session.enter_sandbox()
	_open()
	assert_false(g.place_view.things.any(func(t): return t.id == "list"))


func test_the_morning_after_a_boss():
	_beat_region("harlan", 1)
	c.midnight = true
	assert_eq(c.start_night("heads_up", "mill_road", "champ"), "")
	_raced("champ", true, 7.9, "heads_up", "mill_road")
	c.finish_night(1, 2, 1)
	_open()
	g._tell_the_night()
	assert_true(g.news.any(func(n): return n.text.contains(TheList.BOSSES.harlan.after)))


# --- fits ---------------------------------------------------------------------------------------------------------

func _cut_off() -> Array:
	var out := []
	for l in g._panels.list.find_children("*", "Label", true, false):
		if g._going(l) or not l.is_visible_in_tree():
			continue
		var r: Rect2 = l.get_global_rect()
		var over: Control = l.get_parent()
		while over != null and not over.has_meta("photo") and over != g._panels.list:
			over = over.get_parent()
		if over != null and not over.get_global_rect().grow(1.0).encloses(r):
			out.append("%s in %s, %s" % [l.text, r, over.get_global_rect()])
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF and l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > r.size.x + 1.0:
			out.append("cut off: " + l.text)
	return out


func test_it_fits_with_every_region_and_longer_words():
	c.world.unlocked.assign(Array(WorldState.ORDER))
	c.world.found_under = true
	c.day = 1234
	for r in WorldState.LADDER_REGIONS:
		for p in AiProfile.for_region(r).slice(0, 4):
			c.world.beat(p.id, {"day": 1234, "et": 12.345, "finish": Timeslip.QUARTER_M, "how": ""})
	_open()
	for long in [false, true]:
		for r in TheList.pages(c):
			g.open_window("list")
			g.the_list.region = r
			g._refresh()
			await wait_process_frames(2)
			if long:
				for l in g._panels.list.find_children("*", "Label", true, false):
					if not g._going(l) and not _is_name(l.text):
						var letters := RegEx.create_from_string("[^A-Za-z]").sub(l.text, "", true)  # figures stay as long as they are
						l.text += letters.left(ceili(letters.length() * 0.3))
				await wait_process_frames(2)
			assert_eq(_cut_off(), [], "%s %s" % [r, long])
			var sc: ScrollContainer = g._scroll_over(g._boxes.list)
			if not long:
				assert_lte(g._boxes.list.get_combined_minimum_size().y, sc.size.y, r + ": all on one screen")


func _is_name(s: String) -> bool:
	return s.is_valid_int() or AiProfile.finals_field().any(func(p): return p.display_name == s) or WorldState.ORDER.has(s.to_lower()) \
		or Array(WorldState.LADDER_REGIONS).any(func(r): return AiProfile.for_region(r).any(func(p): return p.display_name == s or CarCatalog.get_model(p.car_id()).display_name == s) or WorldData.region(r).display_name == s) \
		or AiProfile.for_region("under").any(func(p): return p.display_name == s or CarCatalog.get_model(p.car_id()).display_name == s) or WorldData.venues_in("harlan").any(func(v): return v.display_name == s)
