extends GutTest
## Wheels, people, the parking lot, the clock, places that open one by one, two more regions and the Undermarket.


func before_each():
	Career.any_hour = false
	WorldState.all_open = false
	Session.start_career("normal", 11)
	Session.underground = false
	Session.sandbox_phase = "night"


func after_each():
	Career.any_hour = true
	WorldState.all_open = true
	Session.underground = false
	Session.event = null
	Session.enter_sandbox()


func _garage() -> Control:
	var g: Control = load("res://src/garage/garage.tscn").instantiate()
	g.scene_changer = func(_p): pass
	add_child_autofree(g)
	return g


func _night() -> void:
	Session.career.wait_until("night")


# --- wheels and people --------------------------------------------------------------

func test_every_car_has_wheels_of_its_own_and_every_rim_a_picture():
	for m in CarCatalog.all() + [CarCatalog.get_model("nocturne")]:
		assert_has(WheelArt.FACTORY, m.id)
		var f := WheelArt.factory(m.id)
		assert_has(Livery.OPTIONS.wheel_style, f[0], m.id)
		assert_has(WheelArt.TYRES, f[1], m.id)
		assert_has(Livery.PALETTE, f[2], m.id)
		assert_eq(ArtLibrary.car_anchors(m.id).wheels.size(), 2, m.id)
	for style in Livery.OPTIONS.wheel_style:
		assert_true(ResourceLoader.exists("res://art/wheels/%s.png" % style), style)


func test_a_wheel_shows_rim_tyre_and_gaps_between_the_spokes():
	var img := WheelArt.front("five_spoke", "street", Color.WHITE).get_image()
	var half := WheelArt.SIZE / 2
	var lit := 0
	var open := 0
	for x in range(int(half * 0.2), int(half * 0.68)):
		for a in 24:
			var c := img.get_pixelv(Vector2i(Vector2(half, half) + Vector2.from_angle(TAU * a / 24.0) * x))
			lit += int(c.a > 0.5 and c.v > 0.3)
			open += int(c.a < 0.5)
	assert_gt(lit, 100, "metal you can see")
	assert_gt(open, 60, "the brake shows between the spokes")
	assert_gt(WheelArt.back("street").get_image().get_pixel(half, 2).a, 0.5, "rubber to the edge")


func test_slicks_look_like_slicks():
	assert_eq(WheelArt.tyre_for("brennwald_kurz", "pro_slick"), "slick")
	assert_eq(WheelArt.tyre_for("brennwald_kurz", "street_radial"), "street")
	assert_eq(WheelArt.tyre_for("vortek_regent"), "whitewall")


func test_everybody_has_a_body_and_a_face():
	for r in WorldState.LADDER_REGIONS + PackedStringArray([WorldState.HIDDEN]):
		for p in AiProfile.for_region(r):
			assert_not_null(People.body(p.id), p.id)
			assert_not_null(ArtLibrary.portrait(p.id), p.id)
			assert_not_null(CarCatalog.get_model(p.car_id()), p.id)
	for i in People.CROWD:
		assert_not_null(People.onlooker(i))
	for i in range(1, People.FACES + 1):
		var look := DriverLook.new()
		look.face = i
		assert_not_null(People.you(look))
		assert_not_null(People.your_face(look))


func test_the_suit_takes_your_colour():
	var look := DriverLook.new()
	look.suit = "c8282d"
	var img := People.you(look).get_image()
	var red := 0
	var green := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and c.s > 0.5:
				red += int(c.h < 0.04 or c.h > 0.96)
				green += int(c.h > 0.25 and c.h < 0.42)
	assert_gt(red, 400)
	assert_lt(green, 40, "nothing of the key colour is left")


# --- the lot --------------------------------------------------------------------------

func test_the_meet_is_a_lot_with_cars_on_both_sides_and_people():
	WorldState.all_open = true
	_night()
	Session.venue_id = "mill_road"
	var g := _garage()
	g.go_to("meet")
	assert_eq(g.place, "meet")
	var left := 0
	var right := 0
	for v in g.place_view.cars:
		var at: float = v.position.x
		if v.mirrored:
			right += 1
			assert_gt(at, 240.0, "nose to the lane")
		else:
			left += 1
			assert_lt(at, 240.0)
	assert_eq(left, 5)
	assert_eq(right, 5)
	assert_gt(g.place_view.people.size(), 15)
	var rivals: Array = g.place_view.things.filter(func(t): return t.has("rival"))
	assert_eq(rivals.size(), 8)
	for t in g.place_view.things:
		assert_gt(t.at.size.x, 20.0 if not t.has("talk") else 12.0)
		assert_between(t.at.position.x, -60.0, 480.0)


# --- the clock ------------------------------------------------------------------------

