extends GutTest
## Someone pressing random buttons through a whole career: no script errors, and after every press money, cars,
## parts and the save still make sense. Races are decided by dice instead of being driven.

## More and other careers: set MONKEY_CLICKS and MONKEY_SEEDS (e.g. 600 and 10-29) before running the tests.
const CLICKS := 120
## Buttons that leave the career or touch the network.
const SKIP: PackedStringArray = ["MENU", "Connect", "Host here", "Disconnect", "Create room", "Leave", "Start", "FRIENDS"]

var rng := RandomNumberGenerator.new()
var g: Node
var to_race := false
var summary := ""
var trail: Array[String] = []


func before_each():
	DayEvents.enabled = true
	Career.any_hour = false  # by the real rules: midnight, and places one by one
	WorldState.all_open = false
	RaceSurprise.chance = 0.2


func after_each():
	DayEvents.enabled = false
	Career.any_hour = true
	WorldState.all_open = true
	Session.underground = false
	RaceSurprise.chance = 0.0
	Net.disconnect_from_server()
	Session.career = null
	Session.event = null
	Session.driver_id = ""
	Session.venue_id = ""
	Session.ghost = {}
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _open() -> void:
	if g != null:
		g.queue_free()
	g = load("res://src/garage/garage.tscn").instantiate()
	g.scene_changer = func(p): to_race = p.ends_with("race.tscn")
	add_child(g)


func _visible_controls() -> Array:
	var out := []
	for c in g.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or c.is_queued_for_deletion():
			continue
		if c is OptionButton and c.item_count > 0 and not c.disabled:
			out.append(c)
		elif c is SpinBox:
			out.append(c)
		elif c is BaseButton and not c is OptionButton and not c.disabled and not ("text" in c and SKIP.has(c.text)):
			out.append(c)
	return out


func _press(c: Control) -> void:
	trail.append("%s '%s'" % [c.get_class(), c.text if "text" in c else ""])
	if c is OptionButton:
		var i := rng.randi_range(0, c.item_count - 1)
		c.select(i)
		c.item_selected.emit(i)
	elif c is SpinBox:
		c.value = rng.randf_range(c.min_value, c.max_value)
	elif c is BaseButton and c.toggle_mode:
		c.button_pressed = not c.button_pressed
	else:
		c.pressed.emit()


## What keeps a career going: another tab, another race, or the next day.
func _move_on() -> void:
	var what: String = ["tab", "tab", "rest", "rest", "street", "bracket", "qualify", "main", "raid", "venue", "night", "night", "place", "place", "special", "special", "friendly"][rng.randi_range(0, 16)]
	trail.append("> " + what)
	match what:
		"tab":
			g.select_tab(g.TABS[rng.randi_range(0, g.TABS.size() - 1)])
		"rest":
			g.rest()
		"street":
			var ids: Array = g._opponent_ids()
			if not ids.is_empty():
				g.set_stake(g.STAKES[rng.randi_range(0, g.STAKES.size() - 1)])
				g.start_heads_up(ids[rng.randi_range(0, ids.size() - 1)])
		"bracket":
			g.start_bracket()
		"qualify":
			g.start_qualifying()
		"main":
			g.start_main_event()
		"raid":
			if rng.randf() < 0.5:
				g.raid_run()
			else:
				g.raid_pay_fine()
		"night":
			g.wait_until(Career.PHASES[rng.randi_range(1, 3)])
		"place":
			g.go_to(Places.ALL.keys()[rng.randi_range(0, Places.ALL.size() - 1)])
		"special":
			g.wait_until("night")
			g.go_to("under")
			g.start_special()
		"friendly":
			var ids: Array = g.meet_ids()
			if not ids.is_empty():
				g.challenge(ids[rng.randi_range(0, ids.size() - 1)])
		"venue":
			var v: Array = g.venue_ids()
			g.select_venue(v[rng.randi_range(0, v.size() - 1)])


