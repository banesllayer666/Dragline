extends GutTest


func _ids(region: String) -> Array:
	var ids := AiProfile.for_region(region).map(func(p): return p.id)
	ids.reverse()
	return ids


func test_start_ladders():
	var w := WorldState.create()
	assert_eq(w.region, "harlan")
	assert_eq(w.unlocked, ["harlan"] as Array[String])
	for r in ["harlan", "sundown", "minato", "alpenfeld"]:
		assert_eq(w.ladder(r), _ids(r) + [WorldState.PLAYER], r)
		assert_eq(w.rank_of_player(r), 9)
	assert_eq(w.ladder(r_finals()).size(), 0)


func r_finals() -> String:
	return "finals"


func test_callout_targets_and_swap():
	var w := WorldState.create()
	var lad := w.ladder("harlan").duplicate()
	assert_eq(w.callout_targets("harlan"), [lad[6], lad[7]] as Array[String])
	assert_false(w.apply_callout_win("harlan", lad[0]), "can't call out the top from #9")
	assert_true(w.apply_callout_win("harlan", lad[6]))
	assert_eq(w.rank_of_player("harlan"), 7)
	assert_eq(w.ladder("harlan")[7], lad[6], "beaten driver drops one place")
	assert_eq(w.ladder("harlan").size(), 9)


func test_bracket_win_moves_up_two_capped():
	var w := WorldState.create()
	w.apply_bracket_win("harlan")
	assert_eq(w.rank_of_player("harlan"), 7)
	for i in 5:
		w.apply_bracket_win("harlan")
	assert_eq(w.rank_of_player("harlan"), 1)
	var lad := w.ladder("harlan").duplicate()
	assert_eq(lad.size(), 9)
	assert_eq(lad.filter(func(x): return x == WorldState.PLAYER).size(), 1)


func test_number_one_unlocks_next_and_finals():
	var w := WorldState.create()
	for i in 4:
		w.apply_bracket_win("harlan")
	assert_has(w.unlocked, "sundown")
	for r in ["sundown", "minato", "alpenfeld"]:
		for i in 4:
			w.apply_bracket_win(r)
	assert_has(w.unlocked, "minato")
	assert_has(w.unlocked, "alpenfeld")
	assert_has(w.unlocked, "finals")


func test_heat():
	var w := WorldState.create()
	w.add_heat("mill_road", 30.0)
	w.add_heat("mill_road", 90.0)
	assert_eq(w.heat_at("mill_road"), 100.0)
	w.decay_heat()
	assert_eq(w.heat_at("mill_road"), 95.0)
	assert_eq(w.heat_at("truck_stop"), 0.0)


func test_save_roundtrip_and_bad():
	var w := WorldState.create()
	w.apply_bracket_win("harlan")
	w.add_heat("wangan", 40.0)
	w.impound_until = 7
	w.unlocked.append("sundown")
	w.region = "sundown"
	var back := WorldState.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	assert_eq(back.to_dict(), w.to_dict())
	var d := w.to_dict()
	d.ladders.harlan = ["rookie", "YOU", "YOU"]
	d.region = "atlantis"
	var fixed := WorldState.from_dict(d)
	assert_eq(fixed.ladder("harlan"), _ids("harlan") + [WorldState.PLAYER], "a broken ladder is rebuilt")
	assert_eq(fixed.region, "harlan")
	assert_null(WorldState.from_dict(null))


func test_career_travel():
	var c := Career.create("normal", 1)
	assert_ne(c.travel("sundown"), "", "locked")
	c.world.unlocked.append("sundown")
	assert_eq(c.travel("sundown"), "")
	assert_eq(c.world.region, "sundown")
	assert_eq(c.money, 4000 - 600)
	assert_eq(c.day, 2)
	assert_eq(c.conditions.altitude_m, 900.0, "tonight's weather is the desert's")
	assert_ne(c.travel("sundown"), "", "already there")


func test_career_world_saved_and_old_save_gets_one():
	var c := Career.create("normal", 1)
	c.world.apply_bracket_win("harlan")
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.world.rank_of_player("harlan"), 7)
	var d := c.to_dict()
	d.erase("world")
	assert_eq(Career.from_dict(d).world.rank_of_player("harlan"), 9)


func test_heat_decays_each_day_in_career():
	var c := Career.create("normal", 1)
	c.world.add_heat("mill_road", 20.0)
	c.end_day()
	assert_eq(c.world.heat_at("mill_road"), 15.0)
