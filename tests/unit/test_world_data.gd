extends GutTest


func test_seven_regions_in_order():
	var ids := WorldData.regions().map(func(r): return r.id)
	assert_eq(ids, ["harlan", "sundown", "minato", "alpenfeld", "puerto", "karsk", "finals"])
	for i in 7:
		assert_eq(WorldData.regions()[i].number, i + 1)


func test_venues_match_the_table():
	var expect := {
		"harlan": [["harlan_dragway", true, Timeslip.QUARTER_M], ["mill_road", false, Timeslip.EIGHTH_M], ["truck_stop", false, Timeslip.EIGHTH_M],
			["quarry_road", false, Timeslip.EIGHTH_M], ["county_fair", false, Timeslip.EIGHTH_M]],
		"sundown": [["sundown_speedway", true, Timeslip.QUARTER_M], ["dry_lake", false, Timeslip.QUARTER_M], ["route9", false, Timeslip.EIGHTH_M],
			["ghost_town", false, Timeslip.EIGHTH_M], ["canyon_dam", false, Timeslip.QUARTER_M]],
		"minato": [["bayside", true, Timeslip.QUARTER_M], ["wangan", false, Timeslip.QUARTER_M], ["container_yard", false, Timeslip.EIGHTH_M],
			["neon_row", false, Timeslip.EIGHTH_M], ["harbour_bridge", false, Timeslip.QUARTER_M]],
		"alpenfeld": [["alpenfeld_airfield", true, Timeslip.QUARTER_M], ["pass_road", false, Timeslip.EIGHTH_M], ["old_runway", false, Timeslip.QUARTER_M],
			["gallery_road", false, Timeslip.QUARTER_M], ["ski_village", false, Timeslip.EIGHTH_M]],
		"finals": [["finals_raceway", true, Timeslip.QUARTER_M]],
	}
	for rid in expect:
		var got := WorldData.venues_in(rid)
		assert_eq(got.size(), expect[rid].size(), rid)
		for k in got.size():
			assert_eq(got[k].id, expect[rid][k][0])
			assert_eq(got[k].legal, expect[rid][k][1])
			assert_eq(got[k].finish_m, expect[rid][k][2])
			assert_eq(got[k].region, rid)
			assert_ne(got[k].display_name, "")


func test_lookup():
	assert_eq(WorldData.venue("wangan").display_name, "Wangan Stretch")
	assert_eq(WorldData.region("alpenfeld").altitude_m, 1400.0)
	assert_null(WorldData.venue("nope"))
	assert_null(WorldData.region("nope"))
	assert_eq(WorldData.legal_venue("minato").id, "bayside")


func test_roll_for_region_and_venue():
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var desert := WorldData.region("sundown")
	var wet := 0
	for i in 400:
		var c := Conditions.roll_for(rng, desert, WorldData.venue("dry_lake"))
		assert_between(c.air_c, 24.0, 42.0)
		assert_between(c.humidity_pct, 10.0, 35.0)
		assert_eq(c.altitude_m, 900.0)
		assert_false(c.prepped)
		if c.wet:
			wet += 1
	assert_lt(wet, 30, "the desert rarely rains")
	assert_true(Conditions.roll_for(rng, desert, WorldData.venue("sundown_speedway")).prepped)
