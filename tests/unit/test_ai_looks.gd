extends GutTest


func test_every_driver_has_a_stable_look():
	var bodies := {}
	var n := 0
	for r in ["harlan", "sundown", "minato", "alpenfeld"]:
		for p in AiProfile.for_region(r):
			var l := p.look()
			assert_eq(l.to_dict(), p.look().to_dict(), "stable")
			assert_eq(Livery.from_dict(l.to_dict()).to_dict(), l.to_dict(), "valid")
			bodies[l.body + l.stripe + str(l.number)] = true
			n += 1
	assert_eq(n, 32)
	assert_gt(bodies.size(), 28, "nearly all different")


func test_event_lanes_show_ai_looks():
	Session.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build),
		RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 2)
	var scene = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	var ai_lane := 1 if scene.human_lane == 0 else 0
	assert_eq(scene.lane_views[ai_lane].livery.to_dict(), AiProfile.get_profile("rookie").look().to_dict())
	assert_eq(scene.lane_views[scene.human_lane].livery.to_dict(), Session.livery.to_dict())
	Session.event = null