func test_the_clock_moves_with_the_work():
	var c := Session.career
	assert_eq(c.clock_text(), "08:00")
	assert_eq(c.phase(), "morning")
	c.use_hours(3.0)
	assert_eq(c.phase(), "day")
	c.use_hours(4.5)
	assert_eq(c.phase(), "evening")
	c.use_hours(2.5)
	assert_eq(c.clock_text(), "22:00")
	assert_eq(c.phase(), "evening")
	c.wait_until("night")
	assert_eq(c.clock_text(), "00:00")
	assert_eq(c.phase(), "night")
	c.end_day()
	assert_eq(c.phase(), "morning")
	assert_eq(c.hours_left, 10.0)


func test_waiting_costs_the_hours_and_never_goes_back():
	var c := Session.career
	c.wait_until("evening")
	assert_eq(c.phase(), "evening")
	assert_almost_eq(c.hours_left, 10.0 * 4.0 / 14.0, 0.01)
	c.wait_until("morning")
	assert_eq(c.phase(), "evening")
	c.wait_until("night")
	assert_eq(c.hours_left, 0.0)


func test_nobody_races_before_midnight():
	var c := Session.career
	assert_string_contains(c.start_night("heads_up", "harlan_dragway", "rookie"), "midnight")
	assert_eq(c.money, Career.START_MONEY)
	var g := _garage()
	g.go_to("town")
	g.go_to("meet")
	assert_eq(g.place, "town", "nobody is there yet")
	assert_eq(g.tab, "wait")
	g.wait_until("night")
	assert_eq(g.place, "meet")
	assert_eq(c.start_night("heads_up", "harlan_dragway", "rookie"), "")


func test_midnight_is_saved():
	_night()
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(Session.career.to_dict())))
	assert_true(back.midnight)
	assert_eq(back.phase(), "night")


func test_shops_close_at_night():
	_night()
	var g := _garage()
	g.go_to("town")
	for id in Places.SHUT_AT_NIGHT:
		g.go_to(id)
		assert_eq(g.place, "town", id)
	g.go_to("diner")
	assert_eq(g.place, "diner")


func test_every_place_looks_different_through_the_day():
	for p in Places.ALL:
		if Places.ALL[p].art == "" or p == "under":
			continue
		var day := Places.art(p, "day")
		assert_not_null(day, p)
		assert_ne(day, Places.art(p, "night"), p)
		assert_eq(day.get_size(), Vector2(480, 270), p)
		if not p in ["office", "speed_shop"]:
			assert_ne(Places.art(p, "evening"), Places.art(p, "night"), p)
			assert_ne(Places.art(p, "morning"), day, p)


func test_the_sandbox_changes_the_time_by_hand():
	Session.enter_sandbox()
	var g := _garage()
	g.go_to("town")
	g._use_thing({"do": "next_phase"})
	assert_eq(Session.phase(), "morning")
	g.go_to("meet")
	assert_eq(g.place, "town")


# --- places one by one -----------------------------------------------------------------

func test_crews_cover_a_region_once():
	for r in WorldState.LADDER_REGIONS:
		var all: Array = []
		for v in WorldData.venues_in(r):
			var crew := WorldData.crew(v.id)
			assert_between(crew.size(), 1, 2, v.id)
			all.append_array(crew)
		assert_eq(all, AiProfile.for_region(r).map(func(p): return p.id), r)


func test_a_place_opens_when_everyone_before_it_is_beaten():
	var w := Session.career.world
	var spots := WorldData.venues_in("harlan")
	assert_true(w.is_open(spots[0].id))
	assert_false(w.is_open(spots[1].id))
	var first := WorldData.crew(spots[0].id)
	w.beat(first[0])
	assert_false(w.is_open(spots[1].id), "one of the two is left")
	assert_string_contains(w.closed_text(spots[1].id), AiProfile.get_profile(first[1]).display_name)
	w.beat(first[1])
	assert_true(w.is_open(spots[1].id))
	assert_false(w.is_open(spots[2].id))
	_night()
	assert_string_contains(Session.career.start_night("heads_up", spots[2].id, "champ"), "closed")


func test_the_screen_refuses_a_closed_place():
	_night()
	var g := _garage()
	g.go_to("meet")
	var second: String = WorldData.venues_in("harlan")[1].id
	assert_ne(g.select_venue(second), "")
	assert_eq(g.current_venue().id, "harlan_dragway")
	assert_eq(g.meet_ids(), Array(WorldData.crew("harlan_dragway")))


func test_the_next_region_needs_everyone_beaten():
	var w := Session.career.world
	for i in 4:
		w.apply_bracket_win("harlan")
	assert_eq(w.rank_of_player("harlan"), 1)
	assert_does_not_have(w.unlocked, "sundown", "brackets alone don't open the road")
	for p in AiProfile.for_region("harlan"):
		w.beat(p.id)
	assert_has(w.unlocked, "sundown")
	for r in ["sundown", "minato", "alpenfeld", "puerto", "karsk"]:
		assert_does_not_have(w.unlocked, "finals")
		for p in AiProfile.for_region(r):
			w.beat(p.id)
	assert_has(w.unlocked, "finals")


