extends GutTest
## Rival reactions after the random green (M15, M16), rivals who remember you, and the catch-up (RivalMemory).

var c: Career


func before_each() -> void:
	Settings.rival_help = true
	Session.underground = false
	c = Career.create("normal", 7)


func after_each() -> void:
	Settings.rival_help = true
	Session.career = null


## A night against `id` at a strip of `region`, settled as `won` (by RivalMemory, as Career.finish_night does).
func _night(id: String, won: bool, region := "harlan", stake := {}) -> void:
	c.night = {"kind": "heads_up", "venue": WorldData.legal_venue(region).id, "opponent": id}
	if not stake.is_empty():
		c.night["stake"] = stake
	RivalMemory.after_night(c, won)
	c.night = {}


func _after_green(p: AiProfile) -> float:
	return AiDriver.LIGHT_REACTION_S + p.reaction_mean_s


# --- the reactions ------------------------------------------------------------------------------

func test_nobody_reacts_quicker_than_a_sharp_human_and_rookies_are_slower_than_most():
	for rid in WorldState.LADDER_REGIONS + PackedStringArray([WorldState.HIDDEN]):
		var list := AiProfile.for_region(rid)
		for p in list:
			assert_between(_after_green(p), 0.205, 0.40, p.id)
		for i in list.size() - 1:
			assert_gte(list[i].reaction_mean_s, list[i + 1].reaction_mean_s, "%s: the stronger are quicker (%s)" % [rid, list[i + 1].id])
		if rid != WorldState.HIDDEN:
			assert_between(_after_green(list[-1]), 0.205, 0.25, "%s champion: about a sharp player" % rid)
	assert_gte(_after_green(AiProfile.get_profile("rookie")), 0.35, "a rookie is slower than a typical player (0.25-0.30 s)")
	assert_lt(_after_green(AiProfile.get_profile("ruslan_karelin")), _after_green(AiProfile.get_profile("champ")), "later regions are quicker")


## 2,000 starts a driver, drawn as AiDriver draws them: the reaction after green and the red lights stay in their bands.
func test_two_thousand_starts_a_tier():
	var bands := {"rookie": [0.36, 0.42, 0.0, 0.01], "regular": [0.30, 0.34, 0.0, 0.01], "wildcard": [0.29, 0.34, 0.06, 0.2], "hothead": [0.26, 0.31, 0.06, 0.2],
		"veteran": [0.255, 0.275, 0.0, 0.005], "champ": [0.235, 0.255, 0.0, 0.005], "ivy_santos": [0.225, 0.245, 0.0, 0.005], "viktor_hale": [0.21, 0.23, 0.0, 0.005],
		"ruslan_karelin": [0.20, 0.22, 0.0, 0.005], "mister_night": [0.198, 0.215, 0.0, 0.005]}
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for id in bands:
		var p := AiProfile.get_profile(id)
		var reds := 0
		var sum := 0.0
		for i in 2000:
			var r := dice.randfn(p.reaction_mean_s, p.reaction_spread_s)
			if r < 0.0:
				reds += 1
			else:
				sum += AiDriver.LIGHT_REACTION_S + r
		var mean := sum / (2000 - reds)
		gut.p("%s: %.3f s after green, %.1f %% red" % [id, mean, reds / 20.0])
		assert_between(mean, bands[id][0], bands[id][1], id)
		assert_between(reds / 2000.0, bands[id][2], bands[id][3], id + " red lights")


func test_legend_can_be_beaten_from_a_browser():
	# The hardest pairing: the finals, many rounds on. A perfect pass and a sharp start in a browser (0.25 s) still wins.
	var p := AiProfile.finals_field()[-1]
	var who := Legend.driver(p, 1)
	var total_theirs := Legend.margin(p, "finals", 9) + Legend.HUMAN_FLOOR_S + AiDriver.LIGHT_REACTION_S  # over your best ET
	assert_gte(total_theirs, 0.249, "they let go %.3f s after green, in effect" % total_theirs)
	assert_between(AiDriver.LIGHT_REACTION_S + who.reaction_mean_s, 0.195, 0.22, "and they are a sharp human themselves")


