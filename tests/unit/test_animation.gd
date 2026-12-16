extends GutTest
## The moving parts of the picture, and that they leave races alone.

const DT := 1.0 / 120.0


func after_each():
	Session.event = null
	Session.reset_to_stock()
	Settings.shake = true


func _car() -> CarView:
	var v: CarView = add_child_autofree(CarView.new())
	v.model_id = "kanzai_shiro"
	return v


func _settle(v: CarView, accel: float, s := {}, n := 120) -> void:
	for i in n:
		v.animate(10.0, accel, s, DT, 24.0)


func test_body_squats_dips_and_lifts():
	var v := _car()
	_settle(v, 8.0)
	assert_gt(v.pitch, 0.01, "nose up under power")
	var front := v.wheel_at(1, v.sprite_wheels())
	assert_eq(front, Vector2(v.sprite_wheels()[1].x, v.sprite_wheels()[1].y), "the springs take it: the wheel stays down")
	_settle(v, 8.0, {"shifting": true})
	assert_lt(v.pitch, 0.0, "a dip on the shift")
	_settle(v, 8.0, {"wheelie": true})
	assert_lt(v.wheel_at(1, v.sprite_wheels()).y, front.y - 4.0, "front wheel off the road")
	_settle(v, -8.0, {"chute": true})
	assert_lt(v.pitch, 0.0, "dives under the parachute")
	assert_eq(v.chute, 1.0)
	_settle(v, 0.0, {}, 240)
	assert_almost_eq(v.pitch, 0.0, 0.002)
	assert_eq(v.chute, 0.0)


func test_smoke_flames_and_sparks_come_and_go():
	var fx: RaceFx = add_child_autofree(RaceFx.new())
	for i in 60:
		fx.tyre_smoke(0, Vector2(0, 214), 1.0, 1.0, DT)
		fx.nos_flame(0, Vector2(0, 205), 500.0, 1.0, DT)
		fx.breakdown(0, Vector2(0, 205), 500.0, DT)
		fx.advance(DT)
	assert_gt(fx.puff_count(), 30)
	for i in 2000:
		fx.shift_flame(Vector2.ZERO, 0.0, 1.0)
		fx.sparks(Vector2.ZERO, 0.0)
	assert_lte(fx.puff_count(), RaceFx.MAX_PUFFS, "never more than the screen can take")
	for i in 400:
		fx.advance(DT)
	assert_eq(fx.puff_count(), 0)


func test_overlay_banner_streaks_and_confetti():
	var o: RaceOverlay = add_child_autofree(RaceOverlay.new())
	o.show_banner("Oil!", Color.WHITE, 1.0)
	o.celebrate()
	o.speed_mps = 90.0
	for i in 60:
		o.advance(DT)
	assert_eq(o.banner(), "Oil!")
	assert_gt(o.confetti_count(), 0)
	assert_gt(o._streaks.size(), 5)
	for i in 1200:
		o.advance(DT)
	assert_eq(o.banner(), "")
	assert_eq(o.confetti_count(), 0)


func _race() -> Node:
	Session.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 1)
	var r: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	r.scene_changer = func(_p): pass
	r.set_physics_process(false)
	return r


## A whole race with the pictures on: launch kick, smoke, banner, parachute.
func test_a_race_moves():
	var r := _race()
	var ai := AiDriver.new(AiProfile.get_profile("champ"), 3)
	r.human_input_override = func(run): return ai.input_for(run)
	var kicked := false
	var puffs := 0
	var chute := 0.0
	var lit := false
	for i in 120 * 60:
		r._step_event()
		r._update_views()
		kicked = kicked or r.trauma > 0.6
		puffs = maxi(puffs, r.fx.puff_count())
		lit = lit or r.fx.lit.has("green")
		chute = maxf(chute, r.car_view.chute)
		if r._results_shown and r.overlay.confetti_count() == 0 and chute >= 1.0:
			break
	assert_true(r._results_shown)
	assert_true(kicked, "the launch is felt")
	assert_true(lit, "the lights by the track work")
	assert_gt(puffs, 5)
	assert_eq(chute, 1.0)
	assert_true(r.overlay.banner() in ["YOU WIN!", "YOU LOSE"], r.overlay.banner())


func test_pictures_do_not_change_the_result():
	var times := []
	for pictures in [true, false]:
		var r := _race()
		r.start_new_run(77)
		var ai := AiDriver.new(AiProfile.get_profile("champ"), 3)
		r.human_input_override = func(run): return ai.input_for(run)
		for i in 120 * 60:
			r._step_event()
			if pictures:
				r._update_views()
			if r._results_shown:
				break
		times.append(r.run.timeslip.et_s())
		r.free()
	assert_gt(times[0], 5.0)
	assert_eq(times[0], times[1])


func test_shake_can_be_switched_off():
	var r := _race()
	Settings.shake = false
	r.trauma = 1.0
	r._update_views()
	assert_eq(r.camera.offset, Vector2.ZERO)


func test_the_car_drives_onto_the_stage():
	var s: CarStage = add_child_autofree(CarStage.new())
	s.show_car(Session.build, Session.livery)
	assert_false(s.is_driving_in(), "already standing there when the garage opens")
	var at := s.view.position
	s.show_car(CarBuild.brand_new(CarCatalog.get_model("vortek_hauler")), Session.livery)
	assert_true(s.is_driving_in())
	assert_lt(s.view.position.x, at.x)
	for i in 90:
		s._process(1.0 / 60.0)
	assert_false(s.is_driving_in())


func test_title_lights_count_down():
	assert_eq(TitleFx.lamps(0.0), [])
	assert_true(TitleFx.lamps(2.7).has("amber1"))
	assert_true(TitleFx.lamps(5.0).has("green"))


func test_fade_goes_once():
	assert_false(Fade.busy)
	assert_false(Fade._cover.visible)