func test_winning_a_race_counts_and_the_first_win_pays_best():
	var c := Session.career
	_night()
	var rival: String = WorldData.crew("harlan_dragway")[0]
	assert_eq(c.start_night("friendly", "harlan_dragway", rival), "")
	c.finish_night(1, 2, 1)
	assert_true(c.world.has_beaten(rival))
	c.world.beat(WorldData.crew("harlan_dragway")[1])
	var street: String = WorldData.venues_in("harlan")[1].id
	var other: String = WorldData.crew(street)[0]
	_night()
	assert_eq(c.start_night("heads_up", street, other), "")
	var pot := int(c.night.pot)
	assert_eq(c.finish_night(1, 2, 1), Career.CALLOUT_PRIZE + pot, "and what the loser put in")
	_night()
	if c.start_night("heads_up", street, other) == "":
		pot = int(c.night.pot)
		assert_eq(c.finish_night(1, 2, 1), Career.STREET_PRIZE + pot, "the second time it is just a street race")


func test_old_careers_keep_what_they_had():
	var w := WorldState.create()
	w.unlocked.append("sundown")
	w.apply_callout_win("sundown", w.callout_targets("sundown")[1])
	var d := w.to_dict()
	d.erase("beaten")
	var back := WorldState.from_dict(d)
	assert_eq(back.left_in("harlan"), [])
	assert_eq(back.left_in("sundown").size(), 7)
	var fresh := WorldState.create().to_dict()
	fresh.erase("beaten")
	assert_eq(WorldState.from_dict(fresh).left_in("harlan").size(), 8)


func test_two_more_regions():
	for id in ["puerto", "karsk"]:
		var r := WorldData.region(id)
		assert_not_null(r)
		assert_eq(AiProfile.for_region(id).size(), 8)
		assert_eq(WorldData.venues_in(id).size(), 4)
		for v in WorldData.venues_in(id):
			assert_not_null(ArtLibrary.backdrop(v.id), v.id)
			assert_has(Surface.BY_VENUE, v.id)
	assert_eq(WorldData.regions().map(func(r): return r.id), Array(WorldState.ORDER))


# --- under the town ---------------------------------------------------------------------

func test_the_undermarket_is_hidden_until_the_street_knows_you():
	var c := Session.career
	assert_false(WorldData.regions().any(func(r): return r.id == "under"), "on no list")
	_night()
	assert_false(Under.is_open(c))
	var g := _garage()
	g.go_to("town")
	assert_false(g.place_view.things.any(func(t): return t.id == "under"))
	c.world.street_wins = Under.STREET_WINS
	c.end_day()
	assert_false(c.world.found_under, "not in the first region")
	c.world.unlocked.append("sundown")
	c.end_day()
	assert_true(c.world.found_under)
	assert_eq(c.event.id, "black_card")
	DayEvents.answer(c, 0, Session.build)
	assert_false(Under.is_open(c), "nobody is there by day")
	_night()
	g.go_to("garage")
	g.go_to("town")
	assert_true(g.place_view.things.any(func(t): return t.id == "under"))
	g.go_to("under")
	assert_eq(g.place, "under")
	assert_true(Session.underground)
	g.go_to("meet")
	assert_eq(g.current_venue().id, "storm_drain")
	assert_eq(g.meet_ids().size(), 3)
	g.go_back()
	assert_eq(g.place, "under")
	g.go_to("town")
	assert_false(Session.underground)
	assert_eq(g.current_venue().id, "harlan_dragway")


func _find_under() -> Career:
	var c := Session.career
	c.world.found_under = true
	_night()
	c.money = 100000
	return c


func test_black_parts_beat_the_shops_and_no_strip_lets_them_in():
	var c := _find_under()
	for p in PartCatalog.black():
		assert_gt(p.price, 0)
		assert_false(PartCatalog.all().has(p), "in no shop")
		assert_not_null(ArtLibrary.part(p.id), p.id)
	var offers := Under.parts(c)
	assert_eq(offers.size(), Under.PARTS)
	assert_eq(Under.parts(c), offers, "the same all night")
	assert_eq(Under.buy_part(c, 0), "")
	assert_ne(Under.buy_part(c, 0), "", "only one of each")
	assert_eq(c.inventory[-1].part, offers[0].part)
	Session.build.install(PartCatalog.get_part("bm_tyres"))
	assert_string_contains(c.start_night("heads_up", "harlan_dragway", "rookie"), "Ghost compound")
	assert_eq(c.start_night("test", "harlan_dragway"), "", "a test pass is nobody's business")


