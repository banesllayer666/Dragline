extends GutTest


func _view(l: Livery) -> CarView:
	var v := CarView.new()
	v.livery = l
	return v


func _body(v: CarView) -> Rect2:
	return v.silhouette()[0]


func test_kit_changes_the_body():
	var stock := Livery.new()
	var wide := Livery.new()
	wide.kit = "widebody"
	var lite := Livery.new()
	lite.kit = "drag_lite"
	assert_gt(_body(_view(wide)).size.x, _body(_view(stock)).size.x)
	assert_lt(_body(_view(lite)).size.y, _body(_view(stock)).size.y)


func test_wing_scoop_and_ride_height():
	var base := Livery.new()
	base.wing = "none"
	var n: int = _view(base).silhouette().size()
	var drag := Livery.new()
	drag.wing = "drag"
	drag.scoop = "cowl"
	var s: Array[Rect2] = _view(drag).silhouette()
	assert_eq(s.size(), n + 2)
	var top := 0.0
	for r in s:
		top = minf(top, r.position.y)
	assert_lt(top, -36.0, "a drag wing stands above the roof")
	var raised := Livery.new()
	raised.ride = 2
	assert_eq(_body(_view(raised)).position.y, _body(_view(Livery.new())).position.y - 2.0)


func test_every_option_draws():
	var count := 0
	for f in Livery.OPTIONS:
		for opt in Livery.OPTIONS[f]:
			var l := Livery.random_for(count)
			l.set(f, opt)
			var v: CarView = add_child_autofree(_view(l))
			v.nos_on = true
			v.spinning = true
			v.queue_redraw()
			count += 1
	await wait_process_frames(2)
	assert_gt(count, 20)
	for c in get_children():
		if c is CarView:
			assert_gt(c.draw_count, 0)


func test_no_livery_keeps_lane_colour():
	var v: CarView = add_child_autofree(CarView.new())
	v.body_color = Color("2d6ac8")
	assert_null(v.livery)
	assert_eq(v.paint(), Color("2d6ac8"))


func test_player_lane_uses_session_livery():
	Session.livery = Livery.random_for(9)
	var scene = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	assert_eq(scene.lane_views[0].livery.to_dict(), Session.livery.to_dict())
	Session.livery = Livery.new()