func test_the_odds_take_a_real_reaction():
	assert_eq(Career.YOUR_REACTION, RivalMemory.RT_DEFAULT)
	assert_almost_eq(RivalMemory.your_reaction(c), 0.13, 1e-6, "0.30 s after green before you have raced")
	for i in 10:
		RivalMemory.note_start(c, 0.05)
	assert_almost_eq(RivalMemory.your_reaction(c), 0.05, 1e-6, "then your own")


# --- memory -------------------------------------------------------------------------------------

func test_a_rival_you_beat_practises_and_goes_to_the_dyno_within_caps():
	var id := "ruslan_karelin"  # the quickest of the ladders
	var p := AiProfile.get_profile(id)
	Settings.rival_help = false
	for i in 20:
		_night(id, true, "karsk")
	var m := RivalMemory.of(c, id)
	assert_eq(int(m.won), 20)
	assert_eq(int(m.streak), 20)
	assert_almost_eq(float(m.practice), RivalMemory.PRACTICE_MAX, 1e-6, "practice is capped")
	assert_eq(int(m.dyno), RivalMemory.DYNO_MAX, "three dyno levels at most")
	var a := RivalMemory.adjust(c, p, WorldData.legal_venue("karsk"))
	assert_almost_eq(a.profile.reaction_mean_s, RivalMemory.QUICKEST_S, 1e-6, "never quicker than 0.20 s after green")
	assert_almost_eq(float(a.power), pow(1.0 + RivalMemory.DYNO_POWER, 3), 1e-6)
	var e := RivalMemory.entrant(c, RaceEvent.ai_entrant(p), WorldData.legal_venue("karsk"))
	assert_almost_eq(e.build.power_tweak, p.tweak * pow(1.0 + RivalMemory.DYNO_POWER, 3), 1e-6)
	assert_eq(p.reaction_mean_s, AiProfile.get_profile(id).reaction_mean_s, "the driver of other careers stays as they are")
	assert_eq(AiProfile.get_profile(id).build().power_tweak, p.tweak)


func test_a_slow_rival_gains_the_whole_practice():
	Settings.rival_help = false
	var p := AiProfile.get_profile("rookie")
	for i in 3:
		_night("rookie", true)
	var a := RivalMemory.adjust(c, p)
	assert_almost_eq(a.profile.reaction_mean_s, p.reaction_mean_s - 3 * RivalMemory.PRACTICE_STEP, 1e-6)
	assert_eq(RivalMemory.dyno(c, "rookie"), 1, "the second win in a row sends them to the dyno")


func test_losing_to_them_resets_the_streak_and_they_get_lazy():
	_night("regular", true)
	_night("regular", false)
	var m := RivalMemory.of(c, "regular")
	assert_eq(int(m.streak), 0)
	assert_eq(int(m.lost), 1)
	assert_almost_eq(float(m.practice), RivalMemory.PRACTICE_STEP - RivalMemory.COMPLACENT_S, 1e-6)
	_night("regular", true)
	_night("regular", true)
	assert_eq(RivalMemory.dyno(c, "regular"), 1, "two in a row again")


func test_practice_fades_when_you_dont_meet_but_the_dyno_stays():
	for i in 4:
		_night("sharp", true)
	var practice := RivalMemory.practice_s(c, "sharp")
	c.day += RivalMemory.FORGET_DAYS
	assert_almost_eq(RivalMemory.practice_s(c, "sharp"), practice / 2.0, 1e-6)
	c.day += RivalMemory.FORGET_DAYS
	assert_almost_eq(RivalMemory.practice_s(c, "sharp"), practice / 4.0, 1e-6)
	assert_eq(RivalMemory.dyno(c, "sharp"), 2)


func test_a_lost_pink_slip_brings_them_back_from_the_dyno():
	_night("veteran", true, "harlan", {"type": "pink", "amount": 0})
	assert_eq(RivalMemory.dyno(c, "veteran"), 1)