func test_cars_without_papers():
	var c := _find_under()
	var hot := Under.cars(c)
	assert_eq(hot.size(), Under.CARS)
	var b := CarSave.parse(hot[0].car)
	assert_eq(b.origin, "hot")
	assert_lt(int(hot[0].price), Career.car_value(b) / 2)
	assert_lt(Career.car_sell_price(b), int(hot[0].price), "no money in selling it on")
	assert_lte(Under.papers_fee(b) + int(hot[0].price), b.model.price)
	assert_eq(Under.buy_car(c, 0), "")
	assert_eq(c.cars[-1].model, b.model.id)
	Session.build.origin = "hot"
	assert_string_contains(Under.strip_refusal(Session.build), "papers")
	assert_eq(Under.make_papers(c, Session.build), "")
	assert_eq(Under.strip_refusal(Session.build), "")


func test_the_fixer():
	var c := _find_under()
	assert_ne(Under.clear_heat(c), "", "nothing to fix")
	c.world.add_heat("mill_road", 60.0)
	assert_eq(Under.clear_heat(c), "")
	assert_eq(c.world.heat_at("mill_road"), 0.0)
	c.world.impound_until = c.day + 2
	assert_eq(Under.free_car(c), "")
	assert_false(c.impounded())


func test_a_special_race_every_night():
	var c := _find_under()
	var g := _garage()
	g.go_to("under")
	for i in Under.SPECIALS.size():
		c.day = 30 + i
		c.night = {}
		Session.event = null
		var kind := Under.special(c)
		g.open_window("race")
		assert_eq(g.start_special(), "", kind)
		assert_eq(c.night.kind, kind)
		if kind == "speed_run":
			assert_null(Session.event)
		else:
			assert_eq(Session.event.tree_type, ChristmasTree.TreeType.FLAG)
			assert_eq(Session.event.entrants.size(), 8 if kind == "cash_days" else 4)
			assert_false(Session.event.conditions.prepped)
	assert_eq(Under.speed_prize(100.0), 0)
	assert_gt(Under.speed_prize(250.0), Under.speed_prize(175.0))


func test_the_flag_gives_nothing_away():
	var seen := {}
	for seed in 12:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var t := ChristmasTree.new(ChristmasTree.TreeType.FLAG, 10.0 + ChristmasTree.roll_delay(ChristmasTree.TreeType.FLAG, rng))
		assert_eq(t.lit_lights(t.green_time_s() - 0.01), [] as Array[String], "no lights to count")
		assert_eq(t.lit_lights(t.green_time_s()), ["green"] as Array[String])
		seen[snappedf(t.green_time_s(), 0.1)] = true
	assert_gt(seen.size(), 6, "never when you expect it")
	var p := AiProfile.get_profile("moth")
	var spec := p.build().to_spec()
	var race := AiDriver.simulate([spec] as Array[CarSpec], [p] as Array[AiProfile], 3, ChristmasTree.TreeType.FLAG, [], Timeslip.EIGHTH_M)
	var slip := race.lanes[0].timeslip
	assert_false(slip.red_light())
	assert_between(slip.reaction_time_s(), 0.55, 1.1, "eyes first, then the foot")


func test_the_long_tunnel_is_half_a_mile():
	var v := WorldData.venue("long_tunnel")
	assert_eq(v.distance_text(), "805 m (1/2 mile)")
	var p := AiProfile.get_profile("mister_night")
	var et := AiDriver.typical_et(p, p.build().to_spec(), v.finish_m)
	assert_almost_eq(et, 13.9, 0.1)
	assert_eq(p.car_id(), "nocturne")


func test_the_nocturne_is_only_won():
	var c := _find_under()
	assert_false(CarCatalog.all().any(func(m): return m.id == "nocturne"))
	for p in AiProfile.for_region("under"):
		c.world.beat(p.id)
	c.tools.append("bay_3")
	c.end_day()
	assert_eq(c.event.id, "night_car")
	assert_true(c.cars.any(func(d): return d.model == "nocturne"))
	var n := c.cars.size()
	DayEvents.answer(c, 0, Session.build)
	c.end_day()
	assert_eq(c.cars.size(), n, "once")


func test_the_undermarket_is_saved():
	var c := _find_under()
	Under.buy_part(c, 1)
	c.world.street_wins = 9
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_true(back.world.found_under)
	assert_eq(back.world.street_wins, 9)
	assert_eq(back.market_sold, c.market_sold)


func test_a_work_order_due_today_is_the_next_step():
	var c := Session.career
	c.work.clear()
	var w := WorkOrders.make("service", c, RandomNumberGenerator.new())
	w.accepted = true
	w.due_day = c.day
	c.work.append(w)
	assert_string_contains(_garage().next_step(), "wants the car back today")
