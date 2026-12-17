extends GutTest
## Every venue's strip has its own surface, and the track draws with it.


func test_every_venue_has_a_surface_of_its_own():
	var seen := {}
	for r in WorldData.regions():
		for v in WorldData.venues_in(r.id):
			assert_true(Surface.BY_VENUE.has(v.id), v.id)
			var s := Surface.of(v.id)
			for k in ["road", "seam", "verge", "line", "post"]:
				assert_true(Color.html_is_valid(s[k]), "%s %s" % [v.id, k])
			assert_true(s.edge in ["wall", "rail", "fence", "kerb", "none"], v.id)
			assert_gt(absf(Color(s.road).get_luminance() - Color(s.line).get_luminance()), 0.12, v.id + ": lines can be seen")
			seen[s.road + s.verge + s.edge] = true
	assert_eq(seen.size(), 29)
	assert_eq(Surface.BY_VENUE.size(), 32, "no left-over surfaces: the venues and the test road")
	assert_eq(Surface.of("nowhere"), Surface.PLAIN)


func test_the_track_draws_on_every_edge_kind():
	for id in ["harlan_dragway", "mill_road", "truck_stop", "dry_lake", "wangan"]:
		var t: TrackView = add_child_autofree(TrackView.new())
		t.venue_id = id
		t.set_lanes(3, 40.0)
		await wait_process_frames(2)
		assert_gt(t.draw_count, 0, id)


func test_the_race_uses_the_venues_surface():
	Session.venue_id = "dry_lake"
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	assert_eq(scene.track_view.venue_id, "dry_lake")
	Session.venue_id = ""