func test_only_one_against_one_and_not_your_drivers():
	c.night = {"kind": "bracket", "venue": WorldData.legal_venue("harlan").id, "opponent": "rookie"}
	RivalMemory.after_night(c, true)
	assert_true(c.rivals.is_empty(), "brackets don't count")
	c.night = {"kind": "heads_up", "venue": WorldData.legal_venue("harlan").id, "opponent": "nobody"}
	RivalMemory.after_night(c, true)
	assert_true(c.rivals.is_empty())
	c.night = {"kind": "heads_up", "venue": WorldData.legal_venue("harlan").id, "opponent": "rookie"}
	RivalMemory.after_night(c, true, false)
	assert_eq(RivalMemory.of(c, "rookie").won, 1, "they remember whoever beat them")
	assert_false(c.adapt.has("win"), "but your own share of wins is yours")


func test_no_memory_in_the_finals_under_the_town_or_new_game_plus():
	_night("champ", true, "finals")
	assert_false(c.rivals.has("champ"), "the finals")
	c.night = {"kind": "heads_up", "venue": "storm_drain", "opponent": "moth"}
	RivalMemory.after_night(c, true)
	assert_false(c.rivals.has("moth"), "the Undermarket")
	Session.underground = true
	_night("rookie", true)
	assert_false(c.rivals.has("rookie"), "the underground meet")
	Session.underground = false
	for i in 4:
		_night("rookie", true)
	var p := AiProfile.get_profile("rookie")
	assert_eq(RivalMemory.adjust(c, p, WorldData.legal_venue("finals")).power, 1.0, "they bring their finals car")
	c.difficulty = Legend.DIFFICULTY
	var a := RivalMemory.adjust(c, p)
	assert_eq(a.profile, p, "New Game+ has its own rivals")
	assert_eq(a.power, 1.0)


func test_what_the_player_is_shown():
	assert_eq(RivalMemory.card_line(c, "rookie"), "", "a stranger")
	_night("rookie", true)
	assert_eq(RivalMemory.card_line(c, "rookie"), "Against Rusty: 1 won, 0 lost. Rusty has been practising starts.")
	_night("rookie", true)
	assert_string_contains(RivalMemory.card_line(c, "rookie"), "Rusty fitted more power since you last met")
	_night("rookie", false)
	var line := RivalMemory.card_line(c, "rookie")
	assert_string_contains(line, "Against Rusty: 2 won, 1 lost")
	assert_string_contains(line, "Rusty's car has been to the dyno (1)", "seen it now")
	assert_false(line.contains("practising"), "nothing new since")


# --- the catch-up ------------------------------------------------------------------------------

func test_the_catch_up_is_half_of_a_slow_start_and_capped():
	assert_eq(RivalMemory.assist_s(c), 0.0, "nothing before five starts")
	for i in 10:
		RivalMemory.note_start(c, 0.23)  # 0.40 s after green
	assert_almost_eq(RivalMemory.your_reaction(c), 0.23, 0.001, "measured within 10 starts")
	assert_almost_eq(RivalMemory.assist_s(c), 0.08, 0.001)
	for i in 30:
		RivalMemory.note_start(c, 0.4)  # asleep
		RivalMemory.note_series(c, false)
	assert_lte(RivalMemory.assist_s(c), RivalMemory.ASSIST_MAX, "never more than 0.08 s")
	var p := AiProfile.get_profile("champ")
	assert_almost_eq(RivalMemory.adjust(c, p).profile.reaction_mean_s, p.reaction_mean_s + RivalMemory.ASSIST_MAX, 1e-6)


func test_a_quick_or_winning_player_gets_no_help():
	for i in 20:
		RivalMemory.note_start(c, 0.04)  # 0.21 s
	assert_eq(RivalMemory.assist_s(c), 0.0)
	var d := Career.create("normal", 3)
	for i in 20:
		RivalMemory.note_start(d, 0.15)
		RivalMemory.note_series(d, true)
	assert_eq(RivalMemory.assist_s(d), 0.0, "winning nearly every time takes it away")


func test_the_catch_up_is_off_on_hardcore_in_new_game_plus_and_when_switched_off():
	for i in 10:
		RivalMemory.note_start(c, 0.3)
	assert_gt(RivalMemory.assist_s(c), 0.0)
	var champ := AiProfile.get_profile("champ")
	assert_eq(RivalMemory.adjust(c, champ, null, false).profile, champ, "not when one of your drivers races")
	Settings.rival_help = false
	assert_eq(RivalMemory.assist_s(c), 0.0, "switched off")
	Settings.rival_help = true
	for diff in ["hardcore", Legend.DIFFICULTY]:
		c.difficulty = diff
		assert_eq(RivalMemory.assist_s(c), 0.0, diff)
	var p := AiProfile.get_profile("pro")
	assert_eq(RivalMemory.adjust(null, p).profile, p, "no career")


