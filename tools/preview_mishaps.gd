extends RefCounted
## Breakdowns as the race shows them (tools/preview.ps1 mishaps <folder>): the moment after each happens on the airfield road, the dog
## on the strip, every animal in its four steps, and the Service page of a ruined engine.

const CASES := [[Trouble.TYRE, 150.0, 0.4], [Trouble.TYRE, 150.0, 2.0], [Trouble.ENGINE, 120.0, 0.5], [Trouble.STUCK, 40.0, 0.6], [Trouble.TURBO, 90.0, 0.8], [Trouble.PLUG, 0.0, 1.2],
	[Trouble.NO_START, 0.0, 1.5], [Trouble.CLUTCH, 8.0, 0.7], [Trouble.AXLE, 1.0, 0.5], [Trouble.ANIMAL, 60.0, 0.5], [Trouble.ANIMAL, 60.1, 1.15], [Trouble.ANIMAL, -1.0, 2.0], [Trouble.ANIMAL, -1.2, 3.1]]


func run(p: RefCounted, dir: String, pt := false) -> void:
	var s: Node = p.root.get_node("Session")
	if pt:
		Settings.language = "pt_PT"
		Lang.apply()
	Mishap.enabled = true
	Settings.hints = false
	_animals(p, dir + "/animals.png")
	for i in CASES.size():
		var at: Array = CASES[i]
		s.enter_sandbox()
		s.reset_to_stock()  # the last one left it broken
		s.build.install(PartCatalog.get_part("t61_turbo"))
		s.build.tune.boost_psi = 12.0
		s.sandbox_phase = "day" if i % 2 == 0 else "night"
		s.test_drive_m = Timeslip.QUARTER_M if at[1] >= 0.0 else 0.0
		Mishap.next = {"kind": at[0], "at_m": at[1], "strength": 1.0}
		var r: Node = load("res://src/race/race.tscn").instantiate()
		p.root.add_child(r)
		r.set_physics_process(false)
		var ai := AiDriver.new(AiProfile.get_profile("champ"), 5)
		var flat: bool = at[2] > 1.1 and at[0] in [Trouble.TYRE, Trouble.ANIMAL]
		r.human_input_override = func(run):
			var i2: RunInput = ai.input_for(run)
			if flat and run.phase == DragRun.Phase.RUNNING:
				i2.throttle = 1.0
			return i2
		var left := 0.0
		while left < at[2]:
			r._step_solo()
			r._update_views()
			var t: Trouble = r.run.car.trouble
			if t.on or at[0] in [Trouble.NO_START, Trouble.PLUG] or at[1] < 0.0:
				left += 1.0 / 120.0
		_shot(p, r, "%s/%02d_%s.png" % [dir, i, Mishap.KEYS.get(at[0], "animal")])
		r.queue_free()
		await p.tree.process_frame
	s.start_career("normal", 7)
	s.career.money = 420
	for id in [Mishap.ENGINE_FAULT, Mishap.PLUG_FAULT]:
		Mishap._known(s.build, id)
	s.build.wear.merge({"short_block": 100.0, "gearbox": 88.0, "tyres": 61.0}, true)
	var g: Control = load("res://src/garage/garage.tscn").instantiate()
	p.root.add_child(g)
	g.open_window("service")
	await p._shot(g, dir + "/service.png")
	g.queue_free()
	var set := SettingsScreen.new()
	p.root.add_child(set)
	set.show_page("races")
	await p._shot(set, dir + "/settings.png")


func _copy(p: RefCounted, cv: RefCounted, of: Object, path: String, fields: Array) -> Object:
	var v: Object = p._on_canvas(path, cv)
	for f in fields:
		v.set(f, of.get(f))
	return v


## The race as it stands now.
func _shot(p: RefCounted, r: Node, path: String) -> void:
	var cv: RefCounted = load("res://tools/preview_draw.gd").Canvas.new()
	var cam: Vector2 = r.camera.position
	var bd := _copy(p, cv, r.backdrop, "res://src/race/backdrop_view.gd", ["venue_id", "ground_y", "scroll_x"])
	cv.at = Vector2.ZERO
	bd._draw_backdrop()
	cv.at = Vector2(240, 135) - cam
	var tv: Object = p._on_canvas("res://src/race/track_view.gd", cv)
	tv.venue_id = r.track_view.venue_id
	tv.finish_m = r.track_view.finish_m
	tv.set_lanes(r.track_view.lane_count, r.track_view.lane_spacing)
	tv._draw()
	for s in [r.mishaps._crew, r.mishaps._animal]:
		if s.visible:
			var size: Vector2 = s.texture.get_size() * s.scale
			cv.d_texture_rect(s.texture, Rect2(s.position, Vector2(-size.x if s.flip_h else size.x, size.y)))
	for car in r.lane_views:
		var v := _copy(p, cv, car, "res://src/race/car_view.gd", ["model_id", "livery", "label", "pitch", "heave", "wheel_angle", "tyre_part", "spinning", "nos_on", "own_smoke"])
		cv.at = Vector2(240, 135) - cam + car.position
		cv.scale = absf(car.scale.y)
		cv.mirror = signf(car.scale.x)
		v._draw()
		cv.mirror = 1.0
		cv.scale = 1.0
	cv.at = Vector2(240, 135) - cam
	_copy(p, cv, r.fx, "res://src/race/race_fx.gd", ["_puffs", "lights_at", "lit"])._draw()
	cv.at = Vector2.ZERO
	var over := _copy(p, cv, r.overlay, "res://src/race/race_overlay.gd", ["_banner", "_banner_colour", "_banner_s", "_banner_y", "_banner_t", "_streaks", "speed_mps", "left"])
	over._draw()
	_copy(p, cv, r.hud, "res://src/race/hud.gd", ["run", "revs", "display_speed_mps", "lanes", "watch_text", "slip_out", "coach", "quiet", "brake_on"])._draw()
	_copy(p, cv, r.mishaps.signs, "res://src/race/mishap_signs.gd", ["what", "animal", "from_seat", "seat_left"])._draw()
	if r.timeslip_panel.visible:
		var slip: Object = p._on_canvas("res://src/race/timeslip_panel.gd", cv)
		slip._lines = r.timeslip_panel.lines()
		slip._draw()
	cv.save(path)


func _animals(p: RefCounted, path: String) -> void:
	var cv: RefCounted = load("res://tools/preview_draw.gd").Canvas.new()
	cv.d_rect(Rect2(0, 0, 480, 270), Color("4a4d58"))
	var y := 20.0
	for id in Trouble.ANIMALS:
		for f in RoadAnimal.FRAMES:
			var tex := RoadAnimal.picture(id, f)
			cv.d_texture_rect(tex, Rect2(Vector2(20 + f * 100, y), tex.get_size() * 2.0))
		y += RoadAnimal.LOOKS[id].size.y * 2.0 + 8.0
	cv.save(path)