## The race night as the dice have it: finished, or left early one time in six.
func _race() -> void:
	to_race = false
	var c := Session.career
	var ev := Session.event
	var leaves := rng.randf() < 0.17
	if ev == null:
		if not leaves:
			c.qualify_pass(rng.randf_range(9.5, 15.0))
			if c.night.get("kind") == "speed_run":
				c.night["best_mph"] = rng.randf_range(120.0, 240.0)
	else:
		while not leaves and not ev.is_done():
			var r := ev.next_race()
			if r.is_empty():
				break
			var order: Array = r.entrants.filter(func(i): return i >= 0)
			for i in range(order.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var t = order[i]
				order[i] = order[j]
				order[j] = t
			ev.report(order)
	if rng.randf() < 0.3:
		for slot in Session.build.parts:
			Session.build.wear[slot] = minf(100.0, float(Session.build.wear.get(slot, 0.0)) + 8.0)
		Session.build.add_fault(FaultCatalog.for_slot("ignition")[0].id, 100.0)
	_open()


## "" or what stopped making sense.
func _wrong() -> String:
	var c := Session.career
	if c.money < 0:
		return "money %d" % c.money
	if c.loan < 0 or c.hours_left < -0.001 or c.hours_left > Career.MAX_DAY_HOURS:
		return "loan %d, hours %.2f" % [c.loan, c.hours_left]
	if c.cars.size() + 1 > c.bays():
		return "%d cars in %d places" % [c.cars.size() + 1, c.bays()]
	if c.contracts.size() > Career.MAX_CONTRACTS or c.deals.size() > Career.MAX_DEALS or c.reputation < 0 or c.reputation > 100:
		return "team, deals or reputation"
	for slot in Part.SLOTS:
		if not Session.build.parts.has(slot) and not CarBuild.OPTIONAL_SLOTS.has(slot):
			return "no %s fitted" % slot
	return ""


## "" or what a save would lose.
func _save_wrong() -> String:
	var c := Session.career
	var d: Dictionary = JSON.parse_string(JSON.stringify(Session.build_to_dict()))
	var back := Career.from_dict(d.career)
	if back == null or CarSave.parse(d) == null:
		return "the save can't be loaded"
	if JSON.stringify(back.to_dict()) != JSON.stringify(Career.from_dict(JSON.parse_string(JSON.stringify(back.to_dict()))).to_dict()):
		return "saving twice changes the career"
	if back.money != c.money or back.cars.size() != c.cars.size() or back.inventory.size() != c.inventory.size() \
			or back.deals.size() != c.deals.size() or back.staff != c.staff or back.meet.size() != c.meet.size():
		return "the save loses something"
	return ""


func _play(seed: int, difficulty: String, clicks: int) -> int:
	rng.seed = seed
	trail.clear()
	Session.start_career(difficulty, seed)
	if seed % 2 == 0:
		Session.career.money = 60000
		Session.career.reputation = 60
		Session.career.world.found_under = true
	_open()
	for i in clicks:
		if rng.randf() < 0.2:
			_move_on()
		else:
			var list := _visible_controls()
			_press(list[rng.randi_range(0, list.size() - 1)])
		if to_race:
			_race()
		if i % 7 == 0:
			await wait_process_frames(1)
		if Session.career == null:
			break
		var why := _wrong()
		if why == "" and i % 10 == 0:
			why = _save_wrong()
		if why != "":
			fail_test("seed %d after %d clicks: %s\n  %s" % [seed, i, why, "\n  ".join(trail.slice(-6))])
			break
		if Session.career.over:
			break
	var day: int = Session.career.day if Session.career != null else 0
	var c := Session.career
	summary = "%s, rank %d, rep %d, %d cars%s" % [Career.fmt_money(c.money), c.world.rank_of_player(c.world.region), c.reputation,
		c.cars.size() + 1, ", OVER (%s)" % c.over_why if c.over else ""] if c != null else ""
	g.queue_free()
	g = null
	await wait_process_frames(2)
	return day


func test_random_careers():
	var seeds := [1, 2, 3]
	var clicks := CLICKS
	if OS.get_environment("MONKEY_CLICKS") != "":
		clicks = OS.get_environment("MONKEY_CLICKS").to_int()
		var span := OS.get_environment("MONKEY_SEEDS").split("-")
		seeds = range(span[0].to_int(), span[-1].to_int() + 1)
	for s in seeds:
		var days := await _play(s, "hardcore" if s % 5 == 0 else "normal", clicks)
		gut.p("seed %d: reached day %d  %s" % [s, days, summary])
	pass_test("played")
