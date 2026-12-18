extends RefCounted
## Pictures of the win marks and the way back to the meet (tools/preview.ps1 wins <folder> [pt]): cars with every
## kind of mark in every spot, the STYLE page, the car's papers, the meet after a race, and the race buttons.


func run(p: RefCounted, dir: String, pt := false) -> void:
	var root: Window = p.root
	var s: Node = root.get_node("Session")
	DayEvents.enabled = false
	Settings.hints = false
	if pt:
		Settings.language = "pt_PT"
		Lang.apply()
	_cars(p, dir)
	_cars(p, dir, true)
	s.start_career("normal", 7)
	var c: Career = s.career
	c.money = 23456
	Career.any_hour = true
	for i in 7:
		s.count_win(1.0 + i * 0.1)
	s.livery.mark = "logo"
	s.livery.mark_logo = "trophy"
	s.livery.mark_spot = "door"
	var other := CarBuild.brand_new(CarCatalog.get_model("kanzai_shiro"))
	for i in 23:
		CarWins.add(other, 1.0)
	c.cars.append(CarSave.to_dict(other, Livery.random_for(4)))
	c.tools.append("bay_3")
	var g: Control = load("res://src/garage/garage.tscn").instantiate()
	root.add_child(g)
	g.go_to("garage")
	for w in [["style", "decals"], ["car", "mine"], ["car", "garage"]]:
		g.close_window()
		g.open_window(w[0], w[1])
		await p._shot(g, "%s/%s_%s.png" % [dir, w[0], w[1]])
	g.queue_free()
	# Back from a race at the meet: the night goes on.
	s.place = "meet"
	s.night_open = true
	s.night_open_day = c.day
	c.races_tonight = 1
	c.bracket_tonight = true
	c.climbed_tonight = true
	g = load("res://src/garage/garage.tscn").instantiate()
	root.add_child(g)
	await p._shot(g, dir + "/meet_after_race.png")
	g.queue_free()
	# The race screen's buttons after a heads-up from the meet.
	s.night_open = false
	c.races_tonight = 0
	c.bracket_tonight = false
	c.climbed_tonight = false
	var rival := AiProfile.for_region("harlan")[0]
	c.night = {}
	c.start_night("heads_up", "harlan_dragway", rival.id)
	s.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", s.build), RaceEvent.ai_entrant(rival), 1)
	var race: Node = load("res://src/race/race.tscn").instantiate()
	root.add_child(race)
	race.set_physics_process(false)
	race.scene_changer = func(_p): pass
	s.event.report([0, 1])
	race._results_shown = true
	race._settle_if_career(s.event)
	race._update_buttons()
	for i in 4:
		await p.tree.process_frame
	var cv = load("res://tools/preview_draw.gd").Canvas.new()
	cv.d_rect(Rect2(0, 0, 480, 270), Color("1b1f3a"))
	p._controls(cv, race._ui)
	cv.d_string(PixelSkin.font("strong"), Vector2(20, 60), "Footer of the results:" + race._meet_hint(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
	cv.d_string(PixelSkin.font("strong"), Vector2(20, 76), "Night goes on: %s, races tonight %d, next pays %d%%" % [s.night_open, c.races_tonight, roundi(c.later_pay() * 100)], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
	cv.save(dir + "/race_buttons.png")
	race.queue_free()
	# The third event of the night: the results say why the night ends there.
	s.close_night()
	s.place = "meet"
	c.races_tonight = 2
	var third := AiProfile.for_region("harlan")[1]
	c.start_night("heads_up", "harlan_dragway", third.id)
	s.event = RaceEvent.heads_up(RaceEvent.human_entrant("You", s.build), RaceEvent.ai_entrant(third), 1)
	race = load("res://src/race/race.tscn").instantiate()
	root.add_child(race)
	race.set_physics_process(false)
	race.scene_changer = func(_p): pass
	race._update_buttons()
	for i in 4:
		await p.tree.process_frame
	cv = load("res://tools/preview_draw.gd").Canvas.new()
	cv.d_rect(Rect2(0, 0, 480, 270), Color("1b1f3a"))
	p._controls(cv, race._ui)
	cv.d_string(PixelSkin.font("strong"), Vector2(20, 60), "Before the result: the leave button says the day ends", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
	s.event.report([0, 1])
	race._results_shown = true
	race._settle_if_career(s.event)
	cv.d_string(PixelSkin.font("strong"), Vector2(20, 76), "Footer of the results:" + race._meet_hint(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
	cv.d_string(PixelSkin.font("strong"), Vector2(20, 92), s.last_night_message, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
	cv.save(dir + "/race_third_event.png")
	race.queue_free()
	# The controls, with the key for the meet.
	var t2: Control = load("res://src/menu/title.tscn").instantiate()
	root.add_child(t2)
	var set: SettingsScreen = t2.show_controls()
	set.show_page("keys")
	await p._shot(t2, dir + "/keys.png")
	t2.queue_free()


## Cars side by side, with each kind of mark; `left`: standing mirrored, as the meet's left row has them. Facing right,
## also the list pictures (CarThumb) of the same cars, in marks_thumbs.png.
func _cars(p: RefCounted, dir: String, left := false) -> void:
	var cv = load("res://tools/preview_draw.gd").Canvas.new()
	cv.d_rect(Rect2(0, 0, 480, 270), Color("3a3f52"))
	var rows := [["vortek_stinger_gt", "logo", "star", "door", 3], ["kanzai_shiro", "logo", "skull", "rear", 8], ["brennwald_blitz", "count", "star", "front", 12],
		["ashdown_meteor", "tally", "star", "door", 7], ["vortek_stinger_gt", "logo", "flag", "window", 26], ["kanzai_shiro", "tally", "star", "rear", 23],
		["ashdown_bluebird", "logo", "custom", "front", 5], ["brennwald_blitz", "logo", "crown", "door", 10]]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color("30b8c0"))
	img.fill_rect(Rect2i(16, 16, 32, 32), Color("e0b020"))
	var custom: String = WinMarks.from_image(img).b64
	var thumbs := Image.create(1120, 1000, false, Image.FORMAT_RGBA8)
	thumbs.fill(Color("262b3a"))
	for i in rows.size():
		var r: Array = rows[i]
		var l := Livery.random_for(i * 3 + 1)
		l.wing = "none"
		l.number = -1 if i % 2 else 7
		l.mark = r[1]
		l.mark_logo = r[2]
		l.mark_spot = r[3]
		l.wins = r[4]
		l.mark_image = custom
		var v = p._on_canvas("res://src/race/car_view.gd", cv)
		v.model_id = r[0]
		v.livery = l
		cv.scale = 1.6
		cv.at = Vector2(10 + (i % 2) * 240 + (0 if left else 172), 8 + (i / 2) * 66 + 58)
		v.mirrored = left
		cv.mirror = -1.0 if left else 1.0
		v._draw()
		cv.scale = 1.0
		cv.mirror = 1.0
		cv.at = Vector2.ZERO
		cv.d_string(PixelSkin.font("strong"), Vector2(10 + (i % 2) * 240, 12 + (i / 2) * 66), "%s %s %s %d" % [r[1], r[2], r[3], r[4]], HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color.WHITE)
		if not left:
			var pic := CarThumb.image(r[0], l)
			pic.resize(pic.get_width() * 4, pic.get_height() * 4, Image.INTERPOLATE_NEAREST)
			thumbs.blend_rect(pic, Rect2i(Vector2i.ZERO, pic.get_size()), Vector2i((i % 2) * 560 + 20, (i / 2) * 250 + 20))
	cv.save(dir + ("/cars_left.png" if left else "/cars.png"))
	if not left:
		thumbs.save_png(dir + "/marks_thumbs.png")
		print("preview: ", dir + "/marks_thumbs.png")
