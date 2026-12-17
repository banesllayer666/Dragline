extends GutTest
## Engines: one for every car, every layout its own, and always exactly at the revs shown.


func test_every_car_has_an_engine():
	for m in CarCatalog.all():
		assert_true(EngineVoice.LAYOUTS.has(m.id), m.id)
		assert_eq(EngineVoice.layout(m.id) == "electric", m.is_electric(), m.id)
	var kinds := {}
	for l in EngineVoice.LAYOUTS.values():
		kinds[l] = true
	for want in ["i4", "i6", "v6", "v8", "v10", "v12"]:
		assert_true(kinds.has(want), want)


## A loop holds a whole number of two-turn cycles at the speed it is said to be made at.
func test_loops_turn_as_fast_as_they_say():
	for id in EngineVoice._layouts():
		for set in ["on", "off"]:
			var last := 0.0
			for l in EngineVoice.loops(id, set):
				var s: AudioStreamWAV = load(EngineVoice.DIR + l.file)
				assert_not_null(s, l.file)
				assert_eq(s.loop_mode, AudioStreamWAV.LOOP_FORWARD, l.file)
				assert_almost_eq(s.get_length(), float(l.frames) / EngineVoice.rate(), 0.001, l.file)
				assert_almost_eq(float(l.cycles) * 120.0 / float(l.rpm), float(l.frames) / EngineVoice.rate(), 0.00002, l.file)
				assert_gt(float(l.rpm), last)
				last = l.rpm


func test_the_pitch_is_the_revs():
	var list := EngineVoice.loops("v8", "on")
	for rpm in [400.0, 899.0, 900.0, 1234.0, 3100.0, 5999.0, 7777.0, 9500.0]:
		var power := 0.0
		for b in EngineVoice.blend(list, rpm):
			assert_almost_eq(float(list[b[0]].rpm) * b[1], rpm, 0.01, "%d revs" % rpm)
			power += b[2] * b[2]
		assert_almost_eq(power, 1.0, 0.001, "as loud between two loops as on one")


func test_a_race_is_heard_at_the_revs_on_the_dial():
	Session.build = CarBuild.brand_new(CarCatalog.get_model("kanzai_raijin"))
	Session.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile("champ")), 1)
	var r: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	r.scene_changer = func(_p): pass
	r.set_physics_process(false)
	r.start_new_run(5)
	var ai := AiDriver.new(AiProfile.get_profile("champ"), 3)
	r.human_input_override = func(run): return ai.input_for(run)
	var top := 0.0
	var checked := 0
	for i in 120 * 40:
		r._step_event()
		r._update_views()
		var e: EngineSound = r.sound.mine
		assert_eq(e.layout, "i6") if i == 0 else null
		if i % 30 == 0 and not e.playing.is_empty():
			for id in e.playing:
				if id.begins_with("on_") or id.begins_with("off_"):
					var loop: Dictionary = EngineVoice.loops("i6", id.get_slice("_", 0))[int(id.get_slice("_", 1))]
					assert_almost_eq(float(loop.rpm) * float(e.playing[id]), float(r.hud.revs), 0.5)
					checked += 1
		top = maxf(top, r.hud.revs)
		if r._results_shown and r.hud.display_speed_mps < 1.0:
			break
	assert_gt(checked, 20)
	assert_gt(top, 5000.0)
	assert_lt(r.hud.revs, 1500.0, "back to idle when the car has rolled out")
	Session.event = null
	Session.reset_to_stock()


func test_every_named_sound_exists():
	for id in Sound.LEVELS:
		assert_not_null(Sound._stream(id), id)


func test_volumes_are_kept():
	Settings.volume_engines = 3
	Settings.save("user://test_settings.json")
	Settings.volume_engines = 8
	Settings.load_from("user://test_settings.json")
	assert_eq(Settings.volume_engines, 3)
	Settings._set_volume("volume_engines", 44)
	assert_eq(Settings.volume_engines, 10)
	Settings.volume_engines = 8
	DirAccess.remove_absolute("user://test_settings.json")