func test_never_online():
	Session.career = c
	for i in 10:
		RivalMemory.note_start(c, 0.3)
	for id in ["champ", "pro", "veteran"]:
		for i in 6:
			_night(id, true)
	assert_gt(RivalMemory.assist_s(c), 0.0)
	var lb := Loopback.new(2)
	lb.join(1, "Ana")
	lb.join(2, "Bo")
	lb.send(1, {"t": "create_room", "format": "wide", "size": 4})
	lb.send(2, {"t": "join_room", "room": lb.room().id})
	lb.send(1, {"t": "start_room"})
	lb.tick()
	var ais := lb.room().event.entrants.filter(func(e): return not e.is_human)
	assert_eq(ais.size(), 2)
	for e in ais:
		var p := AiProfile.get_profile(e.profile.id)
		assert_eq(e.profile.reaction_mean_s, p.reaction_mean_s, "online, %s is as everybody else sees them" % p.id)
		assert_eq(e.build.power_tweak, p.tweak)


## A whole season of one-against-one series against rivals of your level, with memory and catch-up on: whoever is
## struggling ends up winning 55-65 %, and the one who wins anyway is never held back by it.
func test_struggling_players_settle_in_the_band():
	# [who, reaction, spread, the car you lack (s), whether the catch-up can bring them into the band]
	for kind in [["casual", 0.23, 0.08, 0.0, true], ["decent", 0.13, 0.05, 0.03, true], ["good, a little slower car", 0.08, 0.03, 0.02, true],
			["decent, car far too slow", 0.13, 0.05, 0.12, false], ["sharp, quicker car", 0.04, 0.01, -0.05, false]]:
		var d := Career.create("normal", 5)
		var dice := RandomNumberGenerator.new()
		dice.seed = 3
		var ids := ["rookie", "regular", "wildcard", "sharp", "hothead", "veteran", "pro", "champ"]
		var won := 0
		var late := 0
		for s in 300:
			var id: String = ids[s % ids.size()]
			var p := AiProfile.get_profile(id)
			var a := RivalMemory.adjust(d, p)
			# Rivals of your level: your car makes up for your reaction against theirs as they were (not their practice, which
			# nobody sees; their dyno you do), less the car you lack (kind[3]).
			var car_gap := (p.reaction_mean_s - float(kind[1])) + float(kind[3])
			var mine := 0
			var theirs := 0
			while mine < 2 and theirs < 2:
				var me := dice.randfn(float(kind[1]), float(kind[2]))
				RivalMemory.note_start(d, me)
				var them := dice.randfn(a.profile.reaction_mean_s, a.profile.reaction_spread_s)
				var gap := them + dice.randfn(0.0, 0.02) - (me + car_gap + dice.randfn(0.0, 0.02))
				if them >= 0.0 and (me < 0.0 or gap < 0.0):
					theirs += 1
				else:
					mine += 1
			d.night = {"kind": "heads_up", "venue": WorldData.legal_venue("harlan").id, "opponent": id}
			RivalMemory.after_night(d, mine == 2)
			d.night = {}
			d.day += 1
			if s >= 150:
				won += int(mine == 2)
				late += 1
		gut.p("%s: %.0f %% of the last 150 series, catch-up %.3f s, win share %.2f" % [kind[0], 100.0 * won / late, RivalMemory.assist_s(d), float(d.adapt.win)])
		if kind[4]:
			assert_between(won / float(late), 0.5, 0.7, kind[0])
		elif float(kind[3]) > 0.0:
			assert_lt(won / float(late), 0.5, "%s: the help is capped, the garage still decides" % kind[0])
			assert_lte(RivalMemory.assist_s(d), RivalMemory.ASSIST_MAX)
		else:
			assert_eq(RivalMemory.assist_s(d), 0.0, "%s: no help for who wins anyway" % kind[0])


# --- the save -----------------------------------------------------------------------------------

func test_the_save_round_trips():
	for i in 3:
		_night("rookie", true)
	_night("sharp", false)
	for i in 7:
		RivalMemory.note_start(c, 0.2)
	RivalMemory.note_series(c, false)
	var back := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(JSON.stringify(back.rivals), JSON.stringify(c.rivals))
	assert_eq(JSON.stringify(back.adapt), JSON.stringify(c.adapt))
	assert_almost_eq(RivalMemory.assist_s(back), RivalMemory.assist_s(c), 1e-9)


func test_old_and_broken_saves_load():
	var d := c.to_dict()
	d.erase("rivals")
	d.erase("adapt")
	var old := Career.from_dict(d)
	assert_true(old.rivals.is_empty(), "a 0.20 save: nobody remembers anything yet")
	assert_true(old.adapt.is_empty())
	assert_eq(RivalMemory.your_reaction(old), RivalMemory.RT_DEFAULT)
	for bad in ["x", 3, [1], null]:
		d["rivals"] = bad
		d["adapt"] = bad
		assert_not_null(Career.from_dict(d), str(bad))
	d["rivals"] = {"rookie": {"won": -4, "lost": "a", "streak": NAN, "dyno": 99, "practice": 5.0, "day": -3, "told_dyno": 50, "told_practice": INF},
		"nobody": {"dyno": 1}, "sharp": "x", "7": {}}
	d["adapt"] = {"rt": 9.0, "n": -1, "win": 3.0, "bias": -1.0}
	var back := Career.from_dict(d)
	assert_eq(back.rivals.keys(), ["rookie"])
	var m: Dictionary = back.rivals.rookie
	assert_eq([m.won, m.lost, m.streak, m.dyno, m.day, m.told_dyno], [0, 0, 0, RivalMemory.DYNO_MAX, 0, RivalMemory.DYNO_MAX])
	assert_eq(m.practice, RivalMemory.PRACTICE_MAX)
	assert_eq(m.told_practice, 0.0)
	assert_eq(back.adapt, {"rt": 0.4, "n": 0, "win": 1.0, "bias": RivalMemory.BIAS_MIN})


func test_settings_keep_the_switch():
	Settings.rival_help = false
	Settings.save("user://test_rival_settings.json")
	Settings.rival_help = true
	Settings.load_from("user://test_rival_settings.json")
	assert_false(Settings.rival_help)
	Settings.load_from("user://no_such_settings.json")
	assert_true(Settings.rival_help, "on by default")


func test_the_new_reactions_leave_every_rival_on_their_time():
	var pace: Dictionary = (load("res://tools/gen_drivers.gd") as Script).get_script_constant_map().PACE
	var worst := 0.0
	for rid in pace:
		var list := AiProfile.for_region(rid)
		for i in list.size():
			var et := AiDriver.typical_et(list[i], list[i].build().to_spec())
			worst = maxf(worst, absf(et - float(pace[rid][i])))
			assert_almost_eq(et, float(pace[rid][i]), 0.02, list[i].id)
	gut.p("furthest from their time: %.3f s" % worst)


func test_the_switch_is_in_the_settings_and_the_page_still_fits():
	var was := FileAccess.get_file_as_string(Settings.PATH) if FileAccess.file_exists(Settings.PATH) else ""
	for lang in ["en", "pt_PT"]:
		Settings.language = lang
		Lang.apply()
		Session.career = c
		var s := SettingsScreen.new()
		add_child_autofree(s)
		s.show_page("races")
		await wait_process_frames(3)
		var box: CheckBox = s.boxes["Rivals ease off when I struggle"]
		assert_true(box.button_pressed)
		var done: Button = s.boxes.Done
		assert_lte(done.global_position.y + done.size.y, 244.0, "%s: the Done button stays on the plate" % lang)
		box.button_pressed = false
		await wait_process_frames(2)
		assert_false(Settings.rival_help)
		Settings.rival_help = true
		Settings.load_from()
		assert_false(Settings.rival_help, "it is kept")
		Settings.rival_help = true
		Settings.save()
	Settings.language = "en"
	Lang.apply()
	if was == "":
		DirAccess.remove_absolute(Settings.PATH)
	else:
		SafeFile.write(Settings.PATH, was)
