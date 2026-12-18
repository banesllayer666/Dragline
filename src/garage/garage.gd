extends Control
## The garage: install parts, tune, dyno, read the last run's data log, then go racing.
## UI is built in code for the 480×270 screen; all actions go through small public methods
## (install_part_id, set_tune, select_tab, start_race) so they are testable headless.
const RACE_SCENE := "res://src/race/race.tscn"
const TITLE_SCENE := "res://src/menu/title.tscn"
## Tabs that only exist in a career.
const CAREER_TABS: PackedStringArray = ["career", "shop", "jobs", "drivers", "stats", "challenges", "travel", "offer", "market", "grudge", "roadweek", "list", "lot"]
const TABS: PackedStringArray = ["career", "car", "parts", "tune", "dyno", "service", "shop", "jobs", "drivers", "style", "log", "race", "friends", "computer", "stats", "challenges", "travel", "rival", "offer", "wait", "market", "testdrive", "grudge", "roadweek", "list", "today", "lot"]
## Diagnosis tests: kind -> [cost $, hours, label].
const SERVICE_TESTS := {"inspect": [0, 0.5, "Inspect"], "compression": [40, 1.0, "Compression test"],
	"multimeter": [20, 0.5, "Multimeter"], "scan": [60, 0.5, "Scan tool"], "dyno": [80, 1.0, "Dyno pull"]}
const STAKES: PackedStringArray = ["", "bet:100", "bet:250", "bet:500", "bet:1000", "bet:2000", "pink"]
const FORMATS := [["heads_up", "One against one"], ["bracket", "Bracket"], ["wide", "8-wide"]]
const C_POWER := Color("ffb22e")
const C_TORQUE := Color("4ad0ff")
const C_RPM := Color("ff6a6a")
const C_SPEED := Color("7aff8a")
const C_BOOST := Color("c08aff")
## Scalar tune fields: [field, label, min, max, step]. Real limits come from clamped_tune().
const SCALAR_FIELDS := [
	["afr", "Air/fuel", 10.5, 15.0, 0.1],
	["ignition_adv_deg", "Ignition adv", -6.0, 6.0, 1.0],
	["boost_psi", "Boost", 0.0, 30.0, 0.5],
	["final_drive", "Final drive", 2.5, 5.0, 0.01],
	["launch_rpm", "Launch rpm", 1000.0, 9000.0, 100.0],
	["rev_limiter_rpm", "Rev limiter", 4000.0, 9000.0, 100.0],
	["shift_light_rpm", "Shift light", 3000.0, 9000.0, 100.0],
	["tyre_pressure_psi", "Tyre pressure (0=opt)", 0.0, 40.0, 0.5],
	["ballast_kg", "Ballast kg", 0.0, 150.0, 5.0],
	["front_shock", "Front shock", 0.0, 10.0, 1.0],
	["rear_shock", "Rear shock", 0.0, 10.0, 1.0],
]
var tab := "car"
## Replaced in tests; switches scenes in the game.
var scene_changer: Callable = func(path: String): Fade.go(path)
var _panels := {}
## Screens of several pages: tab -> {"now", "buttons": {id: Button}, "boxes": {id: VBoxContainer}}.
var _pages := {}
var _top: HBoxContainer
var _career_box: VBoxContainer
var _my_box: VBoxContainer
var _part_info: Label
var _fit_button: Button
var _remove_button: Button
var _no_nos: Label
var _dyno_figures: HBoxContainer
var _service_box: VBoxContainer
## The RACE screen: what just happened, the place, tonight, and each kind of race ({"go", "what", "card"}).
var _race_notes: VBoxContainer
var _raid_text: Label
var _fine_button: Button
var _travel_button: Button
var _venue_text: Label
var _night_box: VBoxContainer
var _driver_row: HBoxContainer
var _race_rows := {}
var _next_night: Button
var _friends_notes: VBoxContainer
var _connect_button: Button
var _host_button: Button
var _leave_button: Button
var _rooms_card: VBoxContainer
var _rooms_list: VBoxContainer
## Where you are (Places.ALL), what is drawn there, and the window over it.
var place := Places.START
var place_view: PlaceView
## Your car at home stands close to you.
const GARAGE_SCALE := 2.0

## The thing to stand on first at a meet: whoever is next above you.
var _meet_first := -1
var window_open := false
## What to tell over the place until you go on: {"text", "good"}.
var news: Array[Dictionary] = []
var _window: Control
var _plate: Panel
var _notices: VBoxContainer
## Windows of one page: name -> its column.
var _boxes := {}
var _back_to := ""
## The page a place opened (its window shows only that one).
var _page_only := ""
var _venue_signs: Array[Button] = []
## Just got to another place: the first thing there gets the focus. And whether the news was on screen already.
var _arriving := false
var _told := false
## The driver whose card is open, and the car for sale that is.
var rival_id := ""
var _offer_index := -1
var _shop_message := ""
static var _hp_cache := {}
var _cars_box: Control
var _car_stage: CarStage
## Sandbox: the condition cars are picked in, "new", "used" or "worn".
var sandbox_condition := "new"
## The dealer's car last looked at, kept while the list is rebuilt.
var _dealer_model := ""
## This morning's event on screen, or null.
var event_card: EventCard = null
## The money the header last showed, to see it change.
var _money_shown := -1
## Why the last car swap, sale or purchase was refused ("" = it worked).
var cars_message := ""
var _stake_pick: OptionButton
var _odds_label: Label
var _venue_pic: TextureRect
var _rival_face: TextureRect
var _rival_car: TextureRect
var _rival_text: Label
## Tonight's stake on the street: "", "bet:<dollars>" or "pink".
var stake_pick := ""
var _slot_select: ItemList
var _part_list: ItemList
var _line_select: OptionButton
var _line_hint: Label
## Line new parts are bought (career SHOP) or fitted (sandbox PARTS) in.
var shop_line := PartLine.STANDARD
## Part last picked in the SHOP, kept while the list is rebuilt.
var _shop_part := ""
var _reason: Label
var _installed: Label
var _tune_box: VBoxContainer
var _advanced: AdvancedPage
var _notebook: NotebookPage
var grudge_page: GrudgePage
var _road: RoadWeekPage
var _today: TodayPage
var the_list: ListPage
var _land: LandPage
var _spins := {}
var _dyno_graph: GraphView
var _dyno_peaks: Label
var _nos_check: CheckBox
var _log_graph: GraphView
var _log_label: Label
var _last_dyno := {}
var _refreshing := false
var _opponent: OptionButton
## Friends tab widgets; join_buttons: room id -> Button.
var join_buttons := {}
var _addr_edit: LineEdit
var _name_edit: LineEdit
var _key_edit: LineEdit
var _friends_label: Label
var _rooms_box: HFlowContainer
var _ladder_box: VBoxContainer
var _friend_stake_pick: OptionButton
## A ghost was asked for: the race starts when it arrives.
var _ghost_wanted := false
var _give_up_asked := false
var _format_select: OptionButton
var _size_spin: SpinBox
var _friends_sig := ""
var _service_result: Label
var _test_buttons := {}
## Last message from the RACE tab (e.g. rained out).
var race_message := ""
var _shop_box: Control
var _jobs_box: VBoxContainer
var _jobs_result := ""
var _venue_pick: OptionButton
var _travel_pick: OptionButton
var _raid_row: HBoxContainer
var _dial_spin: SpinBox
var _drivers_box: Control
var _driver_pick: OptionButton
var _style_box: Control
var _style_stand: Turntable
const STYLE_TOP := 114.0
var _style_driver: DriverView
## Last STYLE tab answer ("" = done); shown on the tab.
var style_message := ""


# --- public API ---------------------------------------------------------------

func _fade_in(panel: Control) -> void:
	panel.modulate.a = 0.25
	create_tween().tween_property(panel, "modulate:a", 1.0, 0.16)


## This morning's event waits on a card until it is answered.
func _show_event() -> void:
	var c := Session.career
	if c == null or c.event.is_empty() or event_card != null or not is_inside_tree():
		return
	var no := []
	for i in DayEvents.ALL[c.event.id].choices.size():
		no.append(DayEvents.refusal(c, c.event, i))
	event_card = EventCard.new(c.event, no)
	event_card.answered.connect(answer_event)
	event_card.closed.connect(func(): event_card = null; _shut_behind(); _focus_after_card.call_deferred())
	add_child(event_card)
	_shut_behind()


## Only the front layer can be pointed at or stepped through: the card, else the window, else the place.
func _shut_behind() -> void:
	var card := event_card != null
	for layer in [[place_view, card or window_open], [_window, card], [_top, card]]:
		layer[0].focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if layer[1] else Control.FOCUS_BEHAVIOR_INHERITED


func _focus_after_card() -> void:
	if window_open:
		_focus_window()
	else:
		place_view.focus_first()


## Answers this morning's event; the card then tells how it went.
func answer_event(choice: int) -> String:
	var c := Session.career
	if c == null or c.event.is_empty():
		return ""
	var id: String = c.event.id
	var said := DayEvents.answer(c, choice, Session.build)
	FlightLog.mark("event %s: answer %d" % [id, choice])
	if c.event.is_empty() and event_card != null:
		event_card.show_result(said)
	Session.save_build()
	if Net.state == Net.State.ONLINE:
		Net.send_car()
	_refresh()
	return said


## Solo test pass (no opponents). In a career it's a paid test-and-tune night at the strip.
func start_race(ghost := {}) -> String:
	var v := current_venue()
	if Session.career != null and not v.legal:
		return _race_refused("Test nights run at the strip")
	if (Session.career != null and _rained_out()) or not _career_entry("test", v):
		return race_message
	Session.test_passes = 0
	_go_race(null, ghost)
	return ""


## Why these two can't race for that, or "".
func _stake_no(stake: Dictionary, p: AiProfile, v: Venue) -> String:
	if stake.is_empty():
		return ""
	if not Net.my_room().is_empty():
		return "Leave the friends room before racing for stakes"
	return Session.career.stake_refusal(stake, v.id, p, Session.build, odds_against(p) if stake.type == "pink" else -1.0)


## Heads-up: at a career strip it's a call-out up the ladder; on the street a grudge race.
func start_heads_up(profile_id: String) -> String:
	var p := AiProfile.get_profile(profile_id)
	if p == null:
		return _race_refused("Unknown driver")
	var last := _last_car_question(p)
	if last != "":
		return _race_refused(last)
	if Session.career != null and not Session.career.contract(p.id).is_empty():
		return _race_refused("%s drives for you" % p.display_name)
	var v := current_venue()
	if Session.career != null and v.legal and v.region != "finals" \
			and not Session.career.world.targets_at(v.id, Session.career.team_ids()).has(p.id):
		return _race_refused("Call out a driver one or two places above you")
	if Session.career != null and not v.legal and not Session.career.world.present_at(v.id).has(p.id):
		return _race_refused("%s isn't at %s" % [p.display_name, v.display_name])
	var stake := _stake_against(p) if Session.career != null else {}
	var no := _stake_no(stake, p, v)
	if no != "":
		return _race_refused(no)
	if (v.legal and _rained_out()) or not _career_entry("heads_up", v, p.id, stake):
		return race_message
	# A call-out at a career strip is a best-of-3 series (the night's three runs).
	var callout := Session.career != null and v.legal and v.region != "finals"
	var ev := RaceEvent.best_of_3(_you(), _rival(p), _seed()) if callout \
		else RaceEvent.heads_up(_you(), _rival(p), _seed())
	ev.lanes.called = 1 if v.legal else -1  # you called them out: they choose first. On the street a coin does
	_go_race(_at_venue(ev, v))
	return ""


## You + 7 AI drivers in an elimination bracket (a career's strip: the region's drivers).
func start_bracket() -> String:
	var v := current_venue()
	if Session.career != null and not v.legal:
		return _race_refused("Brackets run at the strip")
	if _rained_out() or not _career_entry("bracket", v):
		return race_message
	var cls := ClassNights.tonight(Session.career, v)
	var field := _field() if cls == "" else ClassNights.field(Session.career, cls, v.region, _you(), _rival)
	_go_race(_at_venue(RaceEvent.bracket(field, _seed()), v))
	return ""


## Friday at the region's strip: three timed passes for a place in the main event.
func start_qualifying() -> String:
	if Session.career == null:
		return _race_refused("Career only")
	var v := current_venue()
	var no := Session.career.qualifying_refusal(v.id)
	if no != "":
		return _race_refused(no)
	if _rained_out() or not _career_entry("qualifying", v):
		return race_message
	Session.test_passes = 0
	_go_race(null)
	return ""


## The meet's bracket, seeded by qualifying, on the first dry night after it.
func start_main_event() -> String:
	if Session.career == null:
		return _race_refused("Career only")
	var v := current_venue()
	var no := Session.career.main_event_refusal(v.id)
	if no != "":
		return _race_refused(no)
	if _rained_out():
		return race_message
	var field: Array = []
	for id in Session.career.meet.order:
		if not Session.career.contract(id).is_empty():
			continue  # signed for you since: not a rival any more
		field.append(_you() if id == "player" else _rival(AiProfile.get_profile(id)))
	if not _career_entry("main_event", v):
		return race_message
	var ev := _at_venue(RaceEvent.bracket(field, _seed()), v)
	ev.lanes.seeded = true
	_go_race(ev)
	return ""


## You + 7 AI drivers, all eight lanes at once (street).
func start_wide() -> String:
	var v := current_venue()
	if Session.career != null and v.legal:
		return _race_refused("8-wide is a street race")
	if not _career_entry("wide", v):
		return race_message
	var ev := _at_venue(RaceEvent.wide(_field(), _seed()), v, true)
	_go_race(ev)
	return ""


## The venue's distance and tonight's conditions (street spots aren't prepped).
func _at_venue(ev: RaceEvent, v: Venue, street := false) -> RaceEvent:
	ev.finish_m = v.finish_m
	ev.conditions = Session.night_at(v) if not street or v.roofed else Session.tonight().street()
	if v.flag_start:
		ev.tree_type = ChristmasTree.TreeType.FLAG
	ev.mishaps = Mishap.share()
	ev.on_road = street or not v.legal
	ev.animals = not v.roofed
	_surprise(ev)
	return ev


## Tonight may bring a surprise. A career rolls it from the day, so leaving and coming back can't change it.
func _surprise(ev: RaceEvent) -> void:
	var dice := RandomNumberGenerator.new()
	if Session.career != null:
		dice = Session.career.own_dice("race night")
	else:
		dice.randomize()
	RaceSurprise.roll(ev, Session.career, dice)


func _race_refused(why: String) -> String:
	race_message = why
	_refresh()
	return why


## Places you can race at now: the ones open to you in a career's region (or under its town); the sandbox has them all.
func venue_ids() -> Array:
	var list: Array[Venue] = []
	if Session.career != null:
		list = WorldData.venues_in(here()).filter(func(v): return Session.career.world.is_open(v.id))
	else:
		for r in WorldData.regions():
			list.append_array(WorldData.venues_in(r.id))
	return list.map(func(v): return v.id)


## The region you are in, or the one under it.
func here() -> String:
	return WorldState.HIDDEN if Session.underground else Session.career.world.region


func current_venue() -> Venue:
	var ids := venue_ids()
	if not ids.has(Session.venue_id) and not ids.is_empty():
		Session.venue_id = ids[0]
	return WorldData.venue(Session.venue_id)


func select_venue(id: String) -> String:
	if not venue_ids().has(id):
		var why := Session.career.world.closed_text(id) if Session.career != null else ""
		return _race_refused(why if why != "" else "That venue isn't in this region")
	Session.venue_id = id
	race_message = ""
	_refresh()
	return ""


## `ghost`: a recorded pass to race on a solo run.
func _go_race(ev: RaceEvent, ghost := {}) -> void:
	FlightLog.mark("race %s in a %s" % [ev.format if ev != null else "solo", Session.build.model.id])
	Session.ghost = ghost
	Session.test_drive_m = 0.0
	if ev != null:
		ev.driver_id = _sent_driver()
	Session.event = ev
	Session.save_build()
	scene_changer.call(RACE_SCENE)


## Out to the airfield road and back, over a quarter, a half or a whole mile. Costs half an hour and what a run wears.
func test_drive(m: float) -> String:
	var c := Session.career
	var no := ""
	if c != null:
		if c.over:
			no = "Career over"
		elif not c.night.is_empty():
			no = "Finish tonight's races first"
		elif c.impounded():
			no = "Your car is impounded until the end of day %d" % c.world.impound_until
		elif c.carry_hours > 0.0 and Session.build.apart:
			no = "Your car is still in pieces: %.1f h of work to go, ready on day %d" % [c.carry_hours, c.ready_day()]
		elif not c.friend_stake.is_empty():
			no = "Your car is at stake against %s" % c.friend_stake.against
		elif c.on_road():
			no = "You are away on Road Week"
	if no == "":
		no = Mishap.refusal(Session.build)
	if no == "" and not Net.my_room().is_empty():
		no = "Leave the friends room first"
	if no != "":
		_test_said = no
		_refresh()
		return no
	_test_said = ""
	if c != null:
		c.trip(TestGround.TRIP_MIN)
	FlightLog.mark("test drive %d m in a %s" % [roundi(m), Session.build.model.id])
	Session.ghost = {}
	Session.event = null
	Session.driver_back = Session.driver_id  # for tonight: you drive this one yourself
	Session.driver_id = ""
	Session.test_passes = 0
	Session.save_build()
	Session.test_drive_m = m
	scene_changer.call(RACE_SCENE)
	return ""


func choose_test_ghost(how: String) -> void:
	Session.test_against = how
	if how == NextGhost.NEXT:
		NextGhost.ask_ladder(Ghost.car_class(Session.tonight().apply(Session.build.to_spec())), float(Session.test_best(Timeslip.QUARTER_M).get("et", 0.0)))
	_refresh()


## The car of the day goes to the line; yours waits here (Session.begin_today).
func start_today() -> void:
	_today.said = Session.begin_today("res://src/garage/garage.tscn")
	if _today.said != "":
		_refresh()
		return
	FlightLog.mark("today's run, day %d" % Session.today_day())
	scene_changer.call(RACE_SCENE)


var _test_said := ""
var _test_box: VBoxContainer


func _build_test_panel() -> void:
	_test_box = _page(_panel("testdrive"), Rect2(0, 0, AREA.size.x, AREA.size.y))


func _refresh_test_drive() -> void:
	Kit.clear(_test_box)
	_test_box.add_child(Kit.heading("Test drive: " + TestGround.NAME.to_lower()))
	Kit.note(_test_box, _test_said)
	_test_box.add_child(Kit.wrapped("An empty road, a starting light and nobody looking. Nothing to win and nothing to lose: try a new part, a setting or a longer distance. As many runs as you like.", PixelSkin.C_TEXT))
	var row := Kit.row(_test_box, 6)
	for d in TestGround.DISTANCES:
		var card := Kit.card(row, Units.distance(d), 4)
		card.custom_minimum_size.x = 112
		var best := Session.test_best(d)
		card.add_child(Kit.wrapped("Best so far: %.2f s, %.0f km/h" % [best.et, Units.kmh(best.mph)] if not best.is_empty() else "Not tried yet with this car", PixelSkin.C_DIM))
		Kit.button(card, "Drive it", test_drive.bind(d), d == Timeslip.QUARTER_M)
	var who := Kit.row(_test_box, 6)
	who.add_child(Kit.dim("Race against"))
	who.add_child(TodayPage.choice(Session.test_against, choose_test_ghost))
	who.add_child(Kit.wrapped({NextGhost.NOBODY: "You are alone on the road.", NextGhost.BEST: "Your best run over that distance drives beside you, once there is one.",
		NextGhost.NEXT: "The ghost just quicker than your best drives beside you. Beat it and the next one comes."}[Session.test_against], PixelSkin.C_DIM))
	if Session.career != null:
		_test_box.add_child(Kit.wrapped("There and back takes half an hour of your day, every run after the first ten minutes more. Runs wear the car as races do.", PixelSkin.C_DIM))
	_test_box.add_child(Kit.wrapped("Grip is as on a strip. The weather is tonight's: %s" % Session.tonight().summary(), PixelSkin.C_DIM))


## Your car in an event, under your name or the contracted driver's you send.
func _you() -> Dictionary:
	var d := _sent_driver()
	return RaceEvent.human_entrant(AiProfile.get_profile(d).display_name if d != "" else Session.driver_look.nickname, Session.build)


## The contracted driver picked to race tonight ("" = you), if still on the team.
func _sent_driver() -> String:
	var c := Session.career
	if c == null or Session.driver_id == "" or c.contract(Session.driver_id).is_empty():
		return ""
	return Session.driver_id


func set_driver(id: String) -> String:
	if id == "":
		Session.driver_id = ""
		return ""
	var p := AiProfile.get_profile(id)
	if Session.career == null or p == null or Session.career.contract(id).is_empty():
		return _race_refused("%s isn't on your team" % (p.display_name if p != null else id))
	Session.driver_id = id
	_refresh()
	return ""


## Strongest drivers first: the top seeds, so you (seed 1) open against the weakest.
## A career races its region's drivers (the finals: the best of every region).
## The driver as they turn up tonight: with their own car (and what they did since you last met), or in New Game+ with one matched to yours.
func _rival(p: AiProfile) -> Dictionary:
	var v := current_venue()
	if not Legend.on() or v == null:
		return RivalMemory.entrant(Session.career, RaceEvent.ai_entrant(p), v, _sent_driver() == "")  # what they remember of you, and the catch-up when you drive
	return Legend.entrant(p, v.region, Session.career.round_no, Session.build, _night_at(v), v.finish_m)


## Tonight's weather as it is at a venue.
func _night_at(v: Venue) -> Conditions:
	return Session.night_at(v)


func _field() -> Array:
	var field := [_you()]
	var drivers: Array[AiProfile] = AiProfile.all()
	if Session.career != null:
		var region := here()
		drivers = AiProfile.finals_field() if region == "finals" else AiProfile.for_region(region)
		if region == "finals":
			drivers.reverse()
	drivers.reverse()
	if Session.underground:  # five of them, and the quickest of the region to make it eight
		var guests := AiProfile.finals_field() if Session.career.world.region == "finals" else AiProfile.for_region(Session.career.world.region)
		guests.reverse()
		drivers.append_array(guests)
	for p in drivers:
		if field.size() < RaceEvent.MAX_ENTRANTS and (Session.career == null or Session.career.contract(p.id).is_empty()):
			field.append(_rival(p))
	return field


func _seed() -> int:
	return int(Time.get_ticks_usec() % 1000000)


## Fits a part by its id: in a career the least worn one you own, in the sandbox a free one in the picked line.
func install_part_id(id: String) -> String:
	var reason := _career_fit(PartCatalog.get_part(id)) if Session.career != null \
		else Session.build.install(PartCatalog.get_part(id), shop_line)
	_after_change(reason)
	return reason


## Career: fits the part at `index` in storage (you may own several versions of one part).
func fit_item(index: int) -> String:
	var reason := "Career only"
	if Session.career != null:
		reason = _fit_stored(index)
	_after_change(reason)
	return reason


func remove_slot(slot: String) -> String:
	var reason := _career_remove(slot) if Session.career != null else Session.build.remove(slot)
	_after_change(reason)
	return reason


## field is a Tune field, or "gear_N", "nos_jet_N", "nos_from_N", "boost_gear_N", "timing_gear_N" (N from 1).
func set_tune(field: String, value) -> void:
	var t: Tune = Session.build.tune
	if field.begins_with("gear_"):
		var r := Session.build.clamped_tune().gear_ratios
		var i := int(field.trim_prefix("gear_")) - 1
		if i >= 0 and i < r.size():
			r[i] = float(value)
		t.gear_ratios = r
	elif field.begins_with("nos_jet_") or field.begins_with("nos_from_"):
		var c := Session.build.clamped_tune()
		var i := int(field.get_slice("_", 2)) - 1
		if field.begins_with("nos_jet_") and i >= 0 and i < c.nos_jets_hp.size():
			c.nos_jets_hp[i] = float(value)
		elif i >= 0 and i < c.nos_stage_from_gear.size():
			c.nos_stage_from_gear[i] = int(value)
		t.nos_jets_hp = c.nos_jets_hp
		t.nos_stage_from_gear = c.nos_stage_from_gear
	elif field.begins_with("boost_gear_") or field.begins_with("timing_gear_"):
		var list := "boost_by_gear" if field.begins_with("boost") else "timing_by_gear"
		var all: PackedFloat32Array = Session.build.clamped_tune().get(list)
		var i := int(field.get_slice("_", 2)) - 1
		if i >= 0 and i < all.size():
			all[i] = float(value)
		t.set(list, all)
	elif t.get(field) is int:
		t.set(field, int(value))
	else:
		t.set(field, float(value))
	Session.build.apply_clamp()
	_after_change("")


func summary_lines() -> Array[String]:
	var b := Session.build
	var s := b.to_spec()
	var d := Dyno.run(s)
	var adder: Part = b.parts.get("power_adder")
	var nos_total := s.nos_hp
	return [
		b.model.display_name,
		"Power   %d hp @ %d rpm" % [roundi(d.peak_hp), int(d.peak_hp_rpm)],
		"Torque  %d Nm @ %d rpm" % [roundi(d.peak_torque_nm), int(d.peak_torque_rpm)],
		"Weight  %d kg  (%d%% rear)" % [roundi(s.mass_kg), roundi(s.rear_weight_fraction * 100.0)],
		"Tyres   %s  grip %.2f" % [_fitted_name("tyres"), s.tyre_grip],
		"Adder   %s" % ("none" if adder == null else "%s  %.2f bar" % [_fitted_name("power_adder"), Units.bar(b.tune.boost_psi)]),
		"NOS     %s" % ("none" if not b.parts.has("nos") else "%d hp total" % roundi(nos_total)),
		"Gearbox %s  FD %.2f" % [_fitted_name("gearbox"), s.final_drive],
		"Limiter %d  launch %d  shift %d" % [int(s.rev_limiter_rpm), int(s.launch_rpm), int(s.shift_light_rpm)],
		"Age     %s%s" % [CarAge.summary(b), "; warranty to day %d" % b.warranty_day if Session.career != null and b.warranty_day >= Session.career.day else ""],
	] + ([] if Session.load_warning == "" else ["! %s" % Session.load_warning])


func dyno_result() -> Dictionary:
	_last_dyno = Dyno.run(Session.build.to_spec(), _nos_check != null and _nos_check.button_pressed)
	return _last_dyno


func reason_text() -> String:
	return _reason.text


func spin_value(field: String) -> float:
	return _spins[field].value if _spins.has(field) else NAN


func dyno_graph() -> GraphView:
	return _dyno_graph


func log_graph() -> GraphView:
	return _log_graph


func log_message() -> String:
	return _log_label.text


# --- panels -------------------------------------------------------------------

## A list of the part lines; picking one sets shop_line.
func _line_picker(parent: Control) -> OptionButton:
	var pick := OptionButton.new()
	for id in PartLine.ORDER:
		pick.add_item(PartLine.LINES[id].name)
	pick.select(PartLine.ORDER.find(shop_line))
	pick.item_selected.connect(func(i): set_shop_line(PartLine.ORDER[i]))
	parent.add_child(pick)
	return pick


func set_shop_line(id: String) -> void:
	if PartLine.valid(id):
		shop_line = id
	_refresh()


# --- refresh ------------------------------------------------------------------

func _install_selected() -> void:
	var sel := _part_list.get_selected_items()
	if sel.is_empty():
		_reason.text = "Pick a part first"
		return
	var row: Dictionary = _part_list.get_item_metadata(sel[0])
	if row.inv >= 0:
		fit_item(row.inv)
	else:
		install_part_id(row.id)


func _after_change(reason: String) -> void:
	_reason.text = reason
	if reason == "":
		Session.save_build()
		if Net.state == Net.State.ONLINE:
			Net.send_car()  # friends race the car as it is now
	_refresh()


## A part in storage or for sale, with its line.
func _item_name(item: Dictionary) -> String:
	return PartLine.part_name(PartCatalog.get_part(item.part), item.get("line"))


## The part fitted in `slot`, with its line.
func _fitted_name(slot: String) -> String:
	return PartLine.part_name(Session.build.parts[slot], Session.build.line_of(slot))


func _refresh_log() -> void:
	var log: DataLog = Session.last_log
	if log == null or log.size() < 2:
		_log_graph.set_series([] as Array[Dictionary])
		_log_label.text = "No run yet - go race!"
		return
	var spin := 0
	var lift := 0
	for i in log.size():
		spin += 1 if log.wheelspin[i] else 0
		lift += 1 if log.wheelie[i] else 0
	_log_label.text = "AFR %.1f.   Wheelspin for %.2f s, wheelie for %.2f s." % [
		log.afr[0], spin / DataLog.SAMPLE_HZ, lift / DataLog.SAMPLE_HZ]
	if not log.events.is_empty():  # what went wrong matters more
		_log_label.text = ".   ".join(log.events.slice(-3).map(func(e): return Lang.t(e.text))) + "."
	var series: Array[Dictionary] = [
		{"x": log.t_s, "y": log.rpm, "color": C_RPM, "label": "rpm"},
		{"x": log.t_s, "y": _times(log.speed_mph, Units.KMH_PER_MPH), "color": C_SPEED, "label": "km/h"},
	]
	var max_boost := 0.0
	for v in log.boost_psi:
		max_boost = maxf(max_boost, v)
	if max_boost > 0.0:
		series.append({"x": log.t_s, "y": _times(log.boost_psi, Units.BAR_PER_PSI), "color": C_BOOST, "label": "bar"})
	var markers := PackedFloat32Array()
	for i in range(1, log.size()):
		if log.gear[i] != log.gear[i - 1]:
			markers.append(log.t_s[i])
	var bands: Array[Dictionary] = []
	for i in log.size() - 1:
		if log.wheelspin[i]:
			bands.append({"x0": log.t_s[i], "x1": log.t_s[i + 1], "color": Color(1, 0.6, 0.1, 0.25)})
		if log.nos[i]:
			bands.append({"x0": log.t_s[i], "x1": log.t_s[i + 1], "color": Color(0.3, 0.6, 1, 0.2)})
		if log.wheelie[i]:
			bands.append({"x0": log.t_s[i], "x1": log.t_s[i + 1], "color": Color(0.3, 1, 0.4, 0.2)})
	_log_graph.set_series(series, markers, bands)


# --- friends (online) ---------------------------------------------------------

func friends_connect(address: String, name: String, key: String) -> void:
	Net.connect_to_server(address, name, key)
	_refresh()


## Hosts a server in this game and joins it.
func friends_host(port: int, name: String, key: String) -> void:
	if key.strip_edges().length() < 6:  # the port is open to whoever can reach this PC
		Net.last_error = "Make up a group key of at least 6 letters first, and tell only your friends"
	else:
		Net.host(port, name, key)
	_refresh()


func friends_disconnect() -> void:
	Net.disconnect_from_server()
	_refresh()


## `stake` (heads-up only): "", "bet:<dollars>" or "pink".
func create_room(format: String, room_size: int, stake := "") -> void:
	if _ruined_for_friends():
		return
	var st := _friend_stake(stake)
	if not st.is_empty():
		var no := "Stakes are for heads-up rooms" if format != "heads_up" else Session.friend_stake_refusal(st)
		if no != "":
			Net.last_error = no
			_refresh()
			return
	Net.send_car()
	Net.send({"t": "create_room", "format": format, "size": room_size, "stake": st, "breakdowns": Mishap.setting()})


## Nobody can bring a car that doesn't run.
func _ruined_for_friends() -> bool:
	var no := Mishap.refusal(Session.build)
	var c := Session.career
	if no == "" and c != null and c.impounded():
		no = "Your car is impounded until the end of day %d" % c.world.impound_until
	if no == "" and c != null and c.carry_hours > 0.0 and Session.build.apart:
		no = "Your car is still in pieces: %.1f h of work to go, ready on day %d" % [c.carry_hours, c.ready_day()]
	if no == "":
		return false
	Net.last_error = no
	_refresh()
	return true


static func _friend_stake(s: String) -> Dictionary:
	if s == "pink":
		return {"type": "pink"}
	return {"type": "bet", "amount": s.get_slice(":", 1).to_int(), "odds": 1.0} if s.begins_with("bet:") else {}


## The car the other one puts up, as the server shows it, and the one shown when you agreed.
var _seen_deal := {}


func _their_offer() -> Dictionary:
	var offers = Net.my_room().get("offers", {})
	for id in offers if offers is Dictionary else {}:
		if id != str(Net.my_id) and offers[id] is Dictionary:
			return offers[id]
	return {}


## Agrees to your room's stake with the car you drive.
func accept_stake() -> void:
	var st: Dictionary = Career.clean_stake(Net.my_room().get("stake"))
	var no := Session.friend_stake_refusal(st) if not st.is_empty() else "Nothing at stake here"
	Net.last_error = no
	if no == "":
		Net.accepted = Session.stake_ticket(st)
		_seen_deal = _their_offer()
		Net.send_car()
		Net.send({"t": "accept_stake", "car": Net.accepted.car, "seen": _seen_deal})
	else:
		_refresh()


## Only for a server that will never answer: it counts as losing, so it takes two clicks.
func give_up_stake() -> void:
	if Net.state == Net.State.ONLINE and Net._is_stake_server():
		Net.last_error = "Connected to their server: the result comes by itself"
	elif not _give_up_asked:
		_give_up_asked = true
		Net.last_error = "Giving up loses what you staked. Press again to do it."
	else:
		_give_up_asked = false
		Net.last_error = ""
		Net.stake_note = Session.give_up_friend_stake()
		_after_change("")
		return
	_refresh()


func join_room(id: int) -> void:
	if _ruined_for_friends():
		return
	Net.send_car()
	Net.send({"t": "join_room", "room": id})


## Asks the server for a run on the ladder; racing it starts when it arrives.
func ask_ghost(who: String, car_class: String) -> void:
	_ghost_wanted = true
	Net.ghost = {}
	Net.send({"t": "get_ghost", "name": who, "class": car_class})


## A solo pass against your own best run in this car's class.
func race_own_best() -> String:
	var g := Net.own_best.run_of("You", Ghost.car_class(Session.tonight().apply(Session.build.to_spec())))  # runs are kept as driven, weather included
	if g.is_empty():
		return _race_refused("No best run in this class yet - drive a solo pass first")
	return start_race(g)


func leave_room() -> void:
	Net.send({"t": "leave_room"})


func start_room() -> void:
	if _ruined_for_friends():
		return
	Net.send_car()  # race with the car as it is now
	var theirs := _their_offer()
	Net.send({"t": "start_room"} if theirs.is_empty() else {"t": "start_room", "seen": theirs})


func friends_fields() -> Dictionary:
	return {"address": _addr_edit.text, "name": _name_edit.text, "key": _key_edit.text}


func friends_lines() -> Array[String]:
	var lines: Array[String] = []
	match Net.state:
		Net.State.OFFLINE:
			lines.append("Offline")
		Net.State.CONNECTING:
			lines.append("Connecting...")
		Net.State.ONLINE:
			lines.append("Online as %s%s" % [Net.player_name(Net.my_id), "  (hosting)" if Net.is_hosting() else ""])
	if Net.last_error != "":
		lines.append("! " + Net.last_error)
	if Session.career != null and not Session.career.friend_stake.is_empty():
		var fs := Session.career.friend_stake
		lines.append("At stake against %s: %s - connect to their server to settle it" % [fs.against, _deal_name(fs)])
	if Net.stake_note != "":
		lines.append(Net.stake_note)
	if Net.state != Net.State.ONLINE:
		return lines
	var names: Array[String] = []
	for p in Net.players:
		names.append(str(p.name))
	lines.append("Players: " + ", ".join(names))
	var mine := Net.my_room()
	if Net.rooms.is_empty():
		lines.append("No rooms yet - create one")
	for r in Net.rooms:
		var yours: bool = not mine.is_empty() and int(r.id) == int(mine.id)
		lines.append(("> Your room " if yours else "  Room ") + _room_text(r))
	return lines


func _room_text(r: Dictionary) -> String:
	var fmt := str(r.format)
	for f in FORMATS:
		if f[0] == r.format:
			fmt = f[1]
	var members: Array[String] = []
	for m in r.members:
		members.append(Net.player_name(int(m)))
	var deal = r.get("stake", {})
	var staked := ""
	if deal is Dictionary and not deal.is_empty():
		staked = "  FOR " + _deal_name(deal)
		var offers = r.get("offers", {})
		for m in offers if offers is Dictionary else {}:
			var o: Dictionary = offers[m]
			staked += "\n      %s brings: %s  %s  %s" % [Net.player_name(int(m)), o.get("model"), Career.fmt_money(int(o.get("value", 0))), o.get("class")]
	return "#%d  %s %d/%d (%s)%s" % [int(r.id), fmt, r.members.size(), int(r.size), ", ".join(members),
		"  racing" if r.started else ""] + staked


static func _deal_name(deal: Dictionary) -> String:
	return "pink slips" if deal.get("type") == "pink" else "a %s bet" % Career.fmt_money(int(deal.get("amount", 0)))


func _process(delta: float) -> void:
	_pad.advance(get_viewport().gui_get_focus_owner(), PadStep.way(), delta)
	if not Net.pending_race.is_empty():
		Session.event = null
		Session.save_build()
		scene_changer.call(RACE_SCENE)
		set_process(false)
		return
	if _ghost_wanted and not Net.ghost.is_empty():
		_ghost_wanted = false
		var g := Net.ghost
		Net.ghost = {}
		if start_race(g) != "":
			select_tab("race")  # says why not
		return
	if window_open and tab == "today" and not Session.is_today():
		_today.watch()
	if window_open and tab == "friends":
		var sig := "%d|%s|%s|%s" % [Net.state, Net.last_error, str(Net.players), str(Net.rooms) + str(Net.ladder) + Net.stake_note + str(Session.career.friend_stake if Session.career != null else {})]
		if sig != _friends_sig:
			_refresh()


func _edit(parent: Control, placeholder: String, text: String, width: float) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.text = text
	e.custom_minimum_size = Vector2(width, 0)
	parent.add_child(e)
	return e


static func _port_of(address: String) -> int:
	var parts := address.strip_edges().rsplit(":", true, 1)
	if parts.size() == 2 and parts[1].is_valid_int():
		return int(parts[1])
	return NetProtocol.DEFAULT_PORT


# --- service (wear, diagnosis, replacement) -----------------------------------

## Runs a diagnosis test; faults it can find become known. Returns what the test showed.
func run_test(kind: String) -> Array[String]:
	var lines: Array[String] = []
	if not SERVICE_TESTS.has(kind):
		lines.append("No such test")
		return lines
	var t: Array = SERVICE_TESTS[kind]
	if kind == "dyno" and Session.career != null and not Session.career.has_tool("dyno"):
		lines.append("Needs a dyno - the speed shop sells one")
		_set_service_result(lines)
		return lines
	var price := int(t[0])
	if Session.career != null and Session.career.on_road():  # with your own instruments, or by eye
		price = 0
		if kind != "inspect" and not RoadWeek.has_kit(Session.career, "meter"):
			lines.append("The test instruments stayed at home")
			_set_service_result(lines)
			return lines
	var why := Session.can_work(float(t[1]), price)
	if why != "":
		lines.append(why)
		_set_service_result(lines)
		return lines
	if kind == "dyno":
		var measured: float = Dyno.run(Session.build.to_spec()).peak_hp
		var expected: float = Dyno.run(Session.build.to_spec(false)).peak_hp
		var pct := roundi((measured / expected - 1.0) * 100.0) if expected > 0.0 else 0
		if pct <= -1:
			lines.append("Dyno pull: %d hp, expected %d hp (%d%%)" % [roundi(measured), roundi(expected), pct])
		else:
			lines.append("Dyno pull: %d hp (as expected)" % roundi(measured))
	else:
		for f in Session.build.faults:
			var fault := FaultCatalog.get_fault(f.id)
			if fault != null and fault.test == kind and Session.build.parts.has(fault.slot):
				f.diagnosed = true
				lines.append("Found: %s - %s" % [fault.display_name, fault.clue])
		if lines.is_empty():
			lines.append("%s: nothing found" % t[2])
	Session.charge(price, float(t[1]), t[2])
	_set_service_result(lines)
	return lines


## Fits a new part of the same kind in `slot`: wear 0, that slot's faults gone. Costs the part.
func replace_part(slot: String) -> String:
	var part: Part = Session.build.parts.get(slot)
	if part == null:
		return "Nothing fitted there"
	var line := Session.build.line_of(slot)
	var free := Session.under_warranty(slot)
	var cost := 0 if free else Career.renew_cost(part, line, Session.build.model)
	var title := PartLine.part_name(part, line)
	var hours := Session.career.fit_hours(part) if Session.career != null else maxf(0.5, Repair.labour_hours(part))
	var why := Session.can_work(hours, cost, true)
	if why != "":
		return why
	Session.build.replace_part(slot)
	Session.charge(cost, hours, "Replace " + title, true)
	if Net.state == Net.State.ONLINE:
		Net.send_car()  # friends race the repaired car
	var msg := "Replaced %s: %s, %.1f h" % [title, "free (warranty)" if free else "$%d" % cost, hours]
	msg += _carry_note()
	_set_service_result([msg] as Array[String])
	return msg


## Repairs a worn part (Repair): most of its wear goes, for a share of a new one's price and some hours. Faults stay:
## those need a new part. Long work runs into tomorrow, with the car in pieces until it is done.
func repair_part(slot: String) -> String:
	var b := Session.build
	var part: Part = b.parts.get(slot)
	if part == null:
		return "Nothing fitted there"
	if not Repair.can_repair(part):
		return "Tyres can't be repaired, only replaced"
	var wear := float(b.wear.get(slot, 0.0))
	if not Repair.worn(part, wear):
		return "Nothing to repair: it is as good as new"
	var cost := Repair.price(part, b.line_of(slot), wear, b.model)
	var hours := Repair.hours(part, wear, Session.career)
	var why := Session.can_work(hours, cost, true)
	if why != "":
		return why
	var title := PartLine.part_name(part, b.line_of(slot))
	Repair.apply(b, slot)
	return _repair_done("Repaired %s: %s, %s" % [title, Career.fmt_money(cost), _hours(hours)], cost, hours, "Repair " + title)


## Every worn part repaired in one go (tyres are bought): what it costs and takes, [money, hours, parts].
func repair_all_cost() -> Array:
	var b := Session.build
	var money := 0
	var hours := 0.0
	var slots := Repair.slots_to_repair(b)
	for slot in slots:
		var wear := float(b.wear.get(slot, 0.0))
		money += Repair.price(b.parts[slot], b.line_of(slot), wear, b.model)
		hours += Repair.hours(b.parts[slot], wear, Session.career)
	return [money, hours, slots.size()]


## Repairs every worn part at once: one long job that may take days, the car in pieces until it is done.
func repair_all() -> String:
	var b := Session.build
	var slots := Repair.slots_to_repair(b)
	if slots.is_empty():
		return "Nothing worn to repair"
	var all := repair_all_cost()
	var why := Session.can_work(float(all[1]), int(all[0]), true)
	if why != "":
		return why
	for slot in slots:
		Repair.apply(b, slot)
	return _repair_done("Repaired %d parts: %s, %s" % [slots.size(), Career.fmt_money(int(all[0])), _hours(float(all[1]))], int(all[0]), float(all[1]), "Repaired %d parts" % slots.size())


func _repair_done(said: String, cost: int, hours: float, what: String) -> String:
	Session.charge(cost, hours, what, true)
	said += _carry_note()
	if Net.state == Net.State.ONLINE:
		Net.send_car()
	_set_service_result([said] as Array[String])
	return said


## The way out when a new block or axle is too dear: used pieces from the junkyard. Who has no money still gets it going.
func patch_part(slot: String) -> String:
	var b := Session.build
	if not Mishap.patchable(b).has(slot):
		return "Nothing to patch up there"
	var cost := Mishap.patch_price(Session.career.money) if Session.career != null else 0
	var why := Session.can_work(Mishap.PATCH_HOURS, cost, true)
	if why != "":
		return why
	Mishap.patch(b, slot)
	return _repaired("Patched up the %s: $%d, %.1f h. It won't last" % [PartText.slot(slot).to_lower(), cost, Mishap.PATCH_HOURS], cost, Mishap.PATCH_HOURS, "Patched up the " + PartText.slot(slot).to_lower())


## A fouled plug only needs a brush.
func clean_plugs() -> String:
	if not Session.build.has_fault(Mishap.PLUG_FAULT):
		return "The plugs are clean"
	var cost := mini(Mishap.PLUGS_PRICE, Session.career.money) if Session.career != null else 0
	var why := Session.can_work(Mishap.PLUGS_HOURS, cost)
	if why != "":
		return why
	Mishap.clean_plugs(Session.build)
	return _repaired("Cleaned the plugs: $%d, %.1f h" % [cost, Mishap.PLUGS_HOURS], cost, Mishap.PLUGS_HOURS, "Cleaned the plugs")


func _repaired(said: String, cost: int, hours: float, what: String) -> String:
	Session.charge(cost, hours, what, true)
	said += _carry_note()
	if Net.state == Net.State.ONLINE:
		Net.send_car()
	_set_service_result([said] as Array[String])
	return said


## After work that ran past today: until when the car stays in pieces, or "". Said the same after every kind of job.
func _carry_note() -> String:
	var c := Session.career
	if c == null or c.carry_hours <= 0.0 or not Session.build.apart:
		return ""
	return ". Car in pieces until day %d: %s of work to go" % [c.ready_day(), _hours(c.carry_hours)]


## Work that won't fit in today asks first, and says until when the car will be in pieces.
func _ask_if_long(b: Button, hours: float, action: Callable) -> void:
	var c := Session.career
	if c == null or c.on_road() or hours <= c.hours_left + 1e-6 or c.hours_left <= 0.0:
		return
	Kit.ask(b, "In pieces until day %d. Press again" % c.ready_day(hours), action)


func _mend_hours() -> float:
	var c := Session.career
	return Chassis.MEND_HOURS if c == null or c.has_tool("welder") else Chassis.MEND_HOURS * Career.NO_TOOL_FACTOR


## Welds the twisted shell up again: as stiff as it was.
func mend_shell() -> String:
	var b := Session.build
	if b.shell < 1.0:
		return "The shell is straight"
	var cost := Chassis.mend_price(b)
	var hours := _mend_hours()
	var why := Session.can_work(hours, cost, true)
	if why != "":
		return why
	b.shell = 0.0
	Session.charge(cost, hours, "Weld up the body", true)
	if Net.state == Net.State.ONLINE:
		Net.send_car()
	var msg := "Welded the body up: $%d, %.1f h" % [cost, hours]
	msg += _carry_note()
	_set_service_result([msg] as Array[String])
	return msg


func service_lines() -> Array[String]:
	var lines: Array[String] = ["Wear:"]
	for slot in Part.SLOTS:
		if Session.build.parts.has(slot):
			lines.append("  %s: %s  %d%%" % [slot, _fitted_name(slot),
				roundi(float(Session.build.wear.get(slot, 0.0)))])
	var known: Array[String] = []
	for f in Session.build.faults:
		if f.diagnosed:
			var fault := FaultCatalog.get_fault(f.id)
			var part: Part = Session.build.parts.get(fault.slot)
			known.append("  %s (replace %s: %s)" % [fault.display_name, fault.slot,
				_fitted_name(fault.slot) if part != null else "not fitted"])
	lines.append("Known faults:" + ("" if not known.is_empty() else " none found"))
	lines.append_array(known)
	lines.append("Workshop so far: $%d, %.1f h" % [Session.workshop_money, Session.workshop_hours])
	return lines


# --- weather ------------------------------------------------------------------

## Rolls tonight's weather (a new night) and saves it.
func next_night(seed := -1) -> void:
	if Session.career != null:
		return  # in a career nights pass by racing or resting
	var rng := RandomNumberGenerator.new()
	rng.seed = seed if seed >= 0 else Time.get_ticks_usec()
	Session.conditions = Conditions.roll(rng)
	Lanes.roll(Session.conditions, rng)
	race_message = ""
	Session.save_build()
	_refresh()


func race_lines() -> Array[String]:
	var lines: Array[String] = []
	if race_message != "":
		lines.append("! " + race_message)  # first, so it is always on screen
	lines.append("Tonight: " + Session.tonight().summary())
	var v := current_venue()
	if v != null:
		lines.append("At %s (%s, %s)" % [v.display_name, v.distance_text(),
			"legal strip" if v.legal else "street - heat %d%%" % roundi(Session.career.world.heat_at(v.id)) if Session.career != null else "street"])
	if Session.career != null and not Session.career.pending_raid.is_empty():
		var rv := WorldData.venue(Session.career.pending_raid.venue)
		lines.append("Police raid at %s! Pay the fine (%s) or run (60%% get away)" % [rv.display_name,
			Career.fmt_money(Session.career._raid_fine())])
	if Session.career != null:
		var w := Session.career.world
		var reg := WorldData.region(w.region)
		if w.region == "finals":
			lines.append("Grand Finals: win the bracket to be Number 1")
		else:
			var names: Array[String] = []
			for id in w.targets_at(WorldData.legal_venue(w.region).id, Session.career.team_ids()):
				names.append(AiProfile.get_profile(id).display_name)
			lines.append("%s ladder: #%d of 9%s" % [reg.display_name, w.rank_of_player(w.region),
				"  - call out: " + ", ".join(names) if not names.is_empty() else "  - you're #1"])
	if Session.tonight().wet:
		lines.append("Raining: the strip is closed, street racing only")
	if Session.career != null:
		# Entries and prizes grow with the region (what start_night charges).
		var m := Career.venue_mult(v.id if v != null else "")
		var e := Career.ENTRY
		lines.append("Test night %s   Heads-up entry %s (win %s)   Bracket entry %s (win %s)" % [_money(e.test * m),
			_money(e.heads_up * m), _money(250 * m), _money(e.bracket * m), _money(1500 * m)])
		lines.append("Street 8-wide buy-in %s (pot split 60/25/15%%)   One event per night" % _money(e.wide * m))
		lines.append("Dial-in bracket entry %s (win %s)" % [_money(e.dial_in * m), _money(1000 * m)])
		lines.append("Meet: Friday qualifying %s, then the main event (win %s, 2nd %s)" % [_money(e.qualifying * m), _money(3500 * m), _money(1600 * m)])
	return lines


## Peak power and torque (standard air) and what the engine makes in tonight's air.
func dyno_text() -> String:
	var d := _last_dyno if not _last_dyno.is_empty() else dyno_result()
	var tonight: float = Dyno.run(Session.tonight().apply(Session.build.to_spec()),
		_nos_check != null and _nos_check.button_pressed).peak_hp
	return "%d hp @ %d   %d Nm @ %d   tonight %d hp" % [roundi(d.peak_hp), int(d.peak_hp_rpm),
		roundi(d.peak_torque_nm), int(d.peak_torque_rpm), roundi(tonight)]


func _rained_out() -> bool:
	if not Session.tonight().wet:
		return false
	race_message = "Rained out - legal events need a dry night"
	_refresh()
	return true


## Top line: the career's day, money and hours (or "Sandbox").
func header_text() -> String:
	var c := Session.career
	if c == null:
		return "Sandbox"
	if c.over:
		return "Career over"
	var who := Session.driver_look.nickname + " - " if Session.driver_look.nickname != "You" else ""
	return who + "Day %d %s   %s   %.1f h left   %s" % [c.day, c.weekday(), Career.fmt_money(c.money), c.hours_left,
		c.mode_name()]


# --- career: owned parts ------------------------------------------------------

## Fits an owned part: needs it in the inventory, its tool and the hours; the old part goes back
## to the inventory with its wear and a fault of that slot.
func _career_fit(part: Part) -> String:
	var c := Session.career
	if part == null:
		return "Unknown part"
	var idx := -1
	for i in c.inventory.size():
		if c.inventory[i].part == part.id and (idx < 0 or c.inventory[i].wear < c.inventory[idx].wear):
			idx = i  # the least worn one
	if idx < 0:
		return "You don't own one - buy or order it first"
	return _fit_stored(idx)


## Fits the part at `idx` in storage: needs its tool and the hours; the old part goes to storage.
func _fit_stored(idx: int) -> String:
	var c := Session.career
	if idx < 0 or idx >= c.inventory.size():
		return "You don't own that part"
	var part := PartCatalog.get_part(c.inventory[idx].part)
	if not part.fits_car(Session.build.model):
		return part.misfit(Session.build.model)
	var hours := c.fit_hours(part)  # without its tool it takes far longer
	var why := Session.can_work(hours, 0, true)
	if why != "":
		return why
	var item: Dictionary = c.inventory[idx]
	_show_work("Fitting: %s" % _item_name(item), part, hours)
	c.inventory.remove_at(idx)
	_take_off(part.slot)
	var reason := Session.build.install(part, item.get("line", PartLine.STANDARD))
	if reason != "":
		c.inventory.append(item)
		return reason
	Session.build.replace_part(part.slot)
	if item.wear > 0.0:
		Session.build.wear[part.slot] = item.wear
	if item.fault != "":
		for id in [item.fault] + item.get("also", []):
			Session.build.add_fault(id, snappedf(c.rng.randf_range(FaultModel.AT_MIN_M, FaultModel.AT_MAX_M), 1.0))
	Session.charge(0, hours, "Fit " + _item_name(item), true)
	return ""


## The work, for a moment on the screen, with the time before and after.
func _show_work(title: String, part: Part, hours: float) -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var c := Session.career
	var tool := part.required_tool
	var how := "By hand" if tool != "" and not c.has_tool(tool) else ("With %s" % PartText.a_tool(tool) if tool != "" else "With your own tools")
	WorkShow.over(self, title, "%s, %s" % [how, _hours(hours)], c.clock_text(), c.done_at(hours), ArtLibrary.part(part.id), "hammer" if how == "By hand" else "ratchet")


func _career_remove(slot: String) -> String:
	var part: Part = Session.build.parts.get(slot)
	if part == null:
		return "Nothing fitted there"
	if not CarBuild.OPTIONAL_SLOTS.has(slot):
		return "%s can't be left empty" % PartText.slot(slot)
	var hours := Session.career.fit_hours(part) * 0.5
	var why := Session.can_work(hours, 0, true)
	if why != "":
		return why
	var title := _fitted_name(slot)
	_show_work("Taking off: %s" % title, part, hours)
	_take_off(slot)
	var reason := Session.build.remove(slot)
	Session.charge(0, hours, "Remove " + title, true)
	return reason


## Puts the part fitted in `slot` (if any) into the inventory, keeping its wear and first fault.
func _take_off(slot: String) -> void:
	var old: Part = Session.build.parts.get(slot)
	if old == null:
		return
	var faults := []
	for f in Session.build.faults:
		var flt := FaultCatalog.get_fault(f.id)
		if flt != null and flt.slot == slot:
			faults.append(f.id)
	Session.career.inventory.append(Career.make_item(old.id, float(Session.build.wear.get(slot, 0.0)), faults[0] if not faults.is_empty() else "",
		Session.build.line_of(slot), faults.slice(1)))


# --- shop (career) ------------------------------------------------------------

func buy_new(id: String, line := PartLine.STANDARD) -> String:
	if Session.career == null:
		return "Career only"
	var p := PartCatalog.get_part(id)
	if p == null:
		return "Unknown part"
	line = PartLine.for_slot(p.slot, line)
	if not p.fits_car(Session.build.model):
		return p.misfit(Session.build.model)
	var price := _shop_price(p, line)
	var why := Session.can_work(0.0, price)
	if why != "":
		return _shop_no(why)
	Session.career.spend(price, "Bought " + PartLine.part_name(p, line))
	Session.career.inventory.append(Career.make_item(p.id, 0.0, "", line))
	return _shop_done(_bought_text(PartLine.part_name(p, line)))


static func _bought_text(what: String) -> String:
	return "Bought: %s. It's at home under Spare parts: fit it there." % what


## A new part's price today (25 % off on a sale day).
func _shop_price(p: Part, line: String) -> int:
	var price := PartLine.scale_price(p.price if p.price > 0 else Career.stock_slot_cost(Session.build.model, p.slot), line)
	return roundi(price * Career.SALE_RATE) if Session.career != null and Session.career.sale else price


func buy_used(index: int) -> String:
	return _buy_offer(Session.career.used_offers if Session.career != null else [], index, "used")


func buy_junk(index: int) -> String:
	return _buy_offer(Session.career.junk_offers if Session.career != null else [], index, "junkyard")


func _buy_offer(offers: Array, index: int, kind: String) -> String:
	if Session.career == null:
		return "Career only"
	if index < 0 or index >= offers.size():
		return "No such offer"
	var o: Dictionary = offers[index]
	var why := Session.can_work(0.0, int(o.price))
	if why != "":
		return _shop_no(why)
	Session.career.spend(int(o.price), "Bought %s %s" % [kind, _item_name(o)])
	Session.career.inventory.append(Career.make_item(o.part, o.wear, o.fault, o.get("line")))
	offers.remove_at(index)
	return _shop_done(_bought_text(_item_name(o)))


func buy_tool(id: String) -> String:
	if Session.career == null:
		return "Career only"
	if not Career.TOOLS.has(id):
		return "Unknown tool"
	if Session.career.has_tool(id):
		return "You already have one"
	var why := Session.can_work(0.0, Career.TOOLS[id])
	if why != "":
		return _shop_no(why)
	Session.career.spend(Career.TOOLS[id], "Bought a " + id.replace("_", " "))
	Session.career.tools.append(id)
	return _shop_done()


func sell(index: int) -> String:
	if Session.career == null:
		return "Career only"
	var inv := Session.career.inventory
	if index < 0 or index >= inv.size():
		return "Nothing to sell"
	var item: Dictionary = inv[index]
	Session.career.earn(Career.sell_value(item), "Sold " + _item_name(item))
	inv.remove_at(index)
	return _shop_done()


func shop_lines() -> Array[String]:
	if Session.career == null:
		return ["Career only: in the sandbox every part is free."] as Array[String]
	var c := Session.career
	var tools: Array[String] = []
	for t in c.tools:
		tools.append(t.replace("_", " "))
	return ["Money %s   Tools: %s" % [Career.fmt_money(c.money), ", ".join(tools) if not tools.is_empty() else "none"],
		"In storage: %d parts" % c.inventory.size()] as Array[String]


## `said`: what the shop says about it, once.
func _shop_done(said := "") -> String:
	Session.save_build()
	_shop_message = said
	_refresh()
	_shop_message = ""
	return ""


func _shop_no(why: String) -> String:
	_shop_message = why
	_refresh()
	_shop_message = ""
	return why


# --- jobs (career) --------------------------------------------------------------

func accept_job(id: int) -> String:
	return _job_done(Session.career.accept_job(id) if Session.career != null else "Career only")


func job_test(id: int, kind: String) -> Array[String]:
	var out: Array[String] = ["Career only"] if Session.career == null else Session.career.job_test(id, kind)
	_jobs_result = "\n".join(out)
	_job_done("")
	return out


func job_replace(id: int, slot: String) -> String:
	if Session.career == null:
		return _job_done("Career only")
	var why := Session.career.job_replace(id, slot)
	if why == "":
		_jobs_result = "Fixed. Hand the car back to get paid." if Session.career.job(id).fixed else "A new part in the %s, but that wasn't it. They only pay for the right one." % PartText.slot(slot).to_lower()
	return _job_done(why)


func deliver_job(id: int) -> String:
	return _job_done(Session.career.deliver(id) if Session.career != null else "Career only")


func job_lines() -> Array[String]:
	var lines: Array[String] = []
	if Session.career == null:
		lines.append("Career only: customers bring their cars in during a career.")
		return lines
	for j in Session.career.jobs:
		lines.append("%s #%d %s: \"%s\"  pays %s  due day %d%s%s" % ["[BAY]" if j.accepted else "Offer", j.id,
			j.customer, j.complaint, Career.fmt_money(j.pay), j.due_day,
			"  (found it)" if j.diagnosed else "", "  (fixed)" if j.fixed else ""])
	if lines.is_empty():
		lines.append("No customers today.")
	return lines


func _job_done(msg: String) -> String:
	if msg != "":
		_jobs_result = msg
	Session.save_build()
	_refresh()
	return msg


# --- career race nights ---------------------------------------------------------

## In a career, pays tonight's entry; false (with race_message set) if it can't be paid.
func _career_entry(kind: String, v: Venue = null, opponent := "", stake := {}) -> bool:
	if Session.career == null:
		race_message = Mishap.refusal(Session.build)
		if race_message != "":
			_refresh()
			return false
		return true
	var why := Session.career.start_night(kind, v.id if v != null else "", opponent, stake)
	if why == Career.RAIDED:
		Session.save_build()
		why = "Police! The night is over before it started"
		if window_open and tab != "race":
			open_window("race")  # where you can pay or run
	if why != "":
		race_message = why
		_refresh()
		return false
	return true


## Back from a race night: prize money by the real result (none if left early), and the day ends.
func _settle_career_night() -> void:
	if Session.career == null:
		return
	# The race has usually settled it already, on its results.
	var ended := not Session.settle_career_night().is_empty() or Session.last_night_message != ""
	Session.event = null
	if Session.last_night_message != "":
		race_message = Session.last_night_message
		Session.last_night_message = ""
	if ended and not Session.night_open:  # back at the meet the night goes on: nothing came overnight yet
		_tell_the_night()


## How Land writes a sale in the books (Land._sold_car, Land.morning): the morning names what went.
const STAND_SOLD := "Sold at your stand: "
const SHOP_SOLD := "Sold at your shop: "


## The morning: what came, what was paid and what was lost overnight.
func _tell_the_night() -> void:
	var c := Session.career
	if c == null:
		return
	var bills := 0
	var parts: Array = []
	var parts_pay := 0
	for n in c.news:
		if n.text in ["Buyout loan", "Bank covered the bills"]:
			news.push_front({"text": "You couldn't pay all the bills. The bank paid %s: you owe it %s now." % [Career.fmt_money(n.amount), Career.fmt_money(c.loan)], "good": false})
		elif str(n.text).begins_with(STAND_SOLD):  # a sale is news of its own, not a bill
			news.append({"text": "Sold your %s at the stand for %s." % [str(n.text).trim_prefix(STAND_SOLD), Career.fmt_money(int(n.amount))], "good": true})
		elif str(n.text).begins_with(SHOP_SOLD):
			parts.append(str(n.text).trim_prefix(SHOP_SOLD))
			parts_pay += int(n.amount)
		elif n.amount != 0:
			bills += int(n.amount)
		else:
			news.append({"text": n.text, "good": n.text.begins_with("Delivered")})
	if parts.size() == 1:
		news.append({"text": "Sold your %s at the shop for %s." % [parts[0], Career.fmt_money(parts_pay)], "good": true})
	elif parts.size() > 1:
		news.append({"text": "Sold %d parts at the shop for %s: %s." % [parts.size(), Career.fmt_money(parts_pay), ", ".join(parts)], "good": true})
	if bills != 0:
		news.append({"text": "Overnight: %s%s in bills, wages and what people owed you." % ["+" if bills > 0 else "", Career.fmt_money(bills)], "good": bills > 0})
	for st in Steps.fresh(c):
		news.push_front({"text": Steps.NEWS[st], "good": true})
	if c.weekday() == "Mon" and RoadWeek.refusal(c, Session.build) == "" and Steps.has(c, "roadweek"):
		news.append({"text": "Road Week takes names again: the list hangs in the diner.", "good": true})
	for r in TheList.BOSSES:
		var top := TheList.boss(r)
		if top != "" and int(c.world.crossed.get(top, {}).get("day", -1)) == c.day - 1 and c.contract(top).is_empty():
			news.push_front({"text": "%s: \"%s\"" % [AiProfile.get_profile(top).display_name, Lang.t(TheList.BOSSES[r].after)], "good": true})
	news = news.slice(0, 5)


func _clear_news() -> void:
	news.clear()
	Session.challenge_news.clear()


## Good news is green.
static func _is_good(s: String) -> bool:
	return s.begins_with("Road Week: ") or ((s.begins_with("Night over") or s.begins_with("Race over")) and (s.contains(": won ") or s.contains("car is yours") or s.contains("Qualified #"))) or s.begins_with("It's in your garage") or s.begins_with("Bought") or s.begins_with("You got away")


# --- career tab -----------------------------------------------------------------

func career_lines() -> Array[String]:
	var lines: Array[String] = []
	var c := Session.career
	if c == null:
		lines.append("Sandbox garage: no money, no days. Start a career from the title screen.")
		return lines
	if c.over:
		lines.append(("Career over - you lost your last car on day %d." if c.over_why == "car" else "Career over - the bank took the garage on day %d.") % c.day)
		return lines
	lines.append("Day %d %s   %s   %.1f h left today%s" % [c.day, c.weekday(), Career.fmt_money(c.money), c.hours_left,
		"  (+%.1f h of work carried over)" % c.carry_hours if c.carry_hours > 0.0 else ""])
	lines.append("Bills in %d days: %s (rent, utilities%s%s)" % [c.days_to_bills(), Career.fmt_money(c.bills_due()),
		", wages" if c.wages() + c.salaries() > 0 else "", ", loan payment" if c.loan > 0 else ""])
	lines.append("Loan: %s of %s   (%d%% a week, 10%% repaid with the bills)" % [Career.fmt_money(c.loan),
		Career.fmt_money(c.loan_limit()), roundi(Career.LOAN_INTEREST * 100.0)])
	lines.append("Tonight: " + c.conditions.summary() + ("   racing: " + c.night.kind if not c.night.is_empty() else ""))
	lines.append("%s mode%s" % [c.mode_name(), "  - losing everything ends the career" if c.difficulty == "hardcore" else ""])
	for dl in c.deals:
		lines.append("Sponsor %s: %d of %d wins this week for %s" % [dl.name, dl.wins, Career.SPONSOR_DEALS[dl.name].wins,
			Career.fmt_money(Career.SPONSOR_DEALS[dl.name].pay)])
	if not c.meet.is_empty():
		lines.append("Main event: qualified #%d (%.3f s) - race it by day %d" % [c.meet.order.find("player") + 1, c.meet.et, c.meet.until])
	lines.append("Recent money:")
	for e in c.ledger.slice(maxi(0, c.ledger.size() - (8 - c.deals.size()))):
		lines.append("  day %d  %-34s %s" % [e.day, e.text, Career.fmt_money(e.amount)])
	return lines


## Ends the day without racing.
func rest() -> void:
	var c := Session.career
	if c == null or c.over or event_card != null or c.on_road():
		return
	if not c.pending_raid.is_empty():
		open_window("race")
		race_message = "Deal with the police first"
		_refresh()
		return
	c.night = {}
	Session.night_open = false
	c.end_day()
	_clear_news()
	race_message = ""
	_tell_the_night()
	Session.save_build()
	_refresh()


## From the meet after a race of a night that could have gone on: home, and the day ends (Session.close_night).
func go_home() -> void:
	if not Session.night_open:
		return
	Session.close_night()
	_clear_news()
	race_message = ""
	_told = false  # no drive to watch: you wake up there
	go_to("garage")
	_tell_the_night()
	_refresh()


func borrow(amount: int) -> String:
	if Session.career == null:
		return "Career only"
	var why := Session.career.borrow(amount)
	Session.save_build()
	_refresh()
	return why


func repay(amount: int) -> String:
	if Session.career == null:
		return "Career only"
	var why := Session.career.repay(amount)
	Session.save_build()
	_refresh()
	return why


func to_title() -> void:
	Session.save_build()
	scene_changer.call(TITLE_SCENE)


## Moves the career to another unlocked region (costs money and the day).
func travel(region_id: String) -> String:
	if Session.career == null:
		return "Career only"
	var why := Session.career.travel(region_id)
	if why == "":
		Session.venue_id = ""
		Session.save_build()
		_clear_news()
		race_message = ""
		_tell_the_night()
		close_window()
		return ""
	race_message = why
	_refresh()
	return why


## After the police: home, and what the night brought.
func _after_raid(message: String) -> void:
	_clear_news()
	Session.place = "garage"
	_told = false
	go_to("garage")
	race_message = message
	_tell_the_night()
	close_window()


## Opponents offered on the RACE tab: call-out targets at a career strip, the region's drivers on
## the street, everyone in the sandbox.
func _opponent_ids() -> Array:
	var v := current_venue()
	if Session.career == null:
		return AiProfile.all().map(func(p): return p.id)
	var w := Session.career.world
	if v != null and v.legal and w.region != "finals":
		return w.targets_at(v.id, Session.career.team_ids())
	return meet_ids()


func raid_pay_fine() -> String:
	if Session.career == null:
		return "Career only"
	var why := Session.career.raid_pay_fine()
	race_message = why if why != "" else "Fine paid - the night is over"
	Session.save_build()
	if why == "":
		_after_raid(race_message)
	_refresh()
	return why


func raid_run() -> String:
	if Session.career == null:
		return "Career only"
	var msg := Session.career.raid_run()
	race_message = msg
	Session.save_build()
	if Session.career.pending_raid.is_empty():
		_after_raid(msg)
	_refresh()
	return msg


static func _money(n: float) -> String:
	return Career.fmt_money(roundi(n))


# --- dial-in brackets ---------------------------------------------------------

## What your car should run tonight at this venue (a steady driver's solo pass), for your dial-in.
func predicted_et() -> float:
	var v := current_venue()
	var spec := Session.night_at(v).apply(Session.build.to_spec())
	return AiDriver.typical_et(AiProfile.get_profile("veteran"), spec, v.finish_m if v != null else Timeslip.QUARTER_M)


## A dial-in (handicap) bracket at the strip: you dial `dial`, the AI dial what they usually run.
func start_dial_in(dial: float) -> String:
	var v := current_venue()
	if Session.career != null and not v.legal:
		return _race_refused("Brackets run at the strip")
	if dial < 2.0 or dial > 30.0:
		return _race_refused("Dial-in must be between 2 and 30 seconds")
	if _rained_out() or not _career_entry("dial_in", v):
		return race_message
	var ev := RaceEvent.bracket(_field(), _seed())
	ev.dial_in = true
	_at_venue(ev, v)
	ev.dials[0] = dial
	for i in range(1, ev.entrants.size()):
		ev.dials[i] = snappedf(AiDriver.typical_et(ev.entrants[i].profile, ev.race_spec(i), ev.finish_m) + RaceRules.DIAL_MARGIN, 0.01)
	_go_race(ev)
	return ""


# --- drivers (contracts) --------------------------------------------------------

func driver_lines() -> Array[String]:
	var lines: Array[String] = []
	var c := Session.career
	if c == null:
		lines.append("Career only: sign drivers to race your car.")
		return lines
	lines.append("Reputation %d / 100   Team %d / %d   Salaries %s a week" % [c.reputation, c.contracts.size(),
		Career.MAX_CONTRACTS, Career.fmt_money(c.salaries())])
	for ct in c.contracts:
		var p := AiProfile.get_profile(ct.id)
		lines.append("  TEAM  %s  %s  loyalty %d  (%s a week)" % [p.display_name, "*".repeat(p.skill), ct.loyalty,
			Career.fmt_money(p.salary)])
	lines.append("Looking for a team in %s:" % WorldData.region(c.world.region).display_name)
	for p in AiProfile.for_region(c.world.region):
		if p.hireable and c.contract(p.id).is_empty():
			lines.append("  %s  %s  %s a week, needs reputation %d - %s" % [p.display_name, "*".repeat(p.skill),
				Career.fmt_money(p.salary), 10 * p.skill, p.personality if p.personality != "" else "local racer"])
	return lines


func hire_driver(id: String) -> String:
	return _career_action(Session.career.hire(id) if Session.career != null else "Career only")


func fire_driver(id: String) -> String:
	return _career_action(Session.career.fire(id) if Session.career != null else "Career only")


func hire_staff(kind: String) -> String:
	return _career_action(Session.career.hire_staff(kind) if Session.career != null else "Career only")


func fire_staff(kind: String) -> String:
	return _career_action(Session.career.fire_staff(kind) if Session.career != null else "Career only")


## Signs a sponsor; their decal goes on the car you drive, free.
func sign_sponsor(sponsor: String) -> String:
	if Session.career == null:
		return _career_action("Career only")
	var on_car: Array[String] = Session.livery.sponsors
	if not on_car.has(sponsor) and on_car.size() >= Livery.MAX_SPONSORS:
		return _career_action("No room for their decal - take one off under Paint and body")
	var why := Session.career.sign_sponsor(sponsor)
	if why == "" and not on_car.has(sponsor):
		on_car.append(sponsor)
	return _career_action(why)


func drop_sponsor(sponsor: String) -> String:
	return _career_action(Session.career.drop_sponsor(sponsor) if Session.career != null else "Career only")


func _career_action(why: String) -> String:
	race_message = why
	Session.save_build()
	_refresh()
	return why


## A sponsor's badge: "Vortex Oil" is art/sponsors/vortex_oil.png.
static func _badge(sponsor: String) -> Texture2D:
	return ArtLibrary.sponsor(sponsor)


# --- style (customisation) --------------------------------------------------------
## Body-shop work in a career: field -> [cost $, hours]. Fields not listed are free.
const LOOK_COSTS := {"body": [200, 2.0], "stripe_color": [200, 2.0], "roof": [200, 2.0], "stripe": [150, 1.0],
	"cab_wheel": [180, 0.5], "cab_gauges": [220, 1.0], "cab_knob": [40, 0.5], "cab_charm": [10, 0.0], "cab_cage": [600, 4.0], "cab_dash": [150, 1.5], "cab_trim": [150, 1.5], "cab_glow": [60, 0.5],
	"wheel_style": [500, 1.0], "rim_color": [500, 1.0], "wing": [400, 2.0], "scoop": [300, 2.0], "kit": [800, 6.0],
	"tint": [100, 0.5], "exhaust": [250, 1.0], "ride": [0, 0.5]}


## Changes one look option: a Livery field, "sponsor" (toggles a decal), or "driver_<field>".
## In a career car work costs money and hours (the same value again is free).
func set_look(field: String, value) -> String:
	if field.begins_with("driver_"):
		var key := field.trim_prefix("driver_")
		var d := Session.driver_look.to_dict()
		if not d.has(key):
			return "Not an option"
		if key == "nickname":
			var why := DriverLook.check_nickname(str(value))
			if why != "":
				return why
		d[key] = value
		var look := DriverLook.from_dict(d)
		if str(look.to_dict()[key]) != str(value).strip_edges():
			return "Not an option"
		Session.driver_look = look
		return _look_done()
	var ld := Session.livery.to_dict()
	if field == "sponsor":
		var list: Array = ld.sponsors
		if list.has(value):
			list.erase(value)
		else:
			list.append(value)
		var l := Livery.from_dict(ld)
		if not list.has(value) or l.sponsors.has(value):
			Session.livery = l
			return _look_done()
		return "Not an option" if not Livery.SPONSORS.has(value) else "Three sponsors at most"
	if not ld.has(field) or field == "sponsors":
		return "Not an option"
	if str(ld[field]) == str(value):
		return ""
	ld[field] = value
	var nl := Livery.from_dict(ld)
	if str(nl.to_dict()[field]) != str(value):
		return "Not an option"
	if Session.career != null and LOOK_COSTS.has(field):
		var c: Array = LOOK_COSTS[field]
		var why := Session.can_work(float(c[1]), int(c[0]), true)
		if why != "":
			return why
		Session.charge(int(c[0]), float(c[1]), "Body shop: " + field.replace("_", " "), true)
	Session.livery = nl
	return _look_done()


func style_lines() -> Array[String]:
	var l := Session.livery
	var lines: Array[String] = []
	lines.append("Paint %s / stripe %s / roof %s   stripe: %s   number: %s" % [l.body, l.stripe_color, l.roof, l.stripe,
		str(l.number) if l.number >= 0 else "none"])
	lines.append("Wheels %s (%s)   wing %s   scoop %s   kit %s" % [l.wheel_style.replace("_", " "), l.rim_color, l.wing, l.scoop,
		l.kit.replace("_", " ")])
	lines.append("Ride %+d   tint %s   exhaust %s   sponsors: %s" % [l.ride, l.tint, l.exhaust,
		", ".join(l.sponsors) if not l.sponsors.is_empty() else "none"])
	lines.append("Driver: %s" % Session.driver_look.nickname)
	if Session.career != null:
		lines.append("Body shop: paint $200 2h, kit $800 6h, wing $400 2h, wheels $500 1h - numbers and decals free")
	return lines


func _look_done() -> String:
	Session.save_build()
	if Net.state == Net.State.ONLINE:
		Net.send_car()  # friends see the new look
	_refresh()
	return ""


## A STYLE tab choice: applies it, or shows why not (and the widgets snap back to the real look).
func style_pick(field: String, value) -> String:
	style_message = set_look(field, value)
	_refresh()
	return style_message


## A 10×10 colour swatch for the colour pickers.
static func _swatch(hex: String) -> ImageTexture:
	var img := Image.create(10, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(hex))
	return ImageTexture.create_from_image(img)


# --- street stakes --------------------------------------------------------------

func set_stake(s: String) -> void:
	stake_pick = s if STAKES.has(s) else ""
	_stake_pick.select(STAKES.find(stake_pick))
	_refresh_odds()


func _stake_name(s: String) -> String:
	if s == "":
		return "No stake"
	return "Race for pink slips" if s == "pink" else "Bet " + Career.fmt_money(_bet_of(s))


## What a "bet:N" stake is where you are: the first region's sum, grown with the prizes.
func _bet_of(s: String) -> int:
	var v := current_venue() if Session.career != null else null
	return RaceTerms.bet_sum(s.get_slice(":", 1).to_int(), Career.venue_mult(v.id) if v != null else 1.0)


## The picked stake as the career takes it, with tonight's odds against `p`.
func _stake_against(p: AiProfile) -> Dictionary:
	if stake_pick == "pink":
		return {"type": "pink"}
	if stake_pick.begins_with("bet:"):
		return {"type": "bet", "amount": _bet_of(stake_pick), "odds": odds_against(p)}
	return {}


func _night_for(v: Venue) -> Conditions:
	return Session.tonight() if v != null and v.legal else Session.tonight().street()


## The best your car should do tonight, here: sensible shifts (whatever the shift light says) and
## NOS from the gear that helps most, driven by you (a steady driver) or the driver you send.
func my_best_et() -> float:
	var v := current_venue()
	var spec := _night_for(v).apply(Session.build.to_spec())
	spec.shift_light_rpm = spec.rev_limiter_rpm - 150.0
	var d := _sent_driver()
	var driver: AiProfile = AiProfile.get_profile(d if d != "" else "veteran").duplicate()
	var best := INF
	for gear in [1, 2, 3]:
		driver.nos_from_gear = gear
		best = minf(best, AiDriver.typical_et(driver, spec, v.finish_m if v != null else Timeslip.QUARTER_M))
	if d == "":  # people saw what it did: the best pass with these parts counts as much as the tune
		best = minf(best, Notebook.best_now(Session.build, v.finish_m if v != null else Timeslip.QUARTER_M))
	return best


## The last odds worked out and what for (two cars' runs are simulated: too slow for every refresh).
var _odds_key := 0
var _odds := 1.0


## What a bet pays against `p` tonight, from what both cars should run.
func odds_against(p: AiProfile) -> float:
	var v := current_venue()
	var them := _rival(p) if not Legend.on() else {}
	var key := hash([p.id, v.id if v != null else "", _sent_driver(), CarSave.to_dict(Session.build, Session.livery), Session.tonight().to_dict(), RivalMemory.of(Session.career, p.id), Session.career.adapt if Session.career != null else {}])
	if key == _odds_key:
		return _odds
	if Legend.on():
		return 1.0  # their car is matched to yours: it's up to the two of you
	var theirs := _night_for(v).apply(them.build.to_spec())
	_odds_key = key
	var sent := AiProfile.get_profile(_sent_driver())
	_odds = Career.bet_odds(my_best_et() + (sent.reaction_mean_s if sent != null else RivalMemory.your_reaction(Session.career)),
		AiDriver.typical_et(them.profile, theirs, v.finish_m if v != null else Timeslip.QUARTER_M) + them.profile.reaction_mean_s)
	return _odds


func _refresh_odds() -> void:
	_refresh_rival()
	_odds_label.text = ""
	_odds_label.visible = false
	if not _stake_pick.visible or stake_pick == "" or _opponent.selected < 0:
		return
	var p := AiProfile.get_profile(_opponent.get_item_metadata(_opponent.selected))
	if p == null:
		return
	_odds_label.visible = true
	if stake_pick == "pink":
		_odds_label.text = "their car: " + Career.fmt_money(Career.car_value(p.own_car()))
	else:
		_odds_label.text = "win pays x%.2f" % odds_against(p)


# --- your cars ------------------------------------------------------------------

func drive_car(i: int) -> String:
	return _cars_done(Session.drive_car(i))


func sell_car(i: int) -> String:
	return _cars_done(Session.sell_car(i))


func buy_car(i: int) -> String:
	return _cars_done(Session.buy_car(i))


## A new car from the dealer (career).
func buy_new_car(id: String) -> String:
	return _cars_done(Session.buy_new_car(id))


func inspect_car(i: int) -> String:
	return _cars_done(Session.inspect_car(i))


## Sandbox: any model, free, in the picked condition.
func pick_model(id: String) -> String:
	var m := CarCatalog.get_model(id)
	if Session.career != null or m == null:
		return _cars_done("Sandbox only" if m != null else "No such car")
	Session.build = CarBuild.brand_new(m)
	if sandbox_condition != "new":
		var worn := sandbox_condition == "worn"
		Session.build.km = 220000 if worn else 90000
		for slot in Session.build.parts:
			Session.build.wear[slot] = 75.0 if worn else 35.0
	return _cars_done("")


func _cars_done(why: String) -> String:
	FlightLog.mark("car %s%s" % [Session.build.model.id, ": " + why if why != "" else ""])
	cars_message = why
	_after_change(why)
	return why


## A car for the list: "Kanzai Shiro  34 % worn  2 upgrades  known faults: 1".
func car_line(d: Dictionary) -> String:
	var b := CarSave.parse(d)
	if b == null:
		return "?"
	var wear := 0.0
	var extras := 0
	for slot in b.parts:
		wear += float(b.wear.get(slot, 0.0)) / b.parts.size()
		extras += int(b.model.stock_parts.get(slot) != b.parts[slot].id)
	var known := b.faults.filter(func(f): return f.diagnosed).size()
	return "%s  %s  %d%% worn%s%s%s%s" % [b.model.display_name, CarAge.km_text(b.km), roundi(wear), "  %d upgrade%s" % [extras, "" if extras == 1 else "s"] if extras > 0 else "",
		"  %d known faults" % known if known > 0 else "", "  body %d%% tired" % roundi(b.shell) if b.shell >= 1.0 else "", ("  1 win" if b.wins == 1 else "  %d wins" % b.wins) if b.wins > 0 else ""]




## A column that scrolls when it has to.
func _page(parent: Control, r: Rect2) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.position = r.position
	scroll.size = r.size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	parent.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 3)
	scroll.add_child(pad)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(box)
	return box


## The pages of a screen, [] when it is a single one.
func sections(name: String) -> Array:
	return _pages[name].boxes.keys() if _pages.has(name) else []


func show_section(name: String, id: String, mark := true) -> void:
	var pg: Dictionary = _pages.get(name, {})
	if pg.is_empty() or not pg.boxes.has(id):
		return
	pg.now = id
	for k in pg.boxes:
		var sc := _scroll_over(pg.boxes[k])
		sc.visible = k == id
		if pg.has("foot"):
			sc.size.y = AREA.size.y - sc.position.y - float(pg.foot.get(k, 0.0))
		var b: Button = pg.buttons[k]
		b.add_theme_stylebox_override("normal", PixelSkin.button_box("pressed" if k == id else "normal"))
		b.add_theme_color_override("font_color", PixelSkin.C_ACCENT if k == id else PixelSkin.C_DIM)
	if name == "tune" and _tune_help != null:
		_tune_help.visible = id == "main"
	if name == "style" and _style_stand != null and window_open:
		_refresh_style()
	if mark:
		FlightLog.mark("%s: %s" % [name, id])
		if window_open and Hints.due("%s/%s" % [name, id]):
			_hint("%s/%s" % [name, id])


static func _scroll_over(box: Control) -> ScrollContainer:
	return box.get_parent().get_parent()


## A list that keeps to `width` whatever is in it.
static func _narrow(pick: OptionButton, width: float) -> OptionButton:
	pick.fit_to_longest_item = false
	pick.clip_text = true
	pick.custom_minimum_size.x = width
	pick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return pick


func _label(text: String) -> Label:
	return Kit.text(text)


func _button(parent: Control, text: String, action: Callable) -> Button:
	return Kit.button(parent, text, action)


# --- career screen ----------------------------------------------------------------

func _build_career_panel() -> void:
	var p := _panel("career")
	_career_box = _page(p, Rect2(0, 0, AREA.size.x, AREA.size.y - 22))
	var row := Kit.row(p)
	row.position = Vector2(0, AREA.size.y - 18)
	Kit.ask(Kit.button(row, "End the day", rest), "End the day? Press again", rest)
	Kit.button(row, "Borrow $500", func(): _say_bank(borrow(Career.LOAN_STEP)))
	Kit.button(row, "Repay $500", func(): _say_bank(repay(mini(Career.LOAN_STEP, Session.career.loan) if Session.career != null else 0)))


## Why the bank said no, at the top of the papers.
func _say_bank(why: String) -> void:
	race_message = why
	_refresh()
	race_message = ""


func _refresh_career() -> void:
	Kit.clear(_career_box)
	var c := Session.career
	if c == null or c.over:
		Kit.card(_career_box).add_child(Kit.wrapped("\n".join(career_lines())))
		return
	Kit.note(_career_box, race_message, _is_good(race_message))
	var top := Kit.row(Kit.card(_career_box), 8)
	var days := c.days_to_bills()
	if c.world.region != "finals":
		Kit.figure(top, "%d of 9" % c.world.rank_of_player(c.world.region), WorldData.region(c.world.region).display_name + " ladder", PixelSkin.C_ACCENT)
	Kit.figure(top, Career.fmt_money(c.bills_due()), "bills due " + ("tonight" if days == 0 else ("tomorrow" if days == 1 else "in %d days" % days)),
		PixelSkin.C_BAD if c.bills_due() > c.money else PixelSkin.C_TEXT)
	Kit.figure(top, Career.fmt_money(c.loan), "owed of %s, %d%% a week" % [Career.fmt_money(c.loan_limit()), roundi(Career.LOAN_INTEREST * 100.0)])
	Kit.figure(top, str(c.reputation), "reputation of 100")
	var cols := Kit.row(_career_box)
	var left := Kit.column(cols, 4)
	var right := Kit.column(cols, 4)
	var night := Kit.card(left, "Tonight")
	_weather_row(night)
	if not c.meet.is_empty():
		night.add_child(Kit.wrapped("Main event: you qualified #%d. Race it by day %d." % [c.meet.order.find("player") + 1, c.meet.until], PixelSkin.C_ACCENT))
	var week := Kit.card(left, "This week")
	if c.world.region == "finals":
		week.add_child(Kit.wrapped("Grand Finals: win the bracket to be number 1."))
	for n in ClassNights.coming(c).slice(0, 2):
		Kit.fact(week, "Class night, day %d" % int(n.day), ClassNights.title(n.class), PixelSkin.C_ACCENT)
	for dl in c.deals:
		var terms: Dictionary = Career.SPONSOR_DEALS[dl.name]
		Kit.fact(week, dl.name, "%d of %d wins for %s" % [dl.wins, terms.wins, Career.fmt_money(terms.pay)], PixelSkin.C_GO if dl.wins >= terms.wins else PixelSkin.C_TEXT)
	if c.deals.is_empty():
		week.add_child(Kit.wrapped("No sponsors yet. They sit in the diner.", PixelSkin.C_DIM))
	if c.carry_hours > 0.0:
		Kit.fact(week, "Work for tomorrow", "%.1f h" % c.carry_hours)
	if not c.owed.is_empty():
		Kit.fact(week, "Your friend pays you back", "day %d" % int(c.owed.day))
	Kit.fact(week, "Mode", c.mode_name())
	var money := Kit.card(right, "Money in and out", 1)
	var shown := c.ledger.filter(func(e): return e.amount != 0)
	for e in shown.slice(maxi(0, shown.size() - 11)):
		var r := Kit.row(money)
		r.add_child(Kit.dim("Day %d" % e.day))
		r.add_child(Kit.fill(Kit.text(e.text)))
		r.add_child(Kit.strong(("+" if e.amount > 0 else "") + Career.fmt_money(e.amount), PixelSkin.C_GO if e.amount > 0 else PixelSkin.C_BAD))
	if shown.is_empty():
		money.add_child(Kit.wrapped("Nothing yet. Take a job from the notice board in the diner, or race for prize money.", PixelSkin.C_DIM))


## Tonight's weather in words, and what it does to a race.
func _weather_row(parent: Control, one_line := false) -> void:
	var w := Session.tonight()
	var r := Kit.row(parent)
	r.add_child(Kit.picture(Icons.get_icon("rain" if w.wet else "night"), Vector2(14, 13)))
	var sky := "%s, %d°C, track %d°C" % ["Rain: the strip is closed" if w.wet else "Dry", roundi(w.air_c), roundi(w.track_c)]
	var power := roundi((w.power_factor(0.0) - 1.0) * 100.0)
	var grip := roundi((w.grip_factor() - 1.0) * 100.0)
	var feel := "Power %s, grip %s" % ["normal" if power == 0 else "%+d%%" % power, "normal" if grip == 0 else "%+d%%" % grip]
	r.add_child(Kit.wrapped(sky + ". " + feel if one_line else sky))
	if not one_line:
		parent.add_child(Kit.wrapped(feel, PixelSkin.C_DIM))


# --- cars screen -------------------------------------------------------------------

func _build_car_panel() -> void:
	_cars_box = _paged("car", [["mine", "Your car"], ["garage", "Garage"], ["new", "New cars"], ["used", "Used cars"]] if Session.career != null
		else [["mine", "Your car"], ["pick", "Choose a car"]])
	var mine: VBoxContainer = _pages.car.boxes.mine
	_car_stage = CarStage.new()
	mine.add_child(_car_stage)
	_my_box = VBoxContainer.new()
	mine.add_child(_my_box)


func _refresh_cars() -> void:
	_car_stage.show_car(Session.build, Session.livery)
	_refresh_my_car()
	for id in _pages.car.boxes:
		if id != "mine":
			Kit.clear(_pages.car.boxes[id])
			Kit.note(_pages.car.boxes[id], cars_message)
	var c := Session.career
	if c == null:
		if _pages.car.boxes.has("pick"):
			_sandbox_cars(_pages.car.boxes.pick)
		return
	if not _pages.car.boxes.has("garage"):
		return  # the career began after this garage opened
	_pages.car.buttons.garage.text = "Garage (%d of %d)" % [c.cars.size() + 1, c.bays()]
	_stored_cars(_pages.car.boxes.garage, c)
	_dealer(_pages.car.boxes["new"], c)
	_used_cars(_pages.car.boxes.used, c)


## Your car's sheet (what it is and does) and the state it is in.
func _refresh_my_car() -> void:
	Kit.clear(_my_box)
	var b := Session.build
	var s := b.to_spec()
	var d := Dyno.run(s)
	Kit.note(_my_box, Session.load_warning)
	_figures(Kit.card(_my_box, ""), b)
	var cols := Kit.row(_my_box)
	var sheet := Kit.card(cols, "", 2, PixelSkin.paper_box())
	sheet.add_child(Kit.text(b.model.display_name, PixelSkin.C_INK, PixelSkin.TITLE, "head"))
	for f in [["Power", "%d hp at %d rpm" % [roundi(d.peak_hp), int(d.peak_hp_rpm)]], ["Torque", "%d Nm at %d rpm" % [roundi(d.peak_torque_nm), int(d.peak_torque_rpm)]],
			["Weight", "%d kg, %d%% on the rear" % [roundi(s.mass_kg), roundi(s.rear_weight_fraction * 100.0)]], ["Tyres", "%s, grip %.2f" % [_fitted_name("tyres"), s.tyre_grip]],
			["Gearbox", _fitted_name("gearbox")], ["Turbo / blower", "None" if not b.parts.has("power_adder") else "%s, %.2f bar" % [_fitted_name("power_adder"), Units.bar(b.tune.boost_psi)]],
			["Nitrous", "None" if not b.parts.has("nos") else "%d hp" % roundi(s.nos_hp)], ["Chassis", "As it left the factory" if not b.parts.has("frame") else _fitted_name("frame")], ["Revs", "launch %d, shift %d" % [int(s.launch_rpm), int(s.shift_light_rpm)]]]:
		Kit.fact(sheet, f[0], f[1], PixelSkin.C_TEXT, true)
	var right := Kit.column(cols, 4)
	var state := Kit.card(right, "Condition")
	Kit.fact(state, "Mileage", CarAge.km_text(b.km))
	var lost := roundi((1.0 - CarAge.engine_factor(b)) * 100.0)
	Kit.fact(state, "Engine", "full power" if lost == 0 else "%d%% down on new" % lost, PixelSkin.C_GO if lost == 0 else PixelSkin.C_BAD)
	var twist := Chassis.load_nm(s) / maxf(1.0, s.rigidity_nm)
	Kit.fact(state, "Body", Chassis.verdict(twist), PixelSkin.C_GO if twist <= 1.0 else PixelSkin.C_BAD)
	var strip := Chassis.asks_for(b)
	var banned := Under.banned_part(b)
	Kit.fact(state, "Legal strips", "don't allow " + banned.display_name.to_lower() if banned != null else "let it run" if strip == "" else "ask for a " + strip, PixelSkin.C_GO if strip == "" and banned == null else PixelSkin.C_BAD)
	var pace := roundi((CarAge.wear_factor(b.km) - 1.0) * 100.0)
	if pace != 0:
		Kit.fact(state, "Parts wear out", "%d%% %s" % [absi(pace), "slower" if pace < 0 else "faster"], PixelSkin.C_GO if pace < 0 else PixelSkin.C_BAD)
	var slots: Array = b.parts.keys()
	slots.sort_custom(func(x, y): return float(b.wear.get(x, 0.0)) > float(b.wear.get(y, 0.0)))
	for slot in slots.slice(0, 3):
		_wear_row(state, PartText.slot(slot), float(b.wear.get(slot, 0.0)))
	var known := b.faults.filter(func(f): return f.diagnosed)
	if not known.is_empty():
		state.add_child(Kit.wrapped("Fault: %s. Fix it at the toolbox (Service)." % ", ".join(known.map(func(f): return FaultCatalog.get_fault(f.id).display_name)), PixelSkin.C_BAD))
	if b.wins > 0:
		Kit.fact(state, "Wins", "%d" % b.wins + ("  (+%s on its worth)" % Career.fmt_money(CarWins.bonus(b)) if Session.career != null and CarWins.bonus(b) > 0 else ""), PixelSkin.C_GO)
	if Session.career != null:
		Kit.fact(state, "Worth", Career.fmt_money(Career.car_value(b)))
		if b.warranty_day >= Session.career.day:
			Kit.fact(state, "Warranty", "to day %d" % b.warranty_day, PixelSkin.C_GO)
	for h in b.honours:
		state.add_child(Kit.wrapped(RoadWeek.honour_text(h), PixelSkin.C_ACCENT))


## A car's nine figures, and what they mean on the strip.
func _figures(parent: Control, b: CarBuild) -> void:
	var st := CarStats.of(b)
	Kit.bars(parent, st.figures, CarStats.NAMES)
	parent.add_child(Kit.wrapped("%s, %d gear%s. 402 m in about %.1f s, top speed about %d km/h. The body takes %s Nm at the wheels." % [st.drive, st.gears, "" if st.gears == 1 else "s", st.et, roundi(Units.kmh(st.top)), Career.fmt_money(roundi(st.takes / 10.0) * 10).substr(1)], PixelSkin.C_DIM, PixelSkin.SMALL))
	var asks := Chassis.asks_for(b)
	if asks != "":
		parent.add_child(Kit.wrapped("Quick enough that a legal strip asks for a %s." % asks, PixelSkin.C_ACCENT, PixelSkin.SMALL))


func _wear_row(parent: Control, what: String, wear: float) -> HBoxContainer:
	var r := Kit.row(parent)
	r.add_child(Kit.fill(Kit.dim(what)))
	r.add_child(Meter.new(wear / 100.0, Meter.wear_colour(wear), 44))
	var l := Kit.strong("%d%%" % roundi(wear))
	l.custom_minimum_size.x = 20
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(l)
	return r


## One car in a list: its picture, its name and what is known of it. Returns the row, for its buttons.
func _car_row(parent: Control, d: Dictionary, title := "") -> HBoxContainer:
	var r := Kit.row(Kit.card(parent), 8)
	r.add_child(Kit.picture(CarThumb.texture(str(d.get("model", "")), Livery.from_dict(d.get("livery")), CarThumb.fit_of(d)[0], CarThumb.fit_of(d)[1]), Vector2(100, 36)))
	var b := CarSave.parse(d)
	var col := Kit.column(r, 0)
	if b == null:
		col.add_child(Kit.strong("?"))
		return r
	var known := car_line(d).split("  ", false)
	col.add_child(Kit.fill(Kit.strong(title + b.model.display_name)))
	col.add_child(Kit.wrapped(", ".join(known.slice(1)), PixelSkin.C_DIM, PixelSkin.SMALL))
	return r


func _stored_cars(box: VBoxContainer, c: Career) -> void:
	if c.cars.is_empty():
		Kit.card(box).add_child(Kit.wrapped("Only the car you drive is here. There is room for %d more: try the junkyard, the used car lot or the dealership." % (c.bays() - 1), PixelSkin.C_DIM))
	for i in c.cars.size():
		var r := _car_row(box, c.cars[i])
		Kit.ask(Kit.button(r, "Sell " + Career.fmt_money(Career.car_sell_price(CarSave.parse(c.cars[i]))), sell_car.bind(i)), "Sell it? Press again", sell_car.bind(i))
		Kit.button(r, "Drive", drive_car.bind(i), true)


## The dealer: every model new, with what it does and what new means.
func _dealer(box: VBoxContainer, c: Career) -> void:
	var cols := Kit.row(box, 6)
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(168, 206)
	cols.add_child(list)
	var card := Kit.card(cols)
	var models := CarCatalog.all()
	var chosen := 0
	for i in models.size():
		list.add_item("%s   %s" % [models[i].display_name, Career.fmt_money(Career.new_car_price(models[i]))])
		list.set_item_metadata(i, models[i].id)
		if models[i].id == _dealer_model:
			chosen = i
	var show_model := func(i: int) -> void:
		_dealer_model = list.get_item_metadata(i)
		_dealer_card(card, CarCatalog.get_model(_dealer_model), c)
	list.item_selected.connect(show_model)
	list.select(chosen)
	show_model.call(chosen)
	list.ensure_current_is_visible.call_deferred()


func _dealer_card(card: VBoxContainer, m: CarModel, c: Career) -> void:
	for ch in card.get_children():
		card.remove_child(ch)
		ch.queue_free()
	card.add_child(Kit.picture(CarThumb.texture(m.id), Vector2(140, 46)))
	card.add_child(Kit.text(m.display_name, PixelSkin.C_TEXT, PixelSkin.TITLE, "head"))
	var s := CarBuild.brand_new(m).to_spec()
	card.add_child(Kit.wrapped("%s, %s. %d hp, %d kg." % [m.category, EngineVoice.title(m.id), roundi(Dyno.run(s).peak_hp), roundi(s.mass_kg)], PixelSkin.C_DIM))
	_figures(card, CarBuild.brand_new(m))
	card.add_child(Kit.wrapped("New: full power, parts wear 20%% slower, %d-day warranty on factory parts." % Career.WARRANTY_DAYS, PixelSkin.C_DIM))
	var price := Career.new_car_price(m)
	var buy := Kit.button(card, "Buy new %s" % Career.fmt_money(price), _buy_from_dealer.bind(m.id), true)
	if price > c.money:
		buy.disabled = true
		card.add_child(Kit.text("You need %s more" % Career.fmt_money(price - c.money), PixelSkin.C_BAD))
	elif not c.has_free_bay():
		buy.disabled = true
		card.add_child(Kit.wrapped("Your garage is full. Sell a car, or buy a bay in the speed shop.", PixelSkin.C_BAD))


func _sandbox_cars(box: VBoxContainer) -> void:
	var pick := Kit.row(box)
	pick.add_child(Kit.text("Take a car that is"))
	var cond := OptionButton.new()
	for o in [["new", "New"], ["used", "Used (90,000 km)"], ["worn", "Worn out (220,000 km)"]]:
		cond.add_item(o[1])
		cond.set_item_metadata(cond.item_count - 1, o[0])
		if o[0] == sandbox_condition:
			cond.select(cond.item_count - 1)
	cond.item_selected.connect(func(i): sandbox_condition = cond.get_item_metadata(i))
	pick.add_child(cond)
	pick.add_child(Kit.dim("with factory parts"))
	for kind in CarCatalog.CATEGORIES:
		box.add_child(Kit.heading(kind))
		var flow := HFlowContainer.new()
		box.add_child(flow)
		for m in CarCatalog.in_category(kind):
			var b := Kit.button(flow, m.display_name, pick_model.bind(m.id))
			b.icon = CarThumb.texture(m.id)
			b.expand_icon = true
			b.custom_minimum_size = Vector2(124, 58)
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if m.id == Session.build.model.id:
				b.add_theme_stylebox_override("normal", PixelSkin.button_box("pressed"))


# --- parts screen -------------------------------------------------------------------

func _build_parts_panel() -> void:
	var p := _panel("parts")
	_slot_select = ItemList.new()
	_slot_select.size = Vector2(112, AREA.size.y)
	_slot_select.add_theme_constant_override("v_separation", 0)  # all of them in view
	for slot in PartText.ORDER:
		_slot_select.add_item(PartText.slot(slot))
	_slot_select.select(0)
	_slot_select.item_selected.connect(func(_i): _part_list.deselect_all(); _reason.text = ""; _refresh())
	p.add_child(_slot_select)
	_installed = Kit.fill(Kit.heading(""))
	_installed.position = Vector2(118, 0)
	_installed.size = Vector2(274, 14)
	p.add_child(_installed)
	_part_list = ItemList.new()
	_part_list.position = Vector2(118, 21)
	_part_list.size = Vector2(274, 129)
	_part_list.fixed_icon_size = Vector2i(28, 24)
	_part_list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS  # cut with "...", and said whole under the list
	_part_list.item_selected.connect(func(_i): _refresh_part_info())
	p.add_child(_part_list)
	_part_info = Kit.wrapped("", PixelSkin.C_TEXT, PixelSkin.SMALL)
	_part_info.position = Vector2(118, 152)  # five lines, as Portuguese needs
	_part_info.size = Vector2(274, 48)
	p.add_child(_part_info)
	var row := Kit.row(p)
	row.position = Vector2(118, 204)
	row.size = Vector2(274, 16)
	_line_select = _line_picker(row)
	_line_hint = Kit.fill(Kit.dim(""))
	row.add_child(_line_hint)
	var acts := Kit.row(p)
	acts.position = Vector2(118, 224)
	acts.size = Vector2(274, 16)
	_fit_button = Kit.button(acts, "Fit this part", _install_selected, true)
	_remove_button = Kit.button(acts, "Take off", func(): remove_slot(_current_slot()))
	_reason = Kit.fill(Kit.text("", PixelSkin.C_BAD))
	acts.add_child(_reason)


func _current_slot() -> String:
	var sel := _slot_select.get_selected_items()
	return PartText.ORDER[sel[0] if not sel.is_empty() else 0]


## Opens the drawer of a slot.
func show_slot(slot: String) -> void:
	_slot_select.select(maxi(0, PartText.ORDER.find(slot)))


func _refresh_parts() -> void:
	var slot := _current_slot()
	var current: Part = Session.build.parts.get(slot)
	_installed.text = "%s: %s" % [PartText.slot(slot), "nothing fitted" if current == null else _fitted_name(slot)]
	for i in PartText.ORDER.size():
		var there := Session.build.parts.has(PartText.ORDER[i])
		var later := Steps.later(Session.career, PartText.ORDER[i])
		_slot_select.set_item_disabled(i, later != "")
		if later != "":
			_slot_select.set_item_text(i, PartText.slot(PartText.ORDER[i]) + " (later)")
		else:
			_slot_select.set_item_text(i, PartText.slot(PartText.ORDER[i]) if there else "%s: none" % PartText.slot(PartText.ORDER[i]))
		_slot_select.set_item_custom_fg_color(i, PixelSkin.C_TEXT if there else Color("7b8394"))
	var sel := _part_list.get_selected_items()
	var chosen: Dictionary = _part_list.get_item_metadata(sel[0]) if not sel.is_empty() else {}
	_part_list.clear()
	for row in part_rows(slot):
		var i := _part_list.add_item(row.text, ArtLibrary.part(row.id))
		_part_list.set_item_metadata(i, row)
		if row.text.begins_with("Fitted"):
			_part_list.set_item_custom_fg_color(i, PixelSkin.C_GO)
		elif row.inv >= 0:
			_part_list.set_item_custom_fg_color(i, PixelSkin.C_ACCENT)
		elif Session.career != null:
			_part_list.set_item_custom_fg_color(i, PixelSkin.C_DIM)
		if row.id == chosen.get("id") and row.inv == chosen.get("inv"):
			_part_list.select(i)
	_line_select.visible = Session.career == null
	_line_select.select(PartLine.ORDER.find(shop_line))
	_line_hint.text = "Brand: " + PartLine.get_line(shop_line).blurb if Session.career == null else "Only what is in the boot." if Session.career.on_road() else "You can fit parts you own. Buy more in the speed shop."
	_remove_button.visible = CarBuild.OPTIONAL_SLOTS.has(slot)
	_remove_button.disabled = current == null
	_remove_button.text = "Take off" if current == null or Session.career == null else "Take off, %s" % _hours(Session.career.fit_hours(current) * 0.5)
	_refresh_part_info()


# --- tune screen --------------------------------------------------------------------
const TUNE_GROUPS := [["Engine", ["afr", "ignition_adv_deg", "boost_psi", "launch_rpm", "shift_light_rpm", "rev_limiter_rpm"]],
	["Chassis", ["tyre_pressure_psi", "ballast_kg", "front_shock", "rear_shock"]], ["Gearing", ["final_drive", "gear_1", "gear_2", "gear_3", "gear_4", "gear_5", "gear_6"]],
	["Nitrous", ["nos_jet_1", "nos_from_1", "nos_jet_2", "nos_from_2", "nos_jet_3", "nos_from_3"]]]
## What a setting is called, and its unit.
const TUNE_NAMES := {"afr": ["Air / fuel", ""], "ignition_adv_deg": ["Ignition advance", "°"], "boost_psi": ["Boost", "bar"], "launch_rpm": ["Launch at", "rpm"],
	"shift_light_rpm": ["Shift light", "rpm"], "rev_limiter_rpm": ["Rev limiter", "rpm"], "tyre_pressure_psi": ["Tyres (0 = best)", "bar"], "ballast_kg": ["Ballast", "kg"],
	"front_shock": ["Front shock", ""], "rear_shock": ["Rear shock", ""], "final_drive": ["Final drive", ""]}


## What a setting does, said under the page while you stand on it or point at it.
const TUNE_HELP := {"afr": "Air / fuel: lower is more fuel, which is cooler and safer. Higher gives power up to a point, then it knocks.",
	"ignition_adv_deg": "Ignition advance: an earlier spark gives power until the engine knocks. The dyno shows where that is.",
	"boost_psi": "Boost: more power, more heat. The last fifth is what makes an engine knock and a turbo fail.",
	"launch_rpm": "Launch at: too low and the engine bogs down, too high and the tyres spin.",
	"shift_light_rpm": "Shift light: where the lamp lights. Best a little after the highest point of the power curve.",
	"rev_limiter_rpm": "Rev limiter: the engine goes no further. Sitting on it wears the engine out.",
	"tyre_pressure_psi": "Tyres: 0 is the best pressure for these tyres. Anything else costs grip.",
	"ballast_kg": "Ballast: weight in the boot. More grip on the rear wheels, and more to move.",
	"front_shock": "Front shock: higher moves more weight to the rear when you leave, and the car is harder to hold.",
	"rear_shock": "Rear shock: higher moves more weight to the rear when you leave, and the car is harder to hold.",
	"final_drive": "Final drive: a higher number pulls harder and runs out of revs sooner. Cross the line near the top of your last gear.",
	"gear": "A higher number pulls harder and ends sooner. Small steps between the gears keep the engine where it is strong.",
	"nos_jet": "Nitrous: the power this stage adds. More than the engine block takes will break it.",
	"nos_from": "Nitrous: the gear this stage starts in. In first it often only spins the tyres."}
const TUNE_HELP_START := "Stand on a number and you read here what it does. The usual settings are never bad."
var _tune_help: Label


func _tell_tune(field: String) -> void:
	_tune_help.text = TUNE_HELP.get(field, TUNE_HELP.get(field.rstrip("_0123456789"), TUNE_HELP_START))


func _build_tune_panel() -> void:
	_paged("tune", [["main", "Settings"], ["advanced", "Advanced"]])
	_pages.tune["foot"] = {"main": 24.0}
	_tune_help = Kit.wrapped(TUNE_HELP_START, PixelSkin.C_DIM)
	_tune_help.position = Vector2(2, AREA.size.y - 22)
	_tune_help.size = Vector2(AREA.size.x - 6, 22)
	_panels.tune.add_child(_tune_help)
	_advanced = AdvancedPage.new(self, _pages.tune.boxes.advanced)
	_tune_box = _pages.tune.boxes.main
	var cols := Kit.row(_tune_box)
	var sides := [Kit.column(cols, 4), Kit.column(cols, 4)]
	var limits := {}
	for f in SCALAR_FIELDS:
		limits[f[0]] = [f[2], f[3], f[4]]
	for i in 6:
		limits["gear_%d" % (i + 1)] = [0.5, 4.5, 0.01]
	for i in 3:
		limits["nos_jet_%d" % (i + 1)] = [0.0, 175.0, 5.0]
		limits["nos_from_%d" % (i + 1)] = [1.0, 6.0, 1.0]
	for g in TUNE_GROUPS.size():
		var card := Kit.card(sides[0 if g < 2 else 1], TUNE_GROUPS[g][0], 2)
		if TUNE_GROUPS[g][0] == "Nitrous":
			_no_nos = Kit.wrapped("No nitrous fitted.", PixelSkin.C_DIM)
			card.add_child(_no_nos)
		for f in TUNE_GROUPS[g][1]:
			_add_spin(card, f, limits[f][0], limits[f][1], limits[f][2])


## Pressures are kept in psi and shown in bar.
static func _shown(field: String) -> float:
	return Units.BAR_PER_PSI if field.ends_with("_psi") else 1.0


static func _times(a: PackedFloat32Array, by: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for v in a:
		out.append(v * by)
	return out


func _add_spin(parent: Control, field: String, lo: float, hi: float, step: float) -> void:
	var name_unit: Array = TUNE_NAMES.get(field, ["", ""])
	if field.begins_with("gear_"):
		name_unit = ["Gear " + field.right(1), ""]
	elif field.begins_with("nos_jet"):
		name_unit = ["Stage %s" % field.right(1), "hp"]
	elif field.begins_with("nos_from"):
		name_unit = ["  from gear", ""]
	var row := Kit.row(parent)
	row.add_child(Kit.fill(Kit.text(name_unit[0])))
	var sb := SpinBox.new()
	var by := _shown(field)
	sb.min_value = lo * by
	sb.max_value = hi if by == 1.0 else snappedf(hi * by, 0.05)
	sb.step = step if by == 1.0 else 0.05
	sb.suffix = name_unit[1]
	sb.custom_minimum_size = Vector2(82, 0)
	sb.value_changed.connect(func(v):
		if not _refreshing:
			set_tune(field, v / by))
	row.add_child(sb)
	row.mouse_entered.connect(_tell_tune.bind(field))
	sb.mouse_entered.connect(_tell_tune.bind(field))
	sb.get_line_edit().mouse_entered.connect(_tell_tune.bind(field))
	sb.get_line_edit().focus_entered.connect(_tell_tune.bind(field))
	sb.get_line_edit().accessibility_name = Lang.t(name_unit[0])
	_spins[field] = sb


func _refresh_tune() -> void:
	_tune_help.visible = _pages.tune.now == "main"
	_advanced.refresh()
	var t := Session.build.clamped_tune()
	for f in SCALAR_FIELDS:
		_spins[f[0]].set_value_no_signal(float(t.get(f[0])) * _shown(f[0]))
	_spins["boost_psi"].get_parent().visible = Session.build.parts.has("power_adder")
	_spins["launch_rpm"].get_parent().visible = t.stall_rpm <= 0.0  # an automatic leaves at its stall speed
	for i in 6:
		var sb: SpinBox = _spins["gear_%d" % (i + 1)]
		sb.get_parent().visible = i < t.gear_ratios.size()
		if i < t.gear_ratios.size():
			sb.set_value_no_signal(t.gear_ratios[i])
	_no_nos.visible = t.nos_jets_hp.is_empty()
	for i in 3:
		var on := i < t.nos_jets_hp.size()
		_spins["nos_jet_%d" % (i + 1)].get_parent().visible = on
		_spins["nos_from_%d" % (i + 1)].get_parent().visible = on
		if on:
			_spins["nos_jet_%d" % (i + 1)].set_value_no_signal(t.nos_jets_hp[i])
			_spins["nos_from_%d" % (i + 1)].set_value_no_signal(t.nos_stage_from_gear[i])


# --- dyno and run log ------------------------------------------------------------------

func _build_dyno_panel() -> void:
	_paged("dyno", [["main", "Dyno"], ["notebook", "Notebook"]])
	_notebook = NotebookPage.new(self, _pages.dyno.boxes.notebook)
	var p := Control.new()
	p.custom_minimum_size = Vector2(AREA.size.x - 3, AREA.size.y - 20)
	_pages.dyno.boxes.main.add_child(p)
	_dyno_figures = Kit.row(p, 10)
	_dyno_figures.size = Vector2(300, 28)
	_nos_check = CheckBox.new()
	_nos_check.text = "With nitrous"
	_nos_check.position = Vector2(316, 6)
	_nos_check.toggled.connect(func(_on): _refresh(); _dyno_graph.sweep())
	p.add_child(_nos_check)
	_dyno_graph = GraphView.new()
	_dyno_graph.position = Vector2(0, 32)
	_dyno_graph.size = p.custom_minimum_size - Vector2(0, 32)
	_dyno_graph.x_unit = "rpm"
	p.add_child(_dyno_graph)
	_dyno_peaks = Kit.wrapped("", PixelSkin.C_DIM)
	_dyno_peaks.position = Vector2(8, 40)
	_dyno_peaks.size = Vector2(AREA.size.x - 16, 20)
	p.add_child(_dyno_peaks)


func _refresh_dyno() -> void:
	_notebook.refresh()
	Kit.clear(_dyno_figures)
	if Session.career != null and not Session.career.has_tool("dyno"):
		_dyno_graph.set_series([] as Array[Dictionary])
		_dyno_peaks.text = "You have no dyno. The speed shop sells one for %s.%s" % [Career.fmt_money(Career.TOOLS.dyno), "\n" + _dyno_said if _dyno_said != "" else ""]
		Kit.button(_dyno_figures, "Rent one for an hour, %s: it finds the best mixture and ignition" % Career.fmt_money(Career.DYNO_RENT), dyno_tune, true)
		return
	var d := dyno_result()
	var series: Array[Dictionary] = [
		{"x": d.rpm, "y": d.power_hp, "color": C_POWER, "label": "Power, hp"},
		{"x": d.rpm, "y": d.torque_nm, "color": C_TORQUE, "label": "Torque, Nm"},
	]
	_dyno_graph.set_series(series)
	_dyno_peaks.text = ""
	var tonight: float = Dyno.run(Session.tonight().apply(Session.build.to_spec()), _nos_check.button_pressed).peak_hp
	Kit.figure(_dyno_figures, "%d hp" % roundi(d.peak_hp), "at %d rpm" % int(d.peak_hp_rpm), C_POWER)
	Kit.figure(_dyno_figures, "%d Nm" % roundi(d.peak_torque_nm), "at %d rpm" % int(d.peak_torque_rpm), C_TORQUE)
	Kit.figure(_dyno_figures, "%d hp" % roundi(tonight), "in tonight's air")
	_dyno_peaks.text = Knock.words(Session.tonight().apply(Session.build.to_spec()).knock_room) + ("\n" + _dyno_said if _dyno_said != "" else "")
	Kit.button(_dyno_figures, "Best mixture and ignition, %s" % _hours(Career.DYNO_HOURS), dyno_tune)


## What the dyno said last.
var _dyno_said := ""


## An hour on the dyno: it finds where this engine makes its best power, and sets mixture and ignition there. Without a dyno of
## your own you rent one for that hour.
func dyno_tune() -> String:
	var c := Session.career
	var rent := Career.DYNO_RENT if c != null and not c.has_tool("dyno") else 0
	var why := Session.can_work(Career.DYNO_HOURS, rent)
	if why != "":
		_dyno_said = why + "."
		_refresh()
		return why
	var b := Session.build
	b.tune.afr = b.best_afr()
	b.tune.ignition_adv_deg = b.best_adv()
	b.apply_clamp()
	Session.charge(rent, Career.DYNO_HOURS, "Hired the dyno for an hour" if rent > 0 else "")
	_dyno_said = "Best power at a mixture of %.1f and %+.0f° of ignition. Both are set." % [b.tune.afr, b.tune.ignition_adv_deg]
	_refresh()
	return ""


func _build_log_panel() -> void:
	var p := _panel("log")
	_log_graph = GraphView.new()
	_log_graph.size = Vector2(AREA.size.x, AREA.size.y - 34)
	_log_graph.x_unit = "s"
	p.add_child(_log_graph)
	var foot := VBoxContainer.new()
	foot.position = Vector2(2, AREA.size.y - 31)
	foot.size = Vector2(AREA.size.x - 4, 20)
	foot.add_theme_constant_override("separation", 1)
	p.add_child(foot)
	_log_label = Kit.text("")
	foot.add_child(_log_label)
	var keys := Kit.row(foot, 12)
	for k in [["Wheelspin", Color(1, 0.6, 0.1)], ["Nitrous on", Color(0.3, 0.6, 1)], ["Front wheels up", Color(0.3, 1, 0.4)]]:
		var r := Kit.row(keys, 3)
		var dot := ColorRect.new()
		dot.color = k[1].darkened(0.2)
		dot.custom_minimum_size = Vector2(6, 6)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(dot)
		r.add_child(Kit.dim(k[0], PixelSkin.SMALL))


# --- service screen -------------------------------------------------------------------
const TEST_USES := {"inspect": "Look and listen", "compression": "Engine block, heads, cams", "multimeter": "Ignition, pump relay, nitrous", "scan": "Injectors and sensors", "dyno": "Is power missing?"}


func _build_service_panel() -> void:
	var p := _panel("service")
	_service_box = _page(p, Rect2(0, 0, 246, AREA.size.y))
	var col := VBoxContainer.new()
	col.position = Vector2(252, 0)
	col.size = Vector2(AREA.size.x - 252, 10)
	p.add_child(col)
	var find := Kit.card(col, "Find a fault", 2)
	for kind in SERVICE_TESTS:
		var t: Array = SERVICE_TESTS[kind]
		var b := Kit.button(find, "%s  %s, %.1f h" % [t[2], "free" if t[0] == 0 else "$%d" % t[0], t[1]], func(): run_test(kind))
		b.tooltip_text = TEST_USES[kind]
		_test_buttons[kind] = b
	var said := Kit.card(col, "Result", 2)
	_service_result = Kit.wrapped("Run a test to look for hidden faults.", PixelSkin.C_DIM)
	said.add_child(_service_result)


func _refresh_service() -> void:
	Kit.clear(_service_box)
	var b := Session.build
	var away := _away()  # no new parts out there, and your own instruments or none
	for kind in _test_buttons:
		var t: Array = SERVICE_TESTS[kind]
		_test_buttons[kind].text = "%s  %s, %.1f h" % [t[2], "free" if t[0] == 0 or away else "$%d" % t[0], t[1]]
		_test_buttons[kind].disabled = away and kind != "inspect" and (kind == "dyno" or not RoadWeek.has_kit(Session.career, "meter"))
	for f in b.faults:
		var fault := FaultCatalog.get_fault(f.id)
		if f.diagnosed and b.parts.has(fault.slot):
			var card := Kit.card(_service_box, "", 2)
			card.add_child(Kit.fill(Kit.strong(fault.display_name, PixelSkin.C_BAD)))
			if away:
				_road.fault_row(card, fault)
				continue
			var fix := Kit.row(card)
			if f.id == Mishap.PLUG_FAULT:
				fix.add_child(Kit.wrapped("Cleaning is enough. Too much fuel does it: see the mixture under Tune.", PixelSkin.C_DIM))
				Kit.button(fix, "Clean it, $%d, %s" % [Mishap.PLUGS_PRICE, _hours(Mishap.PLUGS_HOURS)], func(): _say_service(clean_plugs()), true)
				continue
			fix.add_child(Kit.wrapped("%s: a new one fixes it." % PartText.slot(fault.slot), PixelSkin.C_DIM))
			var fix_it := Kit.button(fix, "Fix, " + _replace_price(fault.slot), func(): _say_service(replace_part(fault.slot)), true)
			_ask_if_long(fix_it, _replace_hours(fault.slot), func(): _say_service(replace_part(fault.slot)))
			if Mishap.patchable(b).has(fault.slot) and f.id in [Mishap.ENGINE_FAULT, Mishap.AXLE_FAULT]:
				var old := Kit.row(card)
				old.add_child(Kit.wrapped("Or used pieces from the junkyard. They won't last.", PixelSkin.C_DIM))
				Kit.button(old, "Patch it up, $%d, %s" % [Mishap.patch_price(Session.career.money) if Session.career != null else 0, _hours(Mishap.PATCH_HOURS)], func(): _say_service(patch_part(fault.slot)))
	if not b.model.is_electric():
		Plugs.show(Kit.card(_service_box, "Spark plugs after the last run", 2), b.plugs, PixelSkin.FONT_SIZE)
	_show_risks(b)
	var list := Kit.card(_service_box, "", 2)
	var head := Kit.row(list)
	head.add_child(Kit.fill(Kit.heading("Wear")))
	if not away:
		var all := repair_all_cost()
		if int(all[2]) > 0:
			var every := Kit.button(list, "Repair all %d worn parts, %s, %s" % [all[2], Career.fmt_money(int(all[0])), _hours(float(all[1]))], func(): _say_service(repair_all()))
			every.tooltip_text = "One long job: when it takes more than today, the car stays in pieces until it is done"
			_ask_if_long(every, float(all[1]), func(): _say_service(repair_all()))
		list.add_child(Kit.wrapped("Repair: cheaper, keeps a little wear, faults stay. Replace: a new part, faults gone. Tyres can only be replaced. Work that doesn't fit in today goes on in the mornings after, with the car in pieces.", PixelSkin.C_DIM, PixelSkin.SMALL))
	for slot in Part.SLOTS:
		if not b.parts.has(slot):
			continue
		var wear := float(b.wear.get(slot, 0.0))
		_wear_row(list, PartText.slot(slot), wear)
		if away or wear < 1.0:
			continue
		var two := Kit.row(list)
		two.add_child(Kit.fill(Kit.dim("")))
		if Repair.worn(b.parts[slot], wear) and _known_fault(slot):
			two.add_child(Kit.dim("Faulty: only a new one mends it", PixelSkin.SMALL))
		elif Repair.worn(b.parts[slot], wear):
			var fix := Kit.button(two, "Repair " + _repair_price(slot), func(): _say_service(repair_part(slot)))
			fix.tooltip_text = "Repair the %s: most of the wear goes, faults stay" % _fitted_name(slot)
			_ask_if_long(fix, Repair.hours(b.parts[slot], wear, Session.career), func(): _say_service(repair_part(slot)))
		var re := Kit.button(two, "Replace " + _replace_price(slot), func(): _say_service(replace_part(slot)))
		re.tooltip_text = "A new %s" % _fitted_name(slot)
		_ask_if_long(re, _replace_hours(slot), func(): _say_service(replace_part(slot)))
	if b.shell >= 1.0:
		var body := Kit.card(_service_box, "", 2)
		var br := _wear_row(body, "Tired body shell", b.shell)
		if not away:
			var weld := Kit.button(br, "Weld it up, %s, %s" % [Career.fmt_money(Chassis.mend_price(b)), _hours(_mend_hours())], func(): _say_service(mend_shell()))
			_ask_if_long(weld, _mend_hours(), func(): _say_service(mend_shell()))
		body.add_child(Kit.wrapped("A tired shell takes less torque: %d%% less now. A stiffer chassis keeps it from happening again." % roundi(Chassis.TIRED_LOSS * b.shell), PixelSkin.C_DIM, PixelSkin.SMALL))
	if Session.career == null:
		_service_box.add_child(Kit.dim("Workshop so far: $%d and %.1f h" % [Session.workshop_money, Session.workshop_hours], PixelSkin.SMALL))


## What is likeliest to break on the next run, the worst three.
func _show_risks(b: CarBuild) -> void:
	if Mishap.share() <= 0.0:
		return
	var card := Kit.card(_service_box, "What may break next", 2)
	var night := Session.tonight()
	var s := night.apply(b.to_spec())
	var all := Mishap.chances(b, s, {"air": night.air_c})
	var near := all.keys().filter(func(k): return all[k] >= Mishap.TELL_FROM)
	near.sort_custom(func(x, y): return all[x] > all[y])
	for k in near.slice(0, 3):
		Kit.fact(card, Mishap.named(Mishap.MAY[k], s), Mishap.odds_text(all[k]), PixelSkin.C_BAD if all[k] >= Mishap.SIGN_FROM else PixelSkin.C_TEXT)
	if near.is_empty():
		card.add_child(Kit.dim("Nothing is close to breaking."))


## What a new part in a slot costs: "$150, 1 h".
func _replace_price(slot: String) -> String:
	var p: Part = Session.build.parts[slot]
	return "%s, %s" % ["free" if Session.under_warranty(slot) else Career.fmt_money(Career.renew_cost(p, Session.build.line_of(slot), Session.build.model)), _hours(_replace_hours(slot))]


func _replace_hours(slot: String) -> float:
	var p: Part = Session.build.parts[slot]
	return Session.career.fit_hours(p) if Session.career != null else maxf(0.5, Repair.labour_hours(p))


## Whether a slot has a fault that has been found: a repair leaves it, only a new part mends it.
func _known_fault(slot: String) -> bool:
	return Session.build.faults.any(func(f): return f.get("diagnosed", false) and FaultCatalog.get_fault(f.id) != null and FaultCatalog.get_fault(f.id).slot == slot)


## What repairing a slot costs: "$22, 2.5 h".
func _repair_price(slot: String) -> String:
	var b := Session.build
	var p: Part = b.parts[slot]
	var wear := float(b.wear.get(slot, 0.0))
	return "%s, %s" % [Career.fmt_money(Repair.price(p, b.line_of(slot), wear, b.model)), _hours(Repair.hours(p, wear, Session.career))]


static func _hours(h: float) -> String:
	return "%d h" % roundi(h) if absf(h - roundf(h)) < 0.05 else "%.1f h" % h


## A refusal is said where the results go (what worked has already been said there).
func _say_service(answer: String) -> void:
	if not ["Replaced", "Repaired", "Welded", "Patched", "Cleaned"].any(func(w): return answer.begins_with(w)):
		_set_service_result([answer] as Array[String])


func _set_service_result(lines: Array[String]) -> void:
	if _service_result != null:
		_service_result.text = "\n".join(lines)
		_service_result.add_theme_color_override("font_color", PixelSkin.C_TEXT)
	_refresh()


# --- shop screen ------------------------------------------------------------------------

## A part that is used, for sale or in storage: picture, name, wear. Returns the row, for its button.
func _part_row(parent: Control, item: Dictionary) -> HBoxContainer:
	var p := PartCatalog.get_part(item.part)
	var r := Kit.row(Kit.card(parent), 8)
	r.add_child(Kit.picture(ArtLibrary.part(item.part), Vector2(30, 26)))
	var col := Kit.column(r, 0)
	col.add_child(Kit.fill(Kit.strong(_item_name(item))))
	var fits := "" if p.fits_car(Session.build.model) else "Not for this car. "
	col.add_child(Kit.fill(Kit.dim("%s%s: %s" % [fits, PartText.slot(p.slot), PartText.effects(p)], PixelSkin.SMALL)))
	r.add_child(Meter.new(float(item.wear) / 100.0, Meter.wear_colour(float(item.wear)), 30))
	r.add_child(Kit.dim("%d%% worn" % roundi(item.wear)))
	return r


## New parts with where they go and their price in the picked line.
func shop_part_labels() -> Array[String]:
	var out: Array[String] = []
	for part in _shop_parts():
		out.append("%s   %s   %s" % [part.display_name, PartText.slot(part.slot), Career.fmt_money(_shop_price(part, shop_line))])
	return out


## What the shop sells for this car, place by place.
func _shop_parts() -> Array[Part]:
	var out: Array[Part] = []
	for slot in Part.SLOTS:
		for part in PartCatalog.for_car(slot, Session.build.model):
			if part.price > 0 and Steps.has(Session.career, slot):
				out.append(part)
	return out


# --- jobs screen -------------------------------------------------------------------------

func _build_jobs_panel() -> void:
	_jobs_box = _page(_panel("jobs"), Rect2(0, 0, AREA.size.x, AREA.size.y))


## What each test looks at, in a line.
static func _tests_text() -> String:
	var out: Array[String] = []
	for kind in SERVICE_TESTS:
		out.append("%s: %s" % [SERVICE_TESTS[kind][2], {"inspect": "tyres, clutch, axle, turbo"}.get(kind, TEST_USES[kind].to_lower())])
	return ". ".join(out)


## The work on a customer's car, in the order it is done.
func _job_steps(card: VBoxContainer, j: Dictionary) -> void:
	var one := Kit.row(card)
	var l1 := Kit.strong("1. Find it", PixelSkin.C_GO if j.diagnosed else PixelSkin.C_ACCENT)
	l1.custom_minimum_size.x = 56
	one.add_child(l1)
	if j.diagnosed:
		var f := FaultCatalog.get_fault(j.fault)
		one.add_child(Kit.wrapped("%s, in the %s" % [f.display_name, PartText.slot(f.slot).to_lower()]))
	else:
		var tests := HFlowContainer.new()
		tests.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		one.add_child(tests)
		for kind in Career.JOB_TEST_HOURS:
			Kit.button(tests, "%s %.1f h" % [SERVICE_TESTS[kind][2], Career.JOB_TEST_HOURS[kind]], job_test.bind(j.id, kind)).tooltip_text = TEST_USES[kind]
		card.add_child(Kit.wrapped(_tests_text(), PixelSkin.C_DIM, PixelSkin.SMALL))
	var two := Kit.row(card)
	var l2 := Kit.strong("2. Fix it", PixelSkin.C_GO if j.fixed else PixelSkin.C_ACCENT)
	l2.custom_minimum_size.x = 56
	two.add_child(l2)
	if j.fixed:
		two.add_child(Kit.text("Done"))
	else:
		var slots: Array = (load(Career.STOCK_MODEL) as CarModel).stock_parts.keys()
		var pick := OptionButton.new()
		for slot in slots:
			pick.add_item(PartText.slot(slot))
		if j.diagnosed:
			pick.select(slots.find(FaultCatalog.get_fault(j.fault).slot))
		two.add_child(pick)
		Kit.button(two, "Fit a new one, $%d (they pay for the right one), %.1f h" % [Career.JOB_PART_COST, Career.JOB_REPLACE_HOURS], func(): job_replace(j.id, slots[maxi(pick.selected, 0)]), j.diagnosed)
	var three := Kit.row(card)
	var l3 := Kit.strong("3. Get paid", PixelSkin.C_ACCENT)
	l3.custom_minimum_size.x = 56
	three.add_child(l3)
	var back := Kit.button(three, "Hand the car back", deliver_job.bind(j.id), j.fixed)
	if not j.fixed:
		Kit.ask(back, "Not fixed: no pay. Press again", deliver_job.bind(j.id))
	if not j.fixed:
		three.add_child(Kit.dim("Not fixed yet: no pay"))


# --- team screen --------------------------------------------------------------------------

func _build_drivers_panel() -> void:
	_drivers_box = _paged("drivers", [["drivers", "Drivers"], ["staff", "Garage staff"], ["sponsors", "Sponsors"]])


func _refresh_drivers() -> void:
	var boxes: Dictionary = _pages.drivers.boxes
	for id in boxes:
		Kit.clear(boxes[id])
	var c := Session.career
	if c == null:
		boxes.drivers.add_child(Kit.wrapped(driver_lines()[0]))
		return
	for id in boxes:
		Kit.note(boxes[id], race_message)
		if Steps.later(c, id) != "":
			boxes[id].add_child(Kit.wrapped(Steps.later(c, id) + ".", PixelSkin.C_DIM))
	if Steps.later(c, "drivers") != "":
		return
	boxes.drivers.add_child(Kit.wrapped("A driver on your team can race your car for you. They take %d%% of the prize and leave if they lose too much." % roundi(Career.DRIVER_SHARE * 100.0), PixelSkin.C_DIM))
	for ct in c.contracts:
		var p := AiProfile.get_profile(ct.id)
		var r := _person_row(boxes.drivers, p, "On your team for %s a week" % Career.fmt_money(p.salary))
		r.add_child(Kit.dim("Loyalty"))
		r.add_child(Meter.new(float(ct.loyalty) / 100.0, PixelSkin.C_GO if ct.loyalty >= 50 else (PixelSkin.C_ACCENT if ct.loyalty >= Career.LOYALTY_QUIT else PixelSkin.C_BAD), 40))
		Kit.ask(Kit.button(r, "Release", fire_driver.bind(ct.id)), "Release them? Press again", fire_driver.bind(ct.id))
	boxes.drivers.add_child(Kit.heading("Looking for a team in " + WorldData.region(c.world.region).display_name))
	for p in AiProfile.for_region(c.world.region):
		if p.hireable and c.contract(p.id).is_empty():
			var need := 10 * p.skill
			var r := _person_row(boxes.drivers, p, "%s a week, wants reputation %d" % [Career.fmt_money(p.salary), need])
			Kit.button(r, "Sign", hire_driver.bind(p.id), true).disabled = c.reputation < need or c.contracts.size() >= Career.MAX_CONTRACTS
	boxes.staff.add_child(Kit.wrapped("Staff give you more hours in a day: %d now. Wages are paid with the weekly bills." % int(c.day_hours()), PixelSkin.C_DIM))
	for kind in Career.STAFF:
		var job: Dictionary = Career.STAFF[kind]
		var r := Kit.row(Kit.card(boxes.staff), 8)
		var col := Kit.column(r, 0)
		col.add_child(Kit.strong(kind.capitalize()))
		col.add_child(Kit.wrapped("+%d h a day for %s a week%s" % [int(job.hours), Career.fmt_money(job.wage), ", wants reputation %d" % job.rep if job.rep > 0 else ""], PixelSkin.C_DIM))
		if c.staff.has(kind):
			Kit.ask(Kit.button(r, "Let the %s go" % kind, fire_staff.bind(kind)), "Let them go? Press again", fire_staff.bind(kind))
		else:
			Kit.button(r, "Hire the %s" % kind, hire_staff.bind(kind), true).disabled = c.reputation < job.rep
	boxes.sponsors.add_child(Kit.wrapped("%d of %d signed. They pay every week you win enough races with their decal on the car. Your reputation is %d." % [c.deals.size(), Career.MAX_DEALS, c.reputation], PixelSkin.C_DIM))
	for s in Career.SPONSOR_DEALS:
		var terms: Dictionary = Career.SPONSOR_DEALS[s]
		var r := Kit.row(Kit.card(boxes.sponsors), 8)
		r.add_child(Kit.picture(_badge(s), Vector2(30, 26)))
		var col := Kit.column(r, 0)
		col.add_child(Kit.fill(Kit.strong(s)))
		var deal := c.deal(s)
		if not deal.is_empty():
			col.add_child(Kit.wrapped("%d of %d wins this week for %s" % [deal.wins, terms.wins, Career.fmt_money(terms.pay)], PixelSkin.C_GO if deal.wins >= terms.wins else PixelSkin.C_ACCENT))
			Kit.ask(Kit.button(r, "Drop " + s, drop_sponsor.bind(s)), "Drop them? Press again", drop_sponsor.bind(s))
		else:
			col.add_child(Kit.wrapped("%s a week for %d win%s, wants reputation %d" % [Career.fmt_money(terms.pay), terms.wins, "" if terms.wins == 1 else "s", terms.rep], PixelSkin.C_DIM))
			Kit.button(r, "Sign " + s, sign_sponsor.bind(s), true).disabled = c.reputation < terms.rep or c.deals.size() >= Career.MAX_DEALS


func _person_row(parent: Control, p: AiProfile, what: String) -> HBoxContainer:
	var r := Kit.row(Kit.card(parent), 8)
	r.add_child(Kit.picture(ArtLibrary.portrait(p.id), Vector2(26, 26)))
	var col := Kit.column(r, 0)
	col.add_child(Kit.fill(Kit.strong("%s, skill %s" % [p.display_name, Kit.of_five(p.skill)])))
	col.add_child(Kit.wrapped(what, PixelSkin.C_DIM))
	return r


# --- race screen ----------------------------------------------------------------------------

func _build_race_panel() -> void:
	var box := _page(_panel("race"), Rect2(0, 0, AREA.size.x, AREA.size.y))
	_race_notes = VBoxContainer.new()
	box.add_child(_race_notes)
	_raid_row = Kit.row(Kit.card(box))
	_raid_text = Kit.wrapped("", PixelSkin.C_BAD)
	_raid_row.add_child(_raid_text)
	_fine_button = Kit.button(_raid_row, "Pay the fine", raid_pay_fine)
	PixelSkin.make_primary(Kit.button(_raid_row, "Run for it", raid_run), PixelSkin.C_BAD)
	var where := Kit.row(Kit.card(box), 8)
	_venue_pic = Kit.picture(null)
	where.add_child(_venue_pic)
	var place := Kit.column(where, 3)
	var picks := Kit.row(place)
	_venue_pick = _narrow(OptionButton.new(), 88)
	_venue_pick.item_selected.connect(func(i): select_venue(_venue_pick.get_item_metadata(i)))
	picks.add_child(_venue_pick)
	_travel_pick = _narrow(OptionButton.new(), 62)
	picks.add_child(_travel_pick)
	_travel_button = Kit.button(picks, "Travel", func(): travel(_travel_pick.get_item_metadata(maxi(_travel_pick.selected, 0)) if _travel_pick.item_count > 0 else ""))
	_venue_text = Kit.wrapped("", PixelSkin.C_DIM)
	place.add_child(_venue_text)
	_night_box = VBoxContainer.new()
	_night_box.add_theme_constant_override("separation", 0)
	place.add_child(_night_box)
	_driver_row = Kit.row(picks)
	_driver_row.add_child(Kit.dim("Driver"))
	_driver_pick = _narrow(OptionButton.new(), 76)
	_driver_pick.item_selected.connect(func(i): set_driver(_driver_pick.get_item_metadata(i)))
	_driver_row.add_child(_driver_pick)
	_race_rows.clear()
	_build_duel(Kit.card(box))
	var grid := GridContainer.new()
	grid.columns = 3
	box.add_child(grid)
	_race_card(grid, "bracket", "Bracket", start_bracket)
	var dial := _race_card(grid, "dial_in", "Dial-in bracket", func(): start_dial_in(_dial_spin.value))
	var guess := Kit.row(dial)
	_dial_spin = SpinBox.new()
	_dial_spin.min_value = 2.0
	_dial_spin.max_value = 30.0
	_dial_spin.step = 0.01
	_dial_spin.value = 13.2
	_dial_spin.suffix = "s"
	guess.add_child(_dial_spin)
	Kit.button(guess, "Predict", func(): _dial_spin.value = snappedf(predicted_et() + RaceRules.DIAL_MARGIN, 0.01))
	_race_card(grid, "wide", "Street 8-wide", start_wide)
	_race_card(grid, "special", "Special", start_special)
	var test := _race_card(grid, "test", "Test pass", func(): start_race())
	Kit.button(Kit.row(test), "Race your best run", race_own_best)
	grid.move_child(test.get_parent(), 0)  # where to begin: nothing to lose
	_race_card(grid, "qualifying", "Friday qualifying", start_qualifying)
	_race_card(grid, "main_event", "Main event", start_main_event)
	_next_night = Kit.button(box, "Another night (new weather)", func(): next_night())
	_next_night.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


## One against one: who, for what, and their car.
func _build_duel(card: VBoxContainer) -> void:
	var r := Kit.row(card, 8)
	_rival_face = Kit.picture(null, Vector2(40, 46))
	r.add_child(_rival_face)
	_rival_car = Kit.picture(null, Vector2(78, 36))
	r.add_child(_rival_car)
	var col := Kit.column(r, 3)
	var picks := Kit.row(col)
	picks.add_child(Kit.heading("One against one"))
	_opponent = _narrow(OptionButton.new(), 84)
	_opponent.item_selected.connect(func(_i): _refresh_odds())
	picks.add_child(_opponent)
	_stake_pick = _narrow(OptionButton.new(), 50)
	for s in STAKES:
		_stake_pick.add_item(_stake_name(s))
	_stake_pick.item_selected.connect(func(i): set_stake(STAKES[i]))
	picks.add_child(_stake_pick)
	_rival_text = Kit.wrapped("", PixelSkin.C_DIM)
	col.add_child(_rival_text)
	_odds_label = Kit.wrapped("", PixelSkin.C_ACCENT)
	col.add_child(_odds_label)
	var go := Kit.button(r, "Race", func(): start_heads_up(_opponent.get_item_metadata(maxi(_opponent.selected, 0)) if _opponent.item_count > 0 else ""), true)
	_race_rows["heads_up"] = {"go": go, "what": Kit.wrapped("", PixelSkin.C_DIM), "card": card.get_parent()}
	col.add_child(_race_rows.heads_up.what)


## A kind of race: its name, what it costs and pays (or why not tonight), and the button. Returns its column.
func _race_card(parent: Control, kind: String, title: String, action: Callable) -> VBoxContainer:
	var card := Kit.card(parent, "", 2)
	var head := Kit.row(card)
	var name := Kit.fill(Kit.heading(title))
	head.add_child(name)
	var go := Kit.button(head, "Race" if kind != "test" else "Drive", action, true)
	var what := Kit.wrapped("", PixelSkin.C_DIM, PixelSkin.SMALL)
	card.add_child(what)
	_race_rows[kind] = {"go": go, "what": what, "card": card.get_parent(), "title": name}
	return card


## Why a kind of race can't be run here tonight, or "".
func _race_why(kind: String) -> String:
	var v := current_venue()
	var c := Session.career
	if v == null:
		return ""
	var wet := Session.tonight().wet
	match kind:
		"heads_up":
			if v.legal and wet:
				return "Rained out tonight. The street is open."
			if _opponent.item_count == 0:
				return "Nobody left to call out here."
		"test":
			if c != null and not v.legal:
				return "Only at the strip."
			if c != null and wet:
				return "Rained out tonight."
		"bracket", "dial_in":
			if c != null and not v.legal:
				return "Only at the strip."
			if c != null and c.bracket_tonight:
				return "One bracket a night. Come back tomorrow."
			if wet:
				return "Rained out tonight."
			if kind == "bracket" and c != null:
				return ClassNights.refusal(c, Session.build, v)
		"special":
			if not Session.underground:
				return "Not up here."
		"wide":
			if c != null and v.legal:
				return "Only on the street. Pick another place above."
			if c != null and c.bracket_tonight:
				return "One bracket a night. Come back tomorrow."
		"qualifying":
			if c != null:
				var no := c.qualifying_refusal(v.id)
				return no if no != "" else ("Rained out tonight." if wet else "")
		"main_event":
			if c != null:
				var no := c.main_event_refusal(v.id)
				return no if no != "" else ("Rained out tonight." if wet else "")
	return ""


## After the night's first event prizes are less (Career.later_pay): what the cards add to a prize, or "".
func _later_text() -> String:
	var c := Session.career
	if c == null or c.later_pay() >= 1.0:
		return ""
	return " (%d %%: event %d of the night)" % [roundi(c.later_pay() * 100.0), c.races_tonight + 1]


func _race_what(kind: String) -> String:
	var v := current_venue()
	var career := Session.career != null
	var fee := Career.fmt_money(RaceTerms.entry(kind, v))
	var rival: String = _opponent.get_item_metadata(_opponent.selected) if kind == "heads_up" and _opponent.selected >= 0 else ""
	var win := Career.fmt_money(RaceTerms.prize(Session.career, kind, v, 1, rival)) + _later_text()
	match kind:
		"special":
			if not Session.underground:
				return ""
			var special := Under.special(Session.career)
			var at := WorldData.venue(Under.special_venue(special))
			var pays := "Win %s." % Career.fmt_money(RaceTerms.prize(Session.career, special, at))
			if special == "speed_run":
				pays = ", ".join(Under.SPEEDS.map(func(s): return "%d km/h %s" % [s[0], Career.fmt_money(s[1])])) + "."
			return "%s Entry %s. %s" % [Under.SPECIAL_TEXT[special][1], Career.fmt_money(RaceTerms.entry(special, at)), pays]
		"heads_up":
			return "Entry %s, win %s%s." % [fee, win, " and their place, best of three" if v != null and v.legal and v.region != "finals" else ""] if career else "You choose who."
		"bracket":
			var tired := Session.career.purse_share(kind, v.id) if career and v != null else 1.0
			if career and ClassNights.tonight(Session.career, v) != "":
				return "%s Entry %s, win %s, the full purse." % [ClassNights.ALL[ClassNights.tonight(Session.career, v)].rule, fee, win]
			return "8 cars, lose and you're out." + (" Entry %s, win %s." % [fee, win] if career else "") + (" You won it lately: %d%% of the purse." % roundi(tired * 100.0) if tired < 1.0 else "")
		"dial_in":
			return "Run close to the time you call. Quicker than it loses." + (" Entry %s, win %s." % [fee, win] if career else "")
		"wide":
			return "8 cars at once." + (" Entry %s, win %s." % [fee, win] if career else "")
		"test":
			return "Alone on the track." + (" %s for 3 passes. Learn the car here." % fee if career else "")
		"qualifying":
			return "Earn a place in the main event. Entry %s." % fee
		"main_event":
			return "The best 8. Win %s, second %s." % [win, Career.fmt_money(RaceTerms.prize(Session.career, kind, v, 2))]
	return ""


func _refresh_race() -> void:
	var c := Session.career
	var v := current_venue()
	Kit.clear(_race_notes)
	Kit.note(_race_notes, race_message, _is_good(race_message))
	var raid := c != null and not c.pending_raid.is_empty()
	_raid_row.get_parent().get_parent().visible = raid
	if raid:
		_raid_text.text = "Police raid at %s! Pay the fine, or run: 6 in 10 get away." % WorldData.venue(c.pending_raid.venue).display_name
		_fine_button.text = "Pay %s" % Career.fmt_money(c._raid_fine())
	_driver_pick.clear()
	_driver_pick.add_item("You")
	_driver_pick.set_item_metadata(0, "")
	_driver_row.visible = c != null and not c.contracts.is_empty()
	if c != null:
		for ct in c.contracts:
			_driver_pick.add_item(AiProfile.get_profile(ct.id).display_name)
			_driver_pick.set_item_metadata(_driver_pick.item_count - 1, ct.id)
			if ct.id == Session.driver_id:
				_driver_pick.select(_driver_pick.item_count - 1)
	_venue_pic.texture = _venue_strip(v.id) if v != null else null
	_venue_pick.clear()
	for id in venue_ids():
		_venue_pick.add_item(WorldData.venue(id).display_name)
		_venue_pick.set_item_metadata(_venue_pick.item_count - 1, id)
		if v != null and id == v.id:
			_venue_pick.select(_venue_pick.item_count - 1)
	_venue_text.text = _venue_line(v) + ("\n" + ClassNights.line(c) if c != null and v != null and v.legal and ClassNights.line(c) != "" else "")
	Kit.clear(_night_box)
	_weather_row(_night_box, true)
	var chosen: String = _opponent.get_item_metadata(_opponent.selected) if _opponent.selected >= 0 else ""
	_opponent.clear()
	for id in _opponent_ids():
		var prof := AiProfile.get_profile(id)
		if prof != null:
			_opponent.add_item("%s (%d/5)" % [prof.display_name, prof.skill])
			_opponent.set_item_metadata(_opponent.item_count - 1, prof.id)
			if prof.id == chosen:
				_opponent.select(_opponent.item_count - 1)
	_stake_pick.visible = c != null and v != null
	_refresh_odds()
	_travel_pick.clear()
	if c != null:
		for r in c.world.unlocked:
			if r != c.world.region:
				_travel_pick.add_item("%s ($%d)" % [WorldData.region(r).display_name, 300 * WorldData.region(r).number])
				_travel_pick.set_item_metadata(_travel_pick.item_count - 1, r)
	_travel_pick.visible = _travel_pick.item_count > 0
	_travel_button.visible = _travel_pick.visible
	_next_night.visible = c == null
	for kind in _race_rows:
		var row: Dictionary = _race_rows[kind]
		if kind != "heads_up":
			row.card.visible = (kind == "special") == Session.underground
		if kind == "special" and Session.underground:
			row.title.text = Under.SPECIAL_TEXT[Under.special(c)][0]
		if kind == "bracket":
			var cls := ClassNights.tonight(c, v)
			row.title.text = "Class night: %s" % ClassNights.title(cls) if cls != "" else "Bracket"
		var why := _race_why(kind)
		row.go.disabled = why != ""
		row.what.text = why if why != "" else _race_what(kind)
		row.what.add_theme_color_override("font_color", PixelSkin.C_BAD if why != "" else PixelSkin.C_DIM)
		if kind in ["qualifying", "main_event"]:
			row.card.visible = c != null and not Session.underground
		if c != null and not Steps.has(c, kind):
			row.card.visible = false


func _venue_line(v: Venue) -> String:
	if v == null:
		return ""
	var c := Session.career
	var out := "%s, %s" % ["Legal strip" if v.legal else ("Under the ground, no rules" if v.roofed else "Street"), v.distance_text()]
	if c != null and not v.legal and not v.roofed:
		out += ", police heat %d%%" % roundi(c.world.heat_at(v.id))
	if c != null and c.world.ladders.has(v.region):
		out += ". You're %d of 9 in %s." % [c.world.rank_of_player(c.world.region), WorldData.region(c.world.region).display_name]
	return out


## A piece of the venue's backdrop (the part above the road), at its own size.
static func _venue_strip(venue_id: String) -> Texture2D:
	var tex := ArtLibrary.backdrop(venue_id)
	if tex == null:
		return null
	var a := AtlasTexture.new()
	a.atlas = tex
	a.region = Rect2((tex.get_width() - 130) / 2.0, tex.get_height() * 0.72 - 36, 130, 36)
	return a


## The picked rival: face, car in its paint, and what they drive.
func _refresh_rival() -> void:
	var p := AiProfile.get_profile(_opponent.get_item_metadata(_opponent.selected)) if _opponent.selected >= 0 else null
	_rival_face.texture = ArtLibrary.portrait(p.id) if p != null else null
	_rival_car.texture = CarThumb.texture(p.car_id(), p.look(), p.tyres(), p.wheels()) if p != null else null
	_rival_text.text = "" if p == null else CarCatalog.get_model(p.car_id()).display_name + (", " + p.personality if p.personality != "" else "")
	var memory := RivalMemory.card_line(Session.career, p.id) if p != null else ""
	if memory != "":
		_rival_text.text += "\n" + memory


# --- style screen ----------------------------------------------------------------------------
## The paint palette in words (Livery.PALETTE and DriverLook's colours).
const COLOUR_NAMES := {"c8282d": "Red", "e0702a": "Orange", "e0b020": "Gold", "f0e060": "Yellow", "2da84a": "Green", "1f6e3a": "Dark green", "30b8c0": "Teal",
	"2d6ac8": "Blue", "1c2f6e": "Navy", "9a3cc8": "Purple", "d04c9a": "Pink", "f0f0f0": "White", "b8b8c0": "Silver", "6a6a74": "Grey", "2a2a30": "Charcoal",
	"141018": "Black", "8a6a4a": "Bronze", "c8a060": "Sand", "5a3020": "Brown", "ff9a3c": "Amber", "7aff8a": "Lime", "4ad0ff": "Sky blue", "ffe08a": "Cream", "a01818": "Dark red"}
const LOOK_NAMES := {"body": "Body", "stripe_color": "Stripe colour", "roof": "Roof", "number_color": "Number colour", "rim_color": "Rim colour", "stripe": "Stripe",
	"wheel_style": "Wheels", "wing": "Wing", "scoop": "Hood scoop", "kit": "Body kit", "tint": "Window tint", "exhaust": "Exhaust", "number": "Number", "ride": "Ride height",
	"cab_wheel": "Steering wheel", "cab_gauges": "Instruments", "cab_knob": "Gear knob", "cab_charm": "On the mirror", "cab_cage": "Cage bars (for looks)", "cab_dash": "Dashboard", "cab_trim": "Trim and doors", "cab_glow": "Light strip",
	"driver_face": "You are", "driver_helmet": "Helmet", "driver_suit": "Suit", "mark": "Win marks", "mark_logo": "Picture", "mark_spot": "Where"}


func _build_style_panel() -> void:
	_style_box = _paged("style", [["paint", "Paint"], ["body", "Wheels and body"], ["cabin", "Inside"], ["decals", "Number and sponsors"], ["driver", "Driver"]])
	_style_stand = Turntable.new(Vector2(250, 92))
	_style_stand.position = Vector2(70, 19)
	_style_box.add_child(_style_stand)
	_style_driver = DriverView.new()
	_style_driver.position = Vector2(336, 52)
	_style_box.add_child(_style_driver)
	_pages.style["top"] = STYLE_TOP
	for id in _pages.style.boxes:  # the car stays on show over every page
		var sc := _scroll_over(_pages.style.boxes[id])
		sc.position.y = STYLE_TOP
		sc.size.y = AREA.size.y - STYLE_TOP


func _refresh_style() -> void:
	_style_stand.inside = _pages.style.now == "cabin"
	_style_stand.show_car(Session.build.model.id, Session.livery, Session.build.parts.tyres.id, Session.driver_look,
		Session.build.parts.wheels.id if Session.build.parts.has("wheels") else "")
	_style_driver.look = Session.driver_look
	_style_driver.queue_redraw()
	var boxes: Dictionary = _pages.style.boxes
	for id in boxes:
		Kit.clear(boxes[id])
		Kit.note(boxes[id], style_message)
	var l := Session.livery.to_dict()
	var grids := {}
	var cards := {}
	for id in boxes:
		cards[id] = Kit.card(boxes[id])
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 14)
		cards[id].add_child(g)
		grids[id] = g
	for f in ["body", "roof", "stripe_color", "rim_color"]:
		grids.paint.add_child(_pick_row(f, Array(Livery.PALETTE), str(l[f])))
	grids.paint.add_child(_pick_row("stripe", Livery.OPTIONS.stripe, str(l.stripe)))
	for f in Livery.OPTIONS:
		if f != "stripe":
			grids.body.add_child(_pick_row(f, Livery.OPTIONS[f], str(l[f])))
	for f in Livery.CABIN:
		grids.cabin.add_child(_pick_row(f, Livery.CABIN[f], str(l[f])))
	for f in Livery.CABIN_COLOURS:
		grids.cabin.add_child(_pick_row(f, [""] + Array(Livery.PALETTE), str(l[f])))
	cards.cabin.add_child(Kit.dim("Drag the picture to look round. You see all of this from the driver's seat in races.", PixelSkin.SMALL))
	grids.body.add_child(_pick_row("ride", ["-2", "-1", "0", "1", "2"], str(l.ride)))
	grids.decals.add_child(_pick_row("number", ["-1"] + range(100).map(func(i): return str(i)), str(l.number)))
	grids.decals.add_child(_pick_row("number_color", Array(Livery.PALETTE), str(l.number_color)))
	cards.decals.add_child(Kit.heading("Sponsor decals, up to three"))
	var spons := GridContainer.new()
	spons.columns = 3
	spons.add_theme_constant_override("h_separation", 12)
	cards.decals.add_child(spons)
	for s in Livery.SPONSORS:
		var c := CheckBox.new()
		c.text = s
		c.button_pressed = Session.livery.sponsors.has(s)
		c.toggled.connect(func(_on): style_pick("sponsor", s))
		spons.add_child(c)
	_win_marks_card(cards.decals)
	var nick_row := Kit.row(cards.driver)
	cards.driver.move_child(nick_row, 0)
	nick_row.add_child(Kit.dim("Nickname"))
	var nick := _edit(nick_row, "nickname", Session.driver_look.nickname, 100)
	Kit.button(nick_row, "Use this name", func(): style_pick("driver_nickname", nick.text))
	var dl := Session.driver_look.to_dict()
	for f in [["driver_helmet", Livery.PALETTE], ["driver_suit", Livery.PALETTE]]:
		grids.driver.add_child(_pick_row(f[0], Array(f[1]), str(dl[f[0].trim_prefix("driver_")])))
	cards.driver.add_child(Kit.heading("Who you are"))
	var faces := GridContainer.new()
	faces.columns = People.FACES
	cards.driver.add_child(faces)
	for i in range(1, People.FACES + 1):
		var one := DriverLook.from_dict(dl)
		one.face = i
		var b := Kit.button(faces, "", func(): style_pick("driver_face", i))
		b.icon = People.your_face(one)
		b.expand_icon = true
		b.custom_minimum_size = Vector2(42, 50)
		b.set_meta("focus_key", "face %d" % i)
		if i == Session.driver_look.face:
			b.add_theme_stylebox_override("normal", PixelSkin.button_box("pressed"))


## The marks that count the car's wins (WinMarks): what, which picture and where; your own picture from a file.
func _win_marks_card(card: Control) -> void:
	var l := Session.livery
	card.add_child(Kit.heading("Marks for its wins"))
	card.add_child(Kit.wrapped(CarWins.text(Session.build) if Session.build.wins > 0 else "No wins yet: the marks appear with the first one.", PixelSkin.C_DIM, PixelSkin.SMALL))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	card.add_child(g)
	g.add_child(_pick_row("mark", Array(WinMarks.KINDS), l.mark))
	g.add_child(_pick_row("mark_spot", Array(WinMarks.SPOTS), l.mark_spot))
	var logos := Array(WinMarks.LOGO_CHOICES).filter(func(o): return o != "custom" or l.mark_image != "")
	g.add_child(_pick_row("mark_logo", logos, l.mark_logo))
	var own := Kit.row(card)
	if l.mark_image != "":
		own.add_child(Kit.picture(WinMarks.texture(l.mark_image), Vector2(16, 16)))
		Kit.button(own, "Remove your picture", clear_mark_image)
	if own_pictures():
		Kit.button(own, "Your own picture...", _pick_mark_file)
	own.add_child(Kit.dim("PNG, JPG or WebP, made %d pixels small" % WinMarks.CUSTOM_SIDE if own_pictures() else "Your own picture: in the desktop game", PixelSkin.SMALL))


## A file chooser works here (not in a browser).
static func own_pictures() -> bool:
	return not Web.on() and OS.has_feature("pc")


## Your own picture for the win marks, from a file (WinMarks.from_file): it becomes the picture. "" or why not.
func set_mark_image(path: String) -> String:
	var r := WinMarks.from_file(path)
	if r.has("error"):
		style_message = r.error
		_refresh()
		return r.error
	Session.livery.mark_image = r.b64
	Session.livery.mark_logo = "custom"
	Session.livery.mark = "logo"
	style_message = ""
	return _look_done()


func clear_mark_image() -> void:
	Session.livery.mark_image = ""
	if Session.livery.mark_logo == "custom":
		Session.livery.mark_logo = "star"
	_look_done()


func _pick_mark_file() -> void:
	var fd := FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; " + Lang.t("Pictures")])
	fd.use_native_dialog = true
	fd.title = Lang.t("Your own picture for the win marks")
	fd.file_selected.connect(func(p: String):
		set_mark_image(p)
		fd.queue_free())
	fd.canceled.connect(fd.queue_free)
	add_child(fd)
	fd.popup_centered(Vector2i(440, 250))


## A look field with its choices; in a career also what the body shop asks for it.
func _pick_row(field: String, options: Array, current: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := Kit.fill(Kit.dim(LOOK_NAMES.get(field, field.capitalize())))
	row.add_child(l)
	var pick := _narrow(OptionButton.new(), 88)
	pick.set_meta("look_field", field)
	var swatches := field in Livery.COLOUR_FIELDS or field in Livery.CABIN_COLOURS or field in ["driver_helmet", "driver_suit"]
	for i in options.size():
		var o = options[i]
		pick.add_item("As it came" if str(o) == "" else (COLOUR_NAMES.get(str(o), "Tone %d" % (i + 1)) if swatches else _option_name(field, str(o))))
		pick.set_item_metadata(i, o)
		if swatches and str(o) != "":
			pick.set_item_icon(i, _swatch(str(o)))
		if str(o) == current:
			pick.select(i)
	pick.item_selected.connect(func(i):
		var v = pick.get_item_metadata(i)
		style_pick(field, int(v) if field in ["number", "ride"] else v))
	row.add_child(pick)
	if field == "wheel_style" and Session.build != null and Session.build.parts.has("wheels"):
		# Bought wheels are rims you can hold: they bring their own spokes (WheelArt.WHEEL_PARTS); the colour still goes on.
		pick.disabled = true
		pick.tooltip_text = Lang.t("%s: these wheels bring their own rims. Take them off to choose a style.") % Lang.t(Session.build.parts.wheels.display_name)
	if Session.career != null:
		var cost: Array = LOOK_COSTS.get(field, [0, 0.0])
		var price := Kit.dim("free" if cost[0] == 0 and cost[1] == 0.0 else "$%d, %s" % [cost[0], _hours(cost[1])], PixelSkin.SMALL)
		price.custom_minimum_size.x = 36
		row.add_child(price)
	return row


static func _option_name(field: String, o: String) -> String:
	if field == "number" and o == "-1":
		return "No number"
	if field in Livery.CABIN:
		return {"own": "As it came", "none": "None", "eight": "Eight ball", "ball": "Body colour", "cage": "Fitted", "tree": "Air freshener", "four": "Four spokes", "thin": "Thin", "display": "Display"}.get(o, o.capitalize())
	if field == "ride":
		return {"-2": "Slammed", "-1": "Low", "0": "Factory", "1": "High", "2": "Raised"}.get(o, o)
	if field == "mark":
		return {"none": "No marks", "count": "Win count (12 WINS)", "tally": "Tally strokes", "logo": "One picture per win"}.get(o, o)
	if field == "mark_spot":
		return {"door": "Door", "rear": "Rear quarter", "front": "Front wing", "window": "Side window"}.get(o, o)
	if field == "mark_logo" and o == "custom":
		return "Your own"
	return {"gt": "GT", "drag_lite": "Drag skirt"}.get(o, o.replace("_", " ").capitalize()) if field != "number" else o


# --- friends screen -----------------------------------------------------------------------------

func _build_friends_panel() -> void:
	var box := _page(_panel("friends"), Rect2(0, 0, AREA.size.x, AREA.size.y))
	_friends_notes = VBoxContainer.new()
	box.add_child(_friends_notes)
	var door := Kit.card(box, "Friends server")
	var row := Kit.row(door)
	_addr_edit = _edit(row, "address", Net.settings.get("address", ""), 120)
	var nick := Session.driver_look.nickname if Session.driver_look.nickname != "You" else ""
	_name_edit = _edit(row, "your name", Net.settings.get("name", "") if Net.settings.get("name", "") != "" else nick, 90)
	_key_edit = _edit(row, "group key", Net.settings.get("key", ""), 90)
	_key_edit.secret = true
	var row2 := Kit.row(door)
	_connect_button = Kit.button(row2, "Connect", func(): friends_connect(_addr_edit.text, _name_edit.text, _key_edit.text), true)
	_host_button = Kit.button(row2, "Host on this PC", func(): friends_host(_port_of(_addr_edit.text), _name_edit.text, _key_edit.text))
	_leave_button = Kit.button(row2, "Disconnect", friends_disconnect)
	_friends_label = Kit.wrapped("", PixelSkin.C_DIM)
	door.add_child(_friends_label)
	_rooms_card = Kit.card(box, "Race rooms")
	_rooms_list = VBoxContainer.new()
	_rooms_card.add_child(_rooms_list)
	_rooms_box = HFlowContainer.new()
	_rooms_card.add_child(_rooms_box)
	var row3 := Kit.row(_rooms_card)
	_format_select = OptionButton.new()
	for f in FORMATS:
		_format_select.add_item(f[1])
	_format_select.select(1)
	row3.add_child(_format_select)
	_size_spin = SpinBox.new()
	_size_spin.min_value = 2
	_size_spin.max_value = RaceEvent.MAX_ENTRANTS
	_size_spin.value = RaceEvent.MAX_ENTRANTS
	_size_spin.suffix = "cars"
	row3.add_child(_size_spin)
	_friend_stake_pick = OptionButton.new()
	for s in STAKES:
		_friend_stake_pick.add_item(_stake_name(s))
	row3.add_child(_friend_stake_pick)
	Kit.button(row3, "Open a room", func(): create_room(FORMATS[maxi(_format_select.selected, 0)][0], int(_size_spin.value), STAKES[maxi(_friend_stake_pick.selected, 0)]))
	_rooms_card.add_child(Kit.dim("Computer drivers fill the empty places. Breakdowns are as in the settings of who opens the room.", PixelSkin.SMALL))
	_ladder_box = Kit.card(box, "")


func _refresh_friends() -> void:
	_friends_sig = "%d|%s|%s|%s" % [Net.state, Net.last_error, str(Net.players), str(Net.rooms) + str(Net.ladder) + Net.stake_note + str(Session.career.friend_stake if Session.career != null else {})]
	var online := Net.state == Net.State.ONLINE
	Kit.clear(_friends_notes)
	Kit.note(_friends_notes, Net.last_error)
	Kit.note(_friends_notes, Net.stake_note, Net.stake_note.contains("won"))
	_connect_button.visible = not online and (not Web.on() or not Web.player().is_empty())
	_host_button.visible = not online and not Web.on()
	for field in [_addr_edit, _name_edit, _key_edit]:  # the page knows its server and its player
		field.visible = not Web.on()
	_leave_button.visible = Net.state != Net.State.OFFLINE
	var who: Array[String] = []
	for p in Net.players:
		who.append(str(p.name))
	_friends_label.text = ("Not connected. You race as %s." % Web.player().name if not Web.player().is_empty() else "Choose a name in the main menu to race friends." if Web.on() else "Not connected. Use the address and key from whoever runs the server, or host on this PC.") if Net.state == Net.State.OFFLINE \
		else ("Connecting..." if not online else "You're %s%s. Here now: %s" % [Net.player_name(Net.my_id), ", hosting" if Net.is_hosting() else "", ", ".join(who)])
	for c in [_rooms_list, _rooms_box, _ladder_box]:
		Kit.clear(c)
	join_buttons.clear()
	_rooms_card.get_parent().visible = online or (Session.career != null and not Session.career.friend_stake.is_empty())
	_ladder_box.get_parent().visible = online
	if Session.career != null and not Session.career.friend_stake.is_empty():
		var fs := Session.career.friend_stake
		_rooms_list.add_child(Kit.wrapped("At stake against %s: %s. Connect to their server to settle it." % [fs.against, _deal_name(fs)], PixelSkin.C_ACCENT))
		Kit.button(_rooms_box, "Give up the stake (counts as lost)", give_up_stake)
	if not online:
		return
	var mine := Net.my_room()
	if Net.rooms.is_empty():
		_rooms_list.add_child(Kit.dim("No rooms yet. Open one below."))
	for r in Net.rooms:
		var yours: bool = not mine.is_empty() and int(r.id) == int(mine.id)
		var line := Kit.row(_rooms_list)
		line.add_child(Kit.wrapped(_room_text(r), PixelSkin.C_ACCENT if yours else PixelSkin.C_TEXT))
		if NetProtocol.is_number(r.get("breakdowns")):  # part of what both agree to
			line.add_child(Kit.dim("Breakdowns: %s" % SettingsScreen.BREAKDOWNS[clampi(int(r.breakdowns), 0, 2)][0], PixelSkin.SMALL))
		if yours:
			Kit.button(line, "Leave", leave_room)
			Kit.button(line, "Start", start_room, true).disabled = int(r.host) != Net.my_id
			continue
		var b := Kit.button(line, "Join room #%d" % int(r.id), join_room.bind(int(r.id)), true)
		b.disabled = r.started or r.members.size() >= int(r.size)
		join_buttons[int(r.id)] = b
	var deal = mine.get("stake", {})
	if deal is Dictionary and not deal.is_empty():
		var theirs := _their_offer()
		if not mine.get("offers", {}).has(str(Net.my_id)):
			PixelSkin.make_primary(Kit.button(_rooms_box, "Accept: your %s for %s" % [Session.build.model.display_name, _deal_name(deal)], accept_stake), PixelSkin.C_BAD)
		elif not theirs.is_empty() and str(theirs) != str(_seen_deal) and int(mine.get("host", 0)) != Net.my_id:
			PixelSkin.make_primary(Kit.button(_rooms_box, "Accept their car: %s" % str(theirs.get("model")), accept_stake), PixelSkin.C_BAD)
	_ladder_box.add_child(Kit.heading("Quickest quarter-miles"))
	_ladder_box.add_child(Kit.wrapped("Press one to race against that run. Your car is in the %s class." % Ghost.car_class(Session.build.to_spec()), PixelSkin.C_DIM))
	for c in Ghost.CLASSES:
		var rows = Net.ladder.get(c, [])
		if not (rows is Array):
			continue
		for i in rows.size():
			var r = rows[i]
			if r is Dictionary and NetProtocol.is_number(r.get("et")) and NetProtocol.is_number(r.get("mph")):
				var b := Kit.button(_ladder_box, "%s %d.   %.3f s at %.1f km/h   %s, %s" % [c, i + 1, r.et, Units.kmh(r.mph), r.get("name"), r.get("car")], ask_ghost.bind(str(r.get("name")), c))
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.clip_text = true  # a very long name must not widen the tab


const TAB_NAMES := {"career": "Bills and papers", "jobs": "Notice board", "drivers": "At the diner", "race": "Tonight's events", "friends": "Race with friends", "car": "Cars",
	"shop": "Parts and tools", "style": "Paint and body", "parts": "Fit parts", "tune": "Tune", "dyno": "Dyno", "service": "Service", "log": "Run log", "computer": "Computer",
	"stats": "Statistics", "challenges": "Challenges", "travel": "Highway", "rival": "Race them", "offer": "For sale", "wait": "Let time pass", "market": "Under the counter", "testdrive": "Test drive", "grudge": "Grudge night", "roadweek": "Road Week", "list": "The List", "today": "Today's run", "lot": "Your land"}
## Windows with their own title for a page.
const PAGE_NAMES := {"shop/storage": "Spare parts", "shop/junk": "Parts piles", "shop/new": "New parts", "shop/used": "Used parts", "shop/tools": "Tools and space", "shop/order": "Parts store",
	"jobs/bay": "Customers' cars", "car/mine": "Your car", "car/garage": "Your cars", "car/new": "Price list", "car/used": "Used cars", "car/pick": "Choose a car", "drivers/sponsors": "Sponsors", "drivers/staff": "Looking for work",
	"market/parts": "Under the counter", "market/cars": "Cars without papers", "market/fixer": "The Fixer"}
## What a window covers, and where its contents go.
const WINDOW := Rect2(36, 22, 408, 248)
const AREA := Rect2(44, 26, 392, 240)


func _ready() -> void:
	var from_today := Session.end_today()
	if Session.driver_back != "" and Session.driver_id == "":
		Session.driver_id = Session.driver_back
	Session.driver_back = ""
	Session.test_drive_m = 0.0
	Session.ensure_loaded()
	_settle_career_night()
	size = Vector2(480, 270)
	theme = PixelSkin.theme()
	place_view = PlaceView.new()
	place_view.picked.connect(_use_thing)
	add_child(place_view)
	_window = Control.new()
	_window.size = size
	_window.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_window)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.035, 0.06, 0.6)
	dim.size = size
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.add_child(dim)
	_plate = Panel.new()
	_plate.position = WINDOW.position
	_plate.size = WINDOW.size
	_window.add_child(_plate)
	var strip := ColorRect.new()
	strip.color = Color(PixelSkin.C_ASPHALT, 0.92)
	strip.size = Vector2(480, 21)
	add_child(strip)
	_top = HBoxContainer.new()
	_top.position = Vector2(8, 2)
	_top.size = Vector2(464, 18)
	_top.add_theme_constant_override("separation", 12)
	add_child(_top)
	_notices = VBoxContainer.new()
	_notices.position = Vector2(90, 24)
	_notices.size = Vector2(300, 10)
	_notices.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED  # never in the way of a click
	add_child(_notices)
	_build_car_panel()
	_build_parts_panel()
	_build_tune_panel()
	_build_test_panel()
	_build_dyno_panel()
	_build_log_panel()
	_build_race_panel()
	_build_friends_panel()
	_build_service_panel()
	_build_shop_panel()
	_build_jobs_panel()
	_build_career_panel()
	_build_drivers_panel()
	_build_style_panel()
	for name in ["computer", "challenges", "travel", "rival", "offer", "wait", "grudge", "list", "today"]:
		_boxes[name] = _page(_panel(name), Rect2(0, 0, AREA.size.x, AREA.size.y))
	_scroll_over(_boxes.rival).size.y = AREA.size.y - 22  # the way to the line stays in view under it
	_rival_foot = Kit.row(_panels.rival, 8)
	_rival_foot.position = Vector2(0, AREA.size.y - 18)
	_rival_foot.size = Vector2(AREA.size.x - 3, 17)
	grudge_page = GrudgePage.new(self, _boxes.grudge)
	the_list = ListPage.new(self, _boxes.list)
	_today = TodayPage.new(_boxes.today, start_today, _refresh, open_window.bind("friends"))
	_paged("market", [["parts", "Parts"], ["cars", "Cars"], ["fixer", "The Fixer"]])
	_paged("stats", [["races", "Races"], ["money", "Money"], ["bests", "Bests"]])
	_paged("roadweek", RoadWeekPage.pages())
	_road = RoadWeekPage.new(self, _pages.roadweek)
	_paged("lot", LandPage.pages())
	_land = LandPage.new(self, _pages.lot)
	tab = "career" if Session.career != null else "car"
	if Session.career != null and Session.career.day == 1 and Session.career.records.races.is_empty() and Session.career.ledger.is_empty():
		news.append({"text": "Your first day. The diner has paying jobs, the speed shop has tools, and everyone who races is at tonight's meet.", "good": true})
	close_window()
	go_to(Session.place if Places.ALL.has(Session.place) and _shut(Session.place) == "" else Places.START)
	if _away():
		_road.open("today")
	elif from_today:
		open_window("today")


# --- places ----------------------------------------------------------------------------

## Goes to a place (Places.ALL) and closes whatever window was open.
func go_to(id: String) -> void:
	if not Places.ALL.has(id):
		return
	if _away():
		id = Places.START  # there is no town out there: the car stands where the road book says (RoadWeekPage)
	var shut := _shut(id)
	if shut != "":
		if id == "meet":
			race_message = ""
			open_window("wait")
		else:
			race_message = shut
			_refresh()
		return
	var took := _drive(id)
	if id == "under":
		Session.underground = true
	elif id != "meet":
		Session.underground = false
	if id != place:
		_arriving = true
	if _told:
		_clear_news()
		race_message = ""
	_told = true
	place = id
	Session.place = id
	FlightLog.mark("go to " + id)
	close_window()
	if id == "meet" and Session.career != null and not Session.career.pending_raid.is_empty():
		open_window("race")  # the police are asking
	_surroundings()
	if not _away():
		_hint(id)


## On Road Week: its own place, and only the windows that make sense there.
func _away() -> bool:
	return Session.career != null and Session.career.on_road()


## The sound of a place: the workshop, the birds at the junkyard, the cars outside.
func _surroundings() -> void:
	var dark := Session.phase() in ["evening", "night"]
	if _away():
		Sound.ambience("crickets" if dark else "birds")
		return
	Sound.ambience({"garage": "workshop", "speed_shop": "workshop", "office": "city", "under": "cave", "meet": "crowd", "diner": "city", "town": "crickets" if dark else "birds",
		"junkyard": "wind", "car_lot": "crickets" if dark else "birds", "dealership": "city"}.get(place, ""))


## The card about a place or a window, the first time you are there.
func _hint(id: String) -> void:
	var old := get_node_or_null("Hint")
	if old != null:
		old.name = "OldHint"
		old.queue_free()
	if id == "garage" and Session.build.shell > 0.0 and not Hints.due(id):
		id = "twist"
	elif id == "garage" and Session.advice != "" and not Hints.due(id):
		id = "breakdown"
	if Hints.due(id) and is_inside_tree() and event_card == null:
		Hints.show_over(self, id, window_open or id in ["town", "meet"])


## The drive there: the clock goes on (Places.minutes), and for a moment you see the road. Returns the minutes.
func _drive(id: String) -> int:
	var c := Session.career
	var stop := id if id != "office" else "garage"
	var minutes := Places.minutes(Session.last_stop, id)
	if id != "town":
		Session.last_stop = stop
	if c == null or not _told or minutes == 0:
		return 0
	var from := c.clock_h()
	var took := c.trip(minutes)
	if took > 0:
		Session.save_build()
		if is_inside_tree() and DisplayServer.get_name() != "headless":
			Trip.show_over(self, Places.ALL[id].title, took, from, c.clock_h(), Session.build.model.id, Session.livery)
			Sound.play("door_close")
	return took


## Why you can't go somewhere at this hour, or "".
func _shut(id: String) -> String:
	var night := Session.phase() == "night" or (Career.any_hour and Session.career != null)
	if id == "meet" and not night:
		return "Nobody races before midnight."
	if id == "under" and not Under.is_open(Session.career):
		return "There is nothing there."
	if Places.SHUT_AT_NIGHT.has(id) and Session.phase() == "night":
		return "%s is closed. It opens at eight in the morning." % Places.ALL[id].title
	return ""


## What a thing in a place leads to, as Steps knows it.
static func _step_thing(t: Dictionary) -> String:
	if t.has("go"):
		return t.go
	if t.get("open", "") == "drivers":
		return t.get("page", "drivers")
	return t.get("open", "")


func _use_thing(t: Dictionary) -> void:
	var later := Steps.later(Session.career, _step_thing(t))
	if later != "":
		race_message = later + "."
		_refresh()
		return
	if t.has("go"):
		go_to(t.go)
	elif t.has("talk"):
		_talk(t)
	elif t.has("offer"):
		_offer_index = int(t.offer)
		open_window("offer")
	elif t.has("rival"):
		if rival_id != t.rival:
			stake_pick = ""  # what you'd put up against one isn't meant for the next
		rival_id = t.rival
		open_window("rival")
	elif t.get("do", "") == "rest":
		rest()
	elif t.get("do", "") == "home":
		go_home()
	elif t.get("do", "") == "next_phase":  # the sandbox has no clock
		Session.sandbox_phase = Career.PHASES[(Career.PHASES.find(Session.sandbox_phase) + 1) % Career.PHASES.size()]
		_refresh()
	elif t.has("open"):
		_wanted_focus = "tool " + str(t.tool) if t.has("tool") else ""
		open_window(t.open, t.get("page", ""))


## What each person said last (a number: the next time they say the next thing).
var _said := {}


func _talk(t: Dictionary) -> void:
	var id: String = t.talk
	var n := int(_said.get(id, -1))
	if not (place_view.speech.visible and place_view.speech.who == t.name and not place_view.speech.is_done()):
		n += 1
		_said[id] = n
	place_view.speech.say(t.name, Talk.line(id, n), t.head)


## Fills the place with what is there now: its things, the cars, the signs out.
func _refresh_place() -> void:
	var def: Dictionary = Places.ALL[place]
	var career := Session.career != null
	var held := -1 if _arriving else place_view.chosen()
	# A sign or venue button that has the focus gets it back ("Next car", pressed again and again).
	var stood_on := ""
	var now := get_viewport().gui_get_focus_owner() if is_inside_tree() and not _arriving else null
	if now is Button and _venue_signs.has(now):
		stood_on = "venue " + str(now.get_meta("venue"))
	elif now is Button and now.get_parent() == place_view._signs:
		stood_on = now.text
	_arriving = false
	_meet_first = -1
	for b in _venue_signs:
		b.queue_free()
	_venue_signs.clear()
	RoadCups.put_up(place_view, [])
	ListBoard.put_up(place_view, null)
	if _away():
		_road.fill_place(place_view)
		return
	if place == "meet":
		_hang_venue()
	else:
		place_view.set_picture(Places.art(place, Session.phase()))
	place_view.life.show_place(place, Session.phase())
	if now == null or _arriving:
		place_view.speech.hush()
	var folk := []
	for who in def.get("people", []):
		folk.append([place_view.add_person(People.body(who.id), who.at, who.scale, who.get("left", false)), who.id])
	for t in def.things:
		if not Places.there(t, career) or (t.id == "under" and not Under.is_open(Session.career)):
			continue
		var thing: Dictionary = t.duplicate()
		if thing.has("tool") and career:
			thing.hint = "You have one" if Session.career.has_tool(thing.tool) else Career.fmt_money(Career.TOOLS[thing.tool]) + ". " + PartText.TOOL_USES[thing.tool]
		if thing.has("go") and _shut(thing.go) != "":
			thing.hint = "Races start at midnight" if thing.go == "meet" else "Closed until the morning"
		if thing.id == "list":
			thing.hint = ListBoard.hint(Session.career)
		if career and Steps.later(Session.career, _step_thing(thing)) != "":
			thing.hint = Steps.later(Session.career, _step_thing(thing))
		if thing.id == "dyno" and place == "garage" and career and not Session.career.has_tool("dyno"):
			thing.hint = "Your notebook. The dyno is sold in the speed shop"
		if thing.has("go") and career and not Career.free_trips and _shut(thing.go) == "" and Places.minutes(Session.last_stop, thing.go) > 0:
			thing.hint += ". %d minutes" % Places.minutes(Session.last_stop, thing.go)
		if thing.id == "lot" and career:
			thing.hint = Land.hint(Session.career)
		var spot := place_view.add_thing(thing)
		if thing.id == "lot" and career:
			LandPage.dress(spot, Session.career)
	match place:
		"garage":
			var b := Session.build
			place_view.add_car(b.model.id, Session.livery, Vector2(240.0 + CarSize.width(b.model.id, GARAGE_SCALE) / 2.0, 236), GARAGE_SCALE, {"id": "mine", "name": "Your %s" % b.model.display_name, "hint": "Look it over", "open": "car", "page": "mine"})
			place_view.cars[-1].tyre_part = b.parts.tyres.id
			place_view.cars[-1].wheel_part = b.parts.wheels.id if b.parts.has("wheels") else ""
			folk.append([place_view.add_person(People.you(Session.driver_look), Vector2(minf(238.0 + CarSize.width(b.model.id, GARAGE_SCALE) / 2.0 + 24.0, 440.0), 242), GARAGE_SCALE * 1.18, true), "you"])
			if career:
				RoadCups.put_up(place_view, Session.career.records.cups)
				ListBoard.put_up(place_view, Session.career)
		"junkyard", "car_lot":
			_park_offers("junkyard" if place == "junkyard" else "classified")
		"dealership":
			_turntable()
			place_view.add_walker(People.onlooker(8), Vector2(-20, 176), Vector2(500, 176), 1.35, 15.0, 2.0)
		"diner":
			place_view.add_walker(People.onlooker(4), Vector2(262, 178), Vector2(286, 206), 1.5, 5.0, 4.0)
		"under":
			_hot_car()
		"meet":
			_park_rivals()
			if Legend.on() and current_venue() != null:
				Legend.prepare(Session.build, _night_at(current_venue()), current_venue().finish_m)
	for f in folk:
		place_view.talk_to(f[0], f[1], Talk.title(f[1]))
	if place == "car_lot":
		place_view.add_walker(People.onlooker(2), Vector2(490, 192), Vector2(170, 192), 1.3, 13.0, 1.0)
	for e in def.exits:
		if e.get("page", "") == "bay" and not _has_customers() or (e.get("open", "") == "wait" and Session.phase() == "night"):
			continue
		if place == "meet" and (e.get("go", "") == ("town" if Session.underground else "under") or Session.underground and e.get("open", "") == "grudge"):
			continue
		if e.get("do", "") == "home" and not (Session.night_open and Session.career != null and Session.night_open_day == Session.career.day):
			continue
		if Places.there(e, career) and (not career or Steps.has(Session.career, _step_thing(e))):
			var sign := place_view.add_sign(e.name, _use_thing.bind(e))
			if e.get("open", "") == "grudge" and GrudgeNight.is_tonight(Session.career):
				PixelSkin.make_primary(sign)
			if e.get("do", "") == "rest" and career:
				if Session.career.hours_left >= 2.0:
					Kit.ask(sign, "Leave %d h unused? Press again" % int(Session.career.hours_left), rest)
				else:
					PixelSkin.make_primary(sign)
	if place == "dealership":
		place_view.add_sign("Previous car", _turn.bind(-1))
		place_view.add_sign("Next car", _turn.bind(1))
	if not window_open:
		var same := _venue_signs.filter(func(b): return "venue " + str(b.get_meta("venue")) == stood_on) + place_view._signs.get_children().filter(func(b): return b.text == stood_on)
		if stood_on != "" and not same.is_empty():
			place_view._hold.call_deferred(same[0])
		elif held >= 0 and held < place_view.buttons.size():
			place_view.hold.call_deferred(held)
		elif place == "meet" and _meet_first >= 0:
			place_view.hold.call_deferred(_meet_first)
		else:
			place_view.focus_first.call_deferred()


## Cars for sale here, side by side.
func _park_offers(kind: String) -> void:
	var c := Session.career
	if c == null:
		return
	var spots := [[Vector2(302, 222), 1.45], [Vector2(474, 240), 1.5], [Vector2(330, 250), 1.5]]
	var n := 0
	for i in c.car_offers.size():
		var o: Dictionary = c.car_offers[i]
		if o.kind != kind or n >= spots.size():
			continue
		var b := CarSave.parse(o.car)
		var v := place_view.add_car(b.model.id, Livery.from_dict(o.car.get("livery")), spots[n][0], spots[n][1],
			{"id": "offer%d" % i, "name": b.model.display_name, "hint": "%s, %s" % [CarAge.km_text(b.km), Career.fmt_money(o.price)], "offer": i})
		v.tyre_part = CarThumb.fit_of(o.car)[0]  # on the wheels it comes with, as its list picture
		v.wheel_part = CarThumb.fit_of(o.car)[1]
		if kind == "junkyard":
			v.modulate = Color(0.74, 0.62, 0.54)  # dust and rust
		n += 1


## One of tonight's cars without papers stands under the lamp, as long as it isn't sold.
func _hot_car() -> void:
	var thing := {"id": "hot", "name": "Cars without papers", "hint": "Cheap. Don't ask", "open": "market", "page": "cars"}
	for o in Under.cars(Session.career):
		if not Session.career.market_sold.has(o.key):
			var long := CarSize.width(o.car.model, 1.25)
			var v := place_view.add_car(o.car.model, Livery.from_dict(o.car.livery), Vector2(236.0 + long / 2.0, 226), 1.25, thing)
			v.tyre_part = CarThumb.fit_of(o.car)[0]
			v.wheel_part = CarThumb.fit_of(o.car)[1]
			return


func _turntable() -> void:
	var models := CarCatalog.all()
	if CarCatalog.get_model(_dealer_model) == null:
		_dealer_model = models[0].id
	var m := CarCatalog.get_model(_dealer_model)
	place_view.add_car(m.id, CarThumb.factory_paint(m.id), Vector2(242.0 + CarSize.width(m.id, 1.5) / 2.0, 200), 1.5,
		{"id": "turntable", "name": m.display_name, "hint": "%s, new, %s" % [m.category, Career.fmt_money(Career.new_car_price(m))], "open": "car", "page": "new"})


func _turn(by: int) -> void:
	var models := CarCatalog.all()
	var i := 0
	for k in models.size():
		if models[k].id == _dealer_model:
			i = k
	_dealer_model = models[posmod(i + by, models.size())].id
	_refresh_place()


## The venue's own picture, moved up so there is ground to park on.
func _hang_venue() -> void:
	var v := current_venue()
	var tex := ArtLibrary.backdrop(v.id) if v != null else null
	var ground := PixelSkin.C_ASPHALT
	if tex != null:
		var img := tex.get_image()
		ground = img.get_pixel(img.get_width() / 2, img.get_height() - 1)
	place_view.set_picture(tex, -64.0, ground)
	if v == null:
		return
	place_view.parking.venue_id = v.id
	var x := 6.0
	var spots: Array = venue_ids() if Session.career == null else WorldData.venues_in(here()).map(func(w): return w.id)
	for id in spots:
		var w := WorldData.venue(id)
		if Session.career == null and w.region != v.region:
			continue
		var open: bool = Session.career == null or Session.career.world.is_open(id)
		var b := Kit.button(place_view, w.display_name, select_venue.bind(id))
		b.add_theme_font_size_override("font_size", PixelSkin.SMALL)
		b.position = Vector2(x, 25)
		b.set_meta("venue", id)
		if id == v.id:
			b.add_theme_stylebox_override("normal", PixelSkin.button_box("pressed"))
			b.add_theme_color_override("font_color", PixelSkin.C_ACCENT)
		elif not open:
			b.add_theme_color_override("font_color", PixelSkin.C_DIM)
			b.icon = Icons.get_icon("lock")
			b.add_theme_constant_override("icon_max_width", 9)
		x += b.get_combined_minimum_size().x + 4.0
		_venue_signs.append(b)


## The parking lot: you in front on the left, whoever is still to be beaten nearest to you, then the rest, and in the bays left
## over the cars of people who only came to look. Everyone stands by their car.
func _park_rivals() -> void:
	var c := Session.career
	var v := current_venue()
	if v == null:
		return
	var ids := meet_ids()
	var left: Array = ids.filter(func(id): return c != null and not c.world.has_beaten(id))
	var grudge := GrudgeNight.is_tonight(c) and v == GrudgeNight.spot(c)
	ids = [""] + left + ids.filter(func(id): return not left.has(id))  # "" is you
	# Vans and big trucks go to the back, where they hide nobody.
	var model_of := func(id: String) -> String: return Session.build.model.id if id == "" else AiProfile.get_profile(id).car_id()
	ids = ids.filter(func(id): return not CarSize.is_tall(model_of.call(id))) + ids.filter(func(id): return CarSize.is_tall(model_of.call(id)))
	var targets: Array = c.world.targets_at(v.id, c.team_ids()) if c != null and v.legal and c.world.ladders.has(v.region) else left
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([v.id, c.day if c != null else 0, "lot"])
	var crowd := range(People.CROWD).filter(func(k): return k != People.FLAG)
	for i in crowd.size():
		var k := dice.randi_range(i, crowd.size() - 1)
		var held: int = crowd[i]
		crowd[i] = crowd[k]
		crowd[k] = held
	var deck := {"at": 0}  # everybody once, as long as there are enough of them
	var next := func() -> Texture2D:
		deck.at += 1
		return People.onlooker(crowd[(deck.at - 1) % crowd.size()])
	var others := CarCatalog.all().filter(func(m): return m.price < 40000 and not CarSize.is_tall(m.id))
	for i in MeetGround.ROWS.size() * 2:
		var bay := MeetGround.bay(i)
		var s: float = bay.scale
		var mirrored: bool = bay.side > 0.0
		var nose: Vector2 = bay.nose
		var dim := _far_light(s)
		var who: Texture2D = null
		var view: CarView
		if i < ids.size() and ids[i] == "":
			view = place_view.add_car(Session.build.model.id, Session.livery, nose, s, {"id": "mine", "name": "You", "hint": "Your car's sheet", "open": "car", "page": "mine"}, mirrored)
			view.tyre_part = Session.build.parts.tyres.id
			view.wheel_part = Session.build.parts.wheels.id if Session.build.parts.has("wheels") else ""
			who = People.you(Session.driver_look)
		elif i < ids.size():
			var p := AiProfile.get_profile(ids[i])
			var todo: bool = left.has(p.id)
			if targets.has(p.id) and _meet_first < 0:
				_meet_first = place_view.things.size()
			var power := "a car to match yours" if Legend.on() else "about %d hp" % rival_hp(p)
			if grudge:
				power = "nobody knows how strong"
			view = place_view.add_car(p.car_id(), p.look(), nose, s, {"id": "rival_" + p.id, "name": p.display_name, "hint": "%s, %s%s" % [skill_word(p), power, "" if c == null else (". Still to beat" if todo else ". Beaten")],
				"rival": p.id, "mark": todo}, mirrored)
			view.tyre_part = p.tyres()
			view.wheel_part = p.wheels()
			who = People.body(p.id)
		else:
			var m: CarModel = others[dice.randi_range(0, others.size() - 1)]
			view = place_view.add_car(m.id, Livery.factory(dice.randi(), m.id), nose, s, {}, mirrored)
			dim = dim.darkened(0.14)
			who = next.call()
		view.modulate = dim
		var long := CarSize.width(view.model_id, s)
		# The owner at the nose, towards the lane.
		var feet: Vector2 = nose + Vector2(-float(bay.side) * 8.0 * s, 1.0)
		_stand(who, feet, s, mirrored, dim)
		if i < ids.size():
			place_view.things[-1]["tag"] = feet + Vector2(float(bay.side) * 7.0 * s, -30.0 * s)
			place_view.things[-1]["side"] = bay.side
		# And somebody looking: behind the car, or at its tail.
		if i < 4:
			_stand(next.call(), nose + Vector2(float(bay.side) * long * dice.randf_range(0.28, 0.62), -7.0 * s), s, dice.randf() < 0.5, dim)
		if i < 3:
			_stand(next.call(), nose + Vector2(float(bay.side) * (long + 9.0 * s), 1.0), s, not mirrored, dim)
	for k in 3:  # and some who go from car to car
		var y := 214.0 - k * 22.0
		var s := MeetGround.scale_at(y)
		var half := MeetGround.lane_at(y)
		place_view.add_walker(next.call(), Vector2(240.0 - half * (0.9 - k * 0.2), y), Vector2(240.0 + half * 0.8, y + 9.0), s, 7.0 + k * 2.0, k * 2.5)
	for at in [Vector2(-9, 232), Vector2(10, 196)]:  # a few in the lane
		var s := MeetGround.scale_at(at.y)
		_stand(next.call(), Vector2(240.0 + at.x * s, at.y), s, at.x > 0.0, _far_light(s))
	place_view.sort_by_depth()


## Less light further away from the lamps.
static func _far_light(s: float) -> Color:
	return Color.WHITE.darkened(0.3 * (1.0 - s / MeetGround.FRONT_SCALE))


func _stand(who: Texture2D, at: Vector2, s: float, faces_left: bool, light: Color) -> void:
	if at.x < 10.0 or at.x > 470.0:
		return
	var body := place_view.add_person(who, at, s, faces_left)
	if body != null:
		body.modulate = light
		if s > 0.8 and who.resource_path.contains("crowd_"):
			place_view.talk_to(body, who.resource_path.get_file().get_basename() + "_" + str(place_view.people.size()), "Somebody watching")


## Who is out at this place tonight, weakest first (not the ones on your team).
func meet_ids() -> Array:
	var v := current_venue()
	var region := v.region if v != null else "harlan"
	var c := Session.career
	var ids: Array = AiProfile.finals_field().map(func(p): return p.id) if region == "finals" else (Array(c.world.present_at(v.id)) if c != null else AiProfile.for_region(region).map(func(p): return p.id))
	return ids.filter(func(id): return c == null or c.contract(id).is_empty()).slice(0, 8)


static func skill_word(p: AiProfile) -> String:
	return ["", "Rookie", "Knows the ropes", "Quick", "Very quick", "Legend"][clampi(p.skill, 1, 5)]


## Their engine, to the nearest 25 hp: what people at the meet would guess.
static func rival_hp(p: AiProfile) -> int:
	if not _hp_cache.has(p.id):
		_hp_cache[p.id] = roundi(Dyno.run(p.build().to_spec()).peak_hp / 25.0) * 25
	return _hp_cache[p.id]


# --- windows ---------------------------------------------------------------------------

## Opens a window over the place: a screen, and one page of it when it has several.
func open_window(name: String, page := "") -> void:
	if not TABS.has(name) or (_away() and not RoadWeekPage.OPEN.has(name)):
		return
	FlightLog.mark("open %s %s" % [name, page])
	if not window_open:
		cars_message = ""  # about another car, another time
		_jobs_result = ""
	if not window_open and _told and name != "roadweek":  # (coming home from one, the news waits behind its table)
		_clear_news()
		if name not in ["race", "travel"]:
			race_message = ""
	var from_computer := window_open and tab == "computer" and name != "computer"
	var from_list := window_open and tab == "list" and name == "rival"
	if name == "list":
		_wanted_focus = the_list.arrive(window_open and tab == "rival")
	_back_to = "computer" if from_computer else ("" if not window_open or name == "computer" else _back_to)
	if _away():  # the road book is where everything starts from
		_back_to = "roadweek" if window_open and name != "roadweek" else ""
	if from_list:
		_back_to = "list"
	window_open = true
	_page_only = page
	if page != "" and sections(name).has(page):
		show_section(name, page)
	if _pages.has(name):
		_pages[name].bar.visible = page == ""
		for id in _pages[name].boxes:
			var sc := _scroll_over(_pages[name].boxes[id])
			var top: float = _pages[name].get("top", 20.0)
			sc.position.y = top if page == "" or top > 20.0 else 0.0
			sc.size.y = AREA.size.y - sc.position.y - float(_pages[name].get("foot", {}).get(id, 0.0))
	if name != tab or not _window.visible:
		_fade_in(_panels[name])
		if name == "dyno":
			_dyno_graph.sweep()
	tab = name
	for t in _panels:
		_panels[t].visible = t == name
	_window.visible = true
	_plate.add_theme_stylebox_override("panel", _screen_box() if name == "computer" or _back_to == "computer" else PixelSkin.panel_box(Color(PixelSkin.C_ASPHALT, 0.97)))
	_shut_behind()
	_refresh()
	_focus_window.call_deferred()
	_hint(name)
	Sound.play("open")


## A window by name with all its pages (what a tab was).
func select_tab(name: String) -> void:
	open_window(name)


## The computer's own glass: a beige case round a dark blue screen.
static func _screen_box() -> StyleBoxFlat:
	var b := PixelSkin.flat_box(Color("0c1433"))
	b.border_color = Color("cfc4a4")
	b.set_border_width_all(5)
	b.set_corner_radius_all(5)
	return b


func close_window() -> void:
	window_open = false
	_window.visible = false
	for t in _panels:
		_panels[t].visible = false
	_shut_behind()
	_refresh()


## One step back: the computer's menu, the place, then out of it.
func go_back() -> void:
	if event_card != null:
		return
	if window_open and _back_to != "":
		var to := _back_to
		_back_to = ""
		open_window(to)
	elif window_open:
		close_window()
	elif place == "garage":
		open_menu()
	else:
		go_to("garage" if place in ["office", "town"] else ("under" if place == "meet" and Session.underground else "town"))


## The menu over the garage: settings, glossary, hints, and out to the main menu.
func open_menu() -> GameMenu:
	var m := GameMenu.open(self, "Menu", "Back to the game", [["title", "Save and go to the main menu", to_title]])
	_window.process_mode = Node.PROCESS_MODE_INHERIT
	place_view.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	m.closed.connect(func(): place_view.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED)
	return m


func _unhandled_input(event: InputEvent) -> void:
	for a in [["ui_down", 22.0], ["ui_up", -22.0], ["ui_page_down", 160.0], ["ui_page_up", -160.0]]:
		if window_open and event.is_action_pressed(a[0], true):
			_scroll_page(a[1])
			return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()


func _focus_window() -> void:
	var all := _stops()
	if all.is_empty() or event_card != null:
		return
	var safe := all.filter(func(b): return not b.get_meta("risky", false))  # never on something that can't be undone
	for b in safe:
		if _wanted_focus != "" and b.get_meta("focus_key", "") == _wanted_focus:
			b.grab_focus()
			_wanted_focus = ""
			return
	_wanted_focus = ""
	(safe if not safe.is_empty() else all)[0].grab_focus()


## The button a thing in a place leads to, when its window shows several (the welder: "tool welder").
var _wanted_focus := ""
var _pad := PadStep.new()


## Pages without anything to stand on still move.
func _scroll_page(by: float) -> void:
	if window_open:
		for sc in _panels[tab].find_children("*", "ScrollContainer", true, false):
			if sc.is_visible_in_tree():
				sc.scroll_vertical += roundi(by)
				return


## The bar along the top: the way back and where you are, then the day, the hours and the money.
func _refresh_top() -> void:
	Kit.clear(_top)
	var home := place == "garage" and not window_open
	if not home:
		Kit.button(_top, "Menu", open_menu).focus_mode = Control.FOCUS_NONE
	var back := Kit.button(_top, "Menu" if home else "Back", go_back)
	back.focus_mode = Control.FOCUS_NONE
	if home:
		back.text = "Menu (%s)" % ("B" if KeyBinds.on_pad else "Esc")
	var title: String = Places.ALL[place].title
	if place == "meet" and current_venue() != null:
		title = current_venue().display_name
	if _away():
		title = _road.place_title()
	if window_open and not (_away() and tab == "roadweek"):
		title = PAGE_NAMES.get("%s/%s" % [tab, _page_only], TAB_NAMES[tab])
	if back.text == "Back":
		back.text = "Back (%s)" % ("B" if KeyBinds.on_pad else "Esc")
	_top.add_child(Kit.fill(Kit.text(title, PixelSkin.C_TEXT, PixelSkin.TITLE, "head")))
	var c := Session.career
	if c == null or c.over:
		_top.add_child(Kit.dim("Sandbox: everything is free" if c == null else "Career over"))
		return
	_top.add_child(Kit.dim("Day %d" % c.day))
	_top.add_child(Kit.picture(Icons.get_icon(c.phase()), Vector2(16, 15)))
	_top.add_child(Kit.text("%s %s" % [c.weekday(), c.clock_text()], PixelSkin.C_TEXT, PixelSkin.TITLE, "head"))
	_top.add_child(Kit.text(("%.1f h of work left" if not c.on_road() else "%.1f h to midnight") % c.hours_left if not c.midnight else "Race time", PixelSkin.C_TEXT if c.hours_left >= 1.0 else (PixelSkin.C_GO if c.midnight else PixelSkin.C_BAD)))
	_top.add_child(Kit.text(Career.fmt_money(c.money), PixelSkin.C_ACCENT, PixelSkin.TITLE, "head"))


## What the night brought, over the place, until you do something else.
func _refresh_notices() -> void:
	Kit.clear(_notices)
	if window_open:
		return
	if Session.career != null and Session.career.over:
		Kit.note(_notices, career_lines()[0])
		return
	_notices.position.y = 44.0 if place == "meet" else 24.0  # under the meet's signs
	Kit.note(_notices, race_message, _is_good(race_message))
	if place == "meet" and Session.career != null and Session.career.can_race_now() and Session.career.night.is_empty() and not _away():
		Kit.aside(_notices, Session.career.night_note())  # how many events are left tonight, what they pay, when it ends
	for n in Session.challenge_news:
		Kit.note(_notices, "Challenge done: " + n, true)
	for n in news:
		Kit.note(_notices, n.text, n.good)
	if place == "garage" and not _away() and _notices.get_children().filter(func(n): return not n.is_queued_for_deletion()).size() < 3:
		Kit.tip(_notices, next_step())


## The one thing worth doing next, in a line, or "".
func next_step() -> String:
	var c := Session.career
	if c == null or c.over:
		return ""
	if not c.pending_raid.is_empty():
		return "The police are waiting at the meet."
	for j in c.jobs + c.work:
		if j.accepted and int(j.due_day) <= c.day:
			var who: String = j.customer if j.has("customer") else j.who  # (work orders say who)
			return "%s wants the car back today. It's under Customers' cars." % (who.left(1).to_upper() + who.substr(1))
	if c.days_to_bills() <= 1 and c.money < c.bills_due():
		return "Bills of %s come tonight and you have %s. A job from the diner helps." % [Career.fmt_money(c.bills_due()), Career.fmt_money(c.money)]
	if Session.build.faults.any(func(f): return f.diagnosed):
		return "Something on your car is broken: see Service."
	var r := c.world.region
	if r == "finals":
		return "You are number 1. New Game+ waits in the main menu: the same car, and rivals who match it." if c.world.won else "Win the bracket here and you are number 1 everywhere."
	var place_now := c.world.rank_of_player(r)
	var open: Array = c.world.unlocked
	if c.world.left_in(r).is_empty():
		var further := []
		for reg in WorldData.regions():
			if open.has(reg.id) and reg.number > WorldData.region(r).number:
				further.append(reg)
		return "You beat everyone in %s. %s is open: take the highway from town." % [WorldData.region(r).display_name, further[0].display_name] if not further.is_empty() else ""
	# The place you have got to, and who there is still to beat.
	var spot: Venue = null
	for v in WorldData.venues_in(r):
		if spot == null and not c.world.left_at(v.id).is_empty():
			spot = v
	var p := AiProfile.get_profile(c.world.left_at(spot.id)[0])
	if Legend.on():
		return "You're number %d of %d in %s. %s matches your car and leaves you %.2f s. Find its best tune on the dyno, then drive it without a fault." % [place_now, c.world.ladders[r].size(),
			WorldData.region(r).display_name, p.display_name, Legend.margin(p, r, c.round_no)]
	return "Beat %s (about %d hp) at %s after midnight. You have beaten %d of %d in %s: beat everyone at a place and the next one opens." % [p.display_name, rival_hp(p), spot.display_name,
		c.world.beaten.get(r, []).size(), c.world.ladders[r].size() - 1, WorldData.region(r).display_name]


func _panel(name: String) -> Control:
	var p := Control.new()
	p.position = AREA.position
	p.size = AREA.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.visible = false
	_window.add_child(p)
	_panels[name] = p
	return p


## A screen of several pages with a switch over them. `titles`: [[id, title], ...].
func _paged(name: String, titles: Array) -> Control:
	var p := _panel(name)
	var bar := Kit.row(p, 3)
	var pg := {"now": titles[0][0], "buttons": {}, "boxes": {}, "bar": bar}
	_pages[name] = pg
	for t in titles:
		pg.buttons[t[0]] = Kit.button(bar, t[1], show_section.bind(name, t[0]))
		pg.boxes[t[0]] = _page(p, Rect2(0, 20, AREA.size.x, AREA.size.y - 20))
	show_section(name, titles[0][0], false)
	return p


## The things in the open window the keyboard can stand on, in order.
func _stops() -> Array:
	if not window_open or not is_inside_tree():
		return []
	return _panels[tab].find_children("*", "Control", true, false).filter(func(c): return (c is BaseButton and not c.disabled or c is ItemList or c is LineEdit) \
		and c.is_visible_in_tree() and not _going(c))


## Whether it, or something it sits in, is about to be deleted (a rebuilt list takes its old buttons with it).
func _going(n: Node) -> bool:
	while n != null and n != self:
		if n.is_queued_for_deletion():
			return true
		n = n.get_parent()
	return false


## A refresh builds lists anew: the focus goes back to the same place in them.
func _refocus(at: int) -> void:
	if not is_inside_tree() or event_card != null:
		return
	var now := get_viewport().gui_get_focus_owner()
	if now != null and not _going(now):
		return
	var all := _stops()
	if not all.is_empty():
		all[clampi(at, 0, all.size() - 1)].grab_focus()


func _refresh() -> void:
	_refreshing = true
	var stood := _stops().find(get_viewport().gui_get_focus_owner()) if is_inside_tree() else -1
	if stood >= 0:
		_refocus.call_deferred(stood)
	if _top != null:
		_refresh_top()
		_refresh_notices()
	if not window_open:
		_refresh_place()
	else:
		match tab:
			"car":
				_refresh_cars()
			"parts":
				_refresh_parts()
			"tune":
				_refresh_tune()
			"testdrive":
				_refresh_test_drive()
			"dyno":
				_refresh_dyno()
			"log":
				_refresh_log()
			"friends":
				_refresh_friends()
			"service":
				_refresh_service()
			"shop":
				_refresh_shop()
			"jobs":
				_refresh_jobs()
			"drivers":
				_refresh_drivers()
			"style":
				_refresh_style()
			"career":
				_refresh_career()
			"race":
				_refresh_race()
			"computer":
				_refresh_computer()
			"stats":
				_refresh_stats()
			"challenges":
				_refresh_challenges()
			"travel":
				_refresh_travel()
			"rival":
				_refresh_rival_card()
			"offer":
				_refresh_offer()
			"wait":
				_refresh_wait()
			"market":
				_refresh_market()
			"grudge":
				grudge_page.refresh()
			"today":
				_today.refresh()
			"roadweek":
				_road.refresh()
			"list":
				the_list.refresh()
			"lot":
				_land.refresh()
	_refreshing = false
	_pop_money()
	_show_event()


# --- the computer ------------------------------------------------------------------------

func _refresh_computer() -> void:
	var box: VBoxContainer = _boxes.computer
	Kit.clear(box)
	var c := Session.career
	if c != null and not c.orders.is_empty():
		Kit.note(box, "On its way: " + ", ".join(c.orders.map(func(o): return PartLine.part_name(PartCatalog.get_part(o.part), o.line))) + ". It comes tomorrow morning.", true)
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	for e in [["shop", "order", "Parts store", "New parts 10% cheaper than in town, delivered tomorrow", true], ["career", "", "Bills and papers", "What you owe, loans, money in and out", true],
			["stats", "", "Statistics", "Every race, every dollar, your best times", true], ["challenges", "", "Challenges", "What people dare you to do", true], ["lot", "", "Your land", "The lot next door: a car stand and a parts shop", true],
			["today", "", "Today's run", "The same car for everybody, three tries a day", false], ["log", "", "Run log", "The data of your last pass", false], ["friends", "", "Race with friends", "Connect to the friends server" if Web.on() else "Connect, or host on this PC", false]]:
		if e[4] and c == null:
			continue
		var card := Kit.card(grid)
		var r := Kit.row(card, 8)
		r.add_child(Kit.picture(Icons.get_icon(e[0]), Vector2(30, 30)))
		var col := Kit.column(r, 0)
		col.add_child(Kit.heading(e[2]))
		col.add_child(Kit.wrapped(e[3], PixelSkin.C_DIM, PixelSkin.SMALL))
		Kit.button(r, "Open", open_window.bind(e[0], e[1]), true)


# --- statistics ----------------------------------------------------------------------------

func _refresh_stats() -> void:
	var boxes: Dictionary = _pages.stats.boxes
	for id in boxes:
		Kit.clear(boxes[id])
	var c := Session.career
	if c == null:
		boxes.races.add_child(Kit.wrapped("Statistics are kept in a career."))
		return
	_stats_races(boxes.races, c)
	_stats_money(boxes.money, c)
	_stats_bests(boxes.bests, c)


func _stats_races(box: VBoxContainer, c: Career) -> void:
	var rec := c.records
	var top := Kit.row(Kit.card(box), 8)
	Kit.figure(top, str(rec.sums.races), "races")
	Kit.figure(top, "%d (%d%%)" % [rec.wins(), roundi(100.0 * rec.wins() / maxi(1, int(rec.sums.races)))], "won", PixelSkin.C_GO)
	Kit.figure(top, "%d, best %d" % rec.streaks(), "wins in a row")
	Kit.figure(top, str(c.challenges_done), "challenges done", PixelSkin.C_ACCENT)
	if rec.races.is_empty():
		Kit.card(box).add_child(Kit.wrapped("No races yet. Go to tonight's meet and challenge someone.", PixelSkin.C_DIM))
		return
	var list := Kit.card(box, "", 1)
	var rows := rec.races.duplicate()
	rows.reverse()
	for r in rows.slice(0, 60):
		var line := Kit.row(list)
		var day := Kit.dim("Day %d" % r.day)
		day.custom_minimum_size.x = 30
		line.add_child(day)
		var how := Kit.strong("Won" if r.won else ("%d of %d" % [r.place, r.of] if r.place > 0 and r.of > 2 else ("Lost" if r.place > 0 else "Pass")), PixelSkin.C_GO if r.won else (PixelSkin.C_BAD if r.place > 0 else PixelSkin.C_DIM))
		how.custom_minimum_size.x = 30
		line.add_child(how)
		var rival := AiProfile.get_profile(r.rival) if r.rival != "" else null
		var v := WorldData.venue(r.venue)
		line.add_child(Kit.fill(Kit.text("%s, %s" % [("against " + rival.display_name) if rival != null else str(r.kind).replace("_", " ").capitalize(), v.display_name if v != null else "?"])))
		line.add_child(Kit.dim("%.3f s, %d km/h, off the line in %.3f" % [r.et, roundi(Units.kmh(r.mph)), r.rt] if r.et > 0.0 else "no time"))
		var pay := Kit.strong(Career.fmt_money(r.pay) if r.pay > 0 else "", PixelSkin.C_GO)
		pay.custom_minimum_size.x = 34
		pay.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(pay)


func _stats_money(box: VBoxContainer, c: Career) -> void:
	var rec := c.records
	var graph := GraphView.new()
	graph.custom_minimum_size = Vector2(0, 92)
	graph.x_unit = "day"
	box.add_child(graph)
	var x := PackedFloat32Array()
	var y := PackedFloat32Array()
	for d in rec.days:
		x.append(float(d[0]))
		y.append(float(d[1]))
	x.append(float(c.day))
	y.append(float(c.money))
	graph.set_series([{"x": x, "y": y, "color": PixelSkin.C_ACCENT, "label": "Money, $"}] as Array[Dictionary])
	var groups: Array = rec.books.keys()
	groups.sort_custom(func(a, b): return rec.books[a][0] + rec.books[a][1] > rec.books[b][0] + rec.books[b][1])
	var most := 1
	var into := 0
	var out := 0
	for g in groups:
		most = maxi(most, maxi(rec.books[g][0], rec.books[g][1]))
		into += rec.books[g][0]
		out += rec.books[g][1]
	var card := Kit.card(box, "", 2)
	Kit.fact(card, "Everything together", "+%s, -%s" % [Career.fmt_money(into), Career.fmt_money(out)])
	for g in groups:
		var r := Kit.row(card)
		var name := Kit.dim(g)
		name.custom_minimum_size.x = 92
		r.add_child(name)
		var bars := Kit.column(r, 1)
		bars.alignment = BoxContainer.ALIGNMENT_CENTER
		for k in 2:
			if rec.books[g][k] > 0:
				var m := Meter.new(float(rec.books[g][k]) / most, PixelSkin.C_GO if k == 0 else PixelSkin.C_BAD, 60)
				m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				bars.add_child(m)
		var sum: int = rec.books[g][0] - rec.books[g][1]
		var total := Kit.strong(("+" if sum > 0 else "") + Career.fmt_money(sum), PixelSkin.C_GO if sum >= 0 else PixelSkin.C_BAD)
		total.custom_minimum_size.x = 52
		total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(total)
	if groups.is_empty():
		card.add_child(Kit.wrapped("Nothing earned or spent yet.", PixelSkin.C_DIM))


func _stats_bests(box: VBoxContainer, c: Career) -> void:
	var rec := c.records
	var cols := Kit.row(box)
	for d in [[Units.distance(Timeslip.QUARTER_M), Timeslip.QUARTER_M], [Units.distance(Timeslip.EIGHTH_M), Timeslip.EIGHTH_M], [Units.distance(Timeslip.HALF_M), Timeslip.HALF_M]]:
		if d[1] == Timeslip.HALF_M and rec.best(d[1]).is_empty():
			continue  # nobody has heard of it
		var card := Kit.card(cols, d[0])
		var b := rec.best(d[1])
		if b.is_empty():
			card.add_child(Kit.wrapped("No time yet.", PixelSkin.C_DIM))
			continue
		Kit.figure(card, "%.3f s" % b.et, "at %.1f km/h" % Units.kmh(b.mph), PixelSkin.C_ACCENT)
		var v := WorldData.venue(b.venue)
		Kit.fact(card, "Car", CarCatalog.get_model(b.car).display_name if CarCatalog.get_model(b.car) != null else "?")
		Kit.fact(card, "Where", "%s, day %d" % [v.display_name if v != null else "?", b.day])
	if int(rec.row.n) > 0:
		var at := WorldData.venue(rec.row.venue)
		var shifts := Kit.card(box, "Perfect shifts in a row", 2)
		Kit.fact(shifts, "Most in one run", str(int(rec.row.n)), PixelSkin.C_ACCENT)
		Kit.fact(shifts, "Car", CarCatalog.get_model(rec.row.car).display_name if CarCatalog.get_model(rec.row.car) != null else "?")
		Kit.fact(shifts, "Where", "%s, day %d" % [at.display_name if at != null else NotebookPage.ELSEWHERE.get(rec.row.venue, "Test pass"), rec.row.day])
	var cars := Kit.card(box, "By car", 2)
	for r in rec.by_car():
		var m := CarCatalog.get_model(r.car)
		var q := rec.best(Timeslip.QUARTER_M, r.car)
		Kit.fact(cars, m.display_name if m != null else "?", "%d run%s, %d won, %s%s" % [r.runs, "" if r.runs == 1 else "s", r.wins, Career.fmt_money(r.pay), ", best %.3f" % q.et if not q.is_empty() else ""])
	if rec.races.is_empty():
		cars.add_child(Kit.wrapped("Nothing raced yet.", PixelSkin.C_DIM))
	var rivals := Kit.card(box, "By rival", 2)
	var seen := {}
	for r in rec.races:
		if r.rival != "":
			seen[r.rival] = true
	for id in seen:
		var wl := rec.against(id)
		Kit.fact(rivals, AiProfile.get_profile(id).display_name if AiProfile.get_profile(id) != null else "?", "%d won, %d lost" % wl, PixelSkin.C_GO if wl[0] > wl[1] else PixelSkin.C_TEXT)
	if seen.is_empty():
		rivals.add_child(Kit.wrapped("You haven't raced anyone yet.", PixelSkin.C_DIM))


# --- challenges, the highway -------------------------------------------------------------------

func _refresh_challenges() -> void:
	var box: VBoxContainer = _boxes.challenges
	Kit.clear(box)
	var c := Session.career
	if c == null:
		return
	box.add_child(Kit.wrapped("People talk, and they dare you. Do it in time and they pay. %d done so far." % c.challenges_done, PixelSkin.C_DIM))
	for ch in c.challenges:
		var def: Dictionary = Challenges.ALL[ch.id]
		var card := Kit.card(box)
		card.add_child(Kit.wrapped(Challenges.text_of(ch)))
		var r := Kit.row(card, 8)
		r.add_child(Kit.strong(Challenges.reward_text(ch.id, ch), PixelSkin.C_GO))
		if Challenges.goal(ch) > 1:
			r.add_child(Meter.new(float(ch.n) / float(Challenges.goal(ch)), PixelSkin.C_ACCENT, 70))
			r.add_child(Kit.dim("%d of %d" % [ch.n, Challenges.goal(ch)]))
		var left := int(ch.due) - c.day
		var when := Kit.fill(Kit.text("last day" if left <= 0 else "%d day%s left" % [left, "" if left == 1 else "s"], PixelSkin.C_BAD if left <= 1 else PixelSkin.C_DIM))
		when.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(when)
	if c.challenges.is_empty():
		Kit.card(box).add_child(Kit.wrapped("Nobody has dared you yet. Come back tomorrow.", PixelSkin.C_DIM))


func _refresh_travel() -> void:
	var box: VBoxContainer = _boxes.travel
	Kit.clear(box)
	var c := Session.career
	if c == null:
		return
	Kit.note(box, race_message)
	box.add_child(Kit.wrapped("Another region has other roads, weather and drivers. The drive takes the rest of the day.", PixelSkin.C_DIM))
	if RoadWeek.refusal(c, Session.build) == "":
		var tour := Kit.row(Kit.card(box), 8)
		tour.add_child(Kit.wrapped("Road Week: five days, five strips, one car. The list is open.", PixelSkin.C_ACCENT))
		Kit.button(tour, "Look at it", open_window.bind("roadweek", ""))
	for reg in WorldData.regions():
		var r := Kit.row(Kit.card(box), 8)
		var strip := WorldData.legal_venue(reg.id)
		var tex := ArtLibrary.backdrop(strip.id) if strip != null else null
		if tex != null:
			var a := AtlasTexture.new()
			a.atlas = tex
			a.region = Rect2(tex.get_width() * 0.31, tex.get_height() * 0.72 - 40, 84, 40)
			r.add_child(Kit.picture(a))
		var col := Kit.column(r, 0)
		col.add_child(Kit.heading(reg.display_name))
		col.add_child(Kit.wrapped(reg.feel, PixelSkin.C_DIM))
		if c.world.region == reg.id:
			r.add_child(Kit.strong("You're here", PixelSkin.C_GO))
		elif c.world.is_unlocked(reg.id):
			Kit.button(r, "Go, $%d" % (300 * reg.number), travel.bind(reg.id), true).disabled = c.money < 300 * reg.number
		else:
			var before: String = WorldState.ORDER[WorldState.ORDER.find(reg.id) - 1]
			r.add_child(Kit.dim("Closed. Beat everyone in %s%s" % [WorldData.region(before).display_name, " (%d to go)" % c.world.left_in(before).size() if c.world.is_unlocked(before) else ""]))


# --- the clock and the Undermarket ------------------------------------------------------------

func _refresh_wait() -> void:
	var box: VBoxContainer = _boxes.wait
	Kit.clear(box)
	var c := Session.career
	var card := Kit.card(box)
	if c == null:
		card.add_child(Kit.wrapped("Nobody races before midnight."))
		Kit.button(card, "Make it midnight", func(): Session.sandbox_phase = "night"; close_window(); go_to("meet"), true).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		return
	card.add_child(Kit.text("It is %s." % c.clock_text(), PixelSkin.C_TEXT, PixelSkin.TITLE, "head"))
	card.add_child(Kit.wrapped("Races start at midnight, and nobody is out before that. You have %.1f h of work left today: what you don't use is gone when you wait." % c.hours_left))
	if c.carry_hours > 0.0 and Session.build.apart:
		card.add_child(Kit.wrapped("Your car is still in pieces, so it won't race tonight.", PixelSkin.C_BAD))
	elif Session.tonight().wet:
		card.add_child(Kit.wrapped("Rain tonight: the strip stays closed.", PixelSkin.C_BAD))
	var acts := Kit.row(box)
	Kit.button(acts, "Wait until midnight", wait_until.bind("night"), true)
	for p in ["day", "evening"]:
		if Career.PHASES.find(p) > Career.PHASES.find(c.phase()):
			Kit.button(acts, {"day": "Wait until noon", "evening": "Wait until six"}[p], wait_until.bind(p))
	Kit.button(acts, "Not yet", close_window)


## Lets the time pass; from town you go and look who is out at midnight.
func wait_until(to: String) -> void:
	var c := Session.career
	if c == null or c.on_road():
		return
	c.wait_until(to)
	Session.save_build()
	close_window()
	if to == "night" and place == "town":
		go_to("meet")


func _refresh_market() -> void:
	var c := Session.career
	var boxes: Dictionary = _pages.market.boxes
	for id in boxes:
		Kit.clear(boxes[id])
		Kit.note(boxes[id], cars_message, cars_message.begins_with("Done"))
	if c == null:
		return
	boxes.parts.add_child(Kit.wrapped("Nothing here has a receipt. These parts beat anything in a shop and wear twice as fast, and no strip lets a car with one race. Other parts tomorrow.", PixelSkin.C_DIM))
	var list := Under.parts(c)
	for i in list.size():
		var p := PartCatalog.get_part(list[i].part)
		var r := Kit.row(Kit.card(boxes.parts), 8)
		r.add_child(Kit.picture(ArtLibrary.part(p.id), Vector2(44, 34)))
		var col := Kit.column(r, 0)
		col.add_child(Kit.heading(p.display_name))
		col.add_child(Kit.wrapped("%s: %s" % [PartText.slot(p.slot), PartText.effects(p)], PixelSkin.C_DIM, PixelSkin.SMALL))
		var no := p.misfit(Session.build.model)
		if no != "":
			col.add_child(Kit.wrapped(no, PixelSkin.C_BAD, PixelSkin.SMALL))
		_market_button(r, list[i], func(): return Under.buy_part(c, i))
	boxes.cars.add_child(Kit.wrapped("Good cars at less than half price. Without papers a strip turns them away and a dealer pays almost nothing. The Fixer makes papers.", PixelSkin.C_DIM))
	var hot := Under.cars(c)
	for i in hot.size():
		var b := CarSave.parse(hot[i].car)
		var r := Kit.row(Kit.card(boxes.cars), 8)
		r.add_child(Kit.picture(CarThumb.texture(b.model.id, Livery.from_dict(hot[i].car.livery), CarThumb.fit_of(hot[i].car)[0], CarThumb.fit_of(hot[i].car)[1]), Vector2(104, 40)))
		var col := Kit.column(r, 0)
		col.add_child(Kit.heading(b.model.display_name))
		col.add_child(Kit.wrapped("%s, %s, %d hp. New it costs %s." % [b.model.category, CarAge.km_text(b.km), roundi(Dyno.run(b.to_spec()).peak_hp), Career.fmt_money(Career.new_car_price(b.model))], PixelSkin.C_DIM))
		_market_button(r, hot[i], func(): return Under.buy_car(c, i))
	var region := WorldData.region(c.world.region)
	for job in [["The police forget your face", "Every street in %s is quiet again." % region.display_name, Under.heat_fee(c), func(): return Under.clear_heat(c)],
			["Your car comes back tonight", "If the police have it.", Under.IMPOUND_FEE, func(): return Under.free_car(c)],
			["Papers for the %s" % Session.build.model.display_name, "Then it may race at a strip and a dealer buys it, though buyers at a stand pay little for its past." if Session.build.origin == "hot" else "Its papers are in order.", Under.papers_fee(Session.build), func(): return Under.make_papers(c, Session.build)]]:
		var r := Kit.row(Kit.card(boxes.fixer), 8)
		var col := Kit.column(r, 0)
		col.add_child(Kit.heading(job[0]))
		col.add_child(Kit.wrapped(job[1], PixelSkin.C_DIM))
		_market_button(r, {"price": job[2], "key": ""}, job[3])


func _market_button(parent: Control, what: Dictionary, deal: Callable) -> void:
	var c := Session.career
	if c.market_sold.has(what.key):
		parent.add_child(Kit.dim("Sold"))
		return
	Kit.button(parent, Career.fmt_money(int(what.price)), _market_deal.bind(deal, what.key != ""), true).disabled = c.money < int(what.price)


func _market_deal(deal: Callable, goods: bool) -> void:
	var no: String = deal.call()
	cars_message = no + "." if no != "" else ("Done. It's in your garage." if goods else "Done. It never happened.")
	Session.save_build()
	_refresh()


## The Undermarket's special race of the night. Anybody down there may enter.
func start_special() -> String:
	var c := Session.career
	if c == null or not Session.underground:
		return _race_refused("Only under the town")
	if not Net.my_room().is_empty():
		return _race_refused("Leave the friends room first")
	var kind := Under.special(c)
	var v := WorldData.venue(Under.special_venue(kind))
	if not _career_entry(kind, v):
		return race_message
	Session.venue_id = v.id
	if kind == "speed_run":
		Session.test_passes = 0
		_go_race(null)
		return ""
	var field := _field()
	if kind == "shark_tank":
		field = [_you()] + Array(WorldData.crew(v.id)).map(func(id): return _rival(AiProfile.get_profile(id)))
	_go_race(_at_venue(RaceEvent.bracket(field, _seed()) if kind == "cash_days" else RaceEvent.wide(field, _seed()), v))
	return ""


# --- a rival, a car for sale ---------------------------------------------------------------------

var _rival_foot: HBoxContainer


func _refresh_rival_card() -> void:
	var box: VBoxContainer = _boxes.rival
	Kit.clear(box)
	Kit.clear(_rival_foot)
	var p := AiProfile.get_profile(rival_id)
	if p == null:
		return
	var c := Session.career
	var v := current_venue()
	Kit.note(box, race_message)
	var tight := PixelSkin.panel_box(PixelSkin.C_PANEL, 4)  # all of it, and the way to the line, in one window
	var head := Kit.row(Kit.card(box, "", 3, tight), 10)
	head.add_child(Kit.picture(ArtLibrary.portrait(p.id), Vector2(42, 48)))
	var col := Kit.column(head, 0)
	col.add_child(Kit.text(p.display_name, PixelSkin.C_TEXT, PixelSkin.TITLE, "head"))
	if p.personality != "":
		col.add_child(Kit.wrapped(p.personality, PixelSkin.C_DIM))
	if c != null:
		var wl := c.records.against(p.id)
		col.add_child(Kit.text("You haven't raced each other yet." if wl[0] + wl[1] == 0 else "Against them you won %d and lost %d." % wl))
		if v != null and v.region != "finals":
			col.add_child(Kit.text("Beaten" if c.world.has_beaten(p.id) else "Still to beat: the first win pays best", PixelSkin.C_GO if c.world.has_beaten(p.id) else PixelSkin.C_ACCENT))
	head.add_child(Kit.picture(CarThumb.texture(p.car_id(), p.look(), p.tyres(), p.wheels())))
	var cols := Kit.row(box)
	var them := Kit.card(cols, "", 1, tight)
	them.add_child(Kit.strong("What people say"))
	Kit.fact(them, "Driver", "%s, skill %s" % [skill_word(p), Kit.of_five(p.skill)])
	Kit.fact(them, "At the lights", ["", "half asleep", "fair", "sharp", "very sharp", "like a machine"][clampi(p.skill, 1, 5)])
	Kit.fact(them, "Car", CarCatalog.get_model(p.car_id()).display_name)
	if Legend.on():
		Kit.fact(them, "Power", "matched to yours")
		Kit.fact(them, "What they leave you", "%.2f s over a perfect pass" % Legend.margin(p, v.region if v != null else "harlan", c.round_no), PixelSkin.C_ACCENT)
	else:
		Kit.fact(them, "Power", "about %d hp" % rival_hp(p))
		Kit.fact(them, "Nitrous", "yes" if p.nos_from_gear > 0 else "not seen")
	var you := Kit.card(cols, "", 1, tight)
	you.add_child(Kit.strong("You"))
	var mine: float = Dyno.run(Session.build.to_spec()).peak_hp
	Kit.fact(you, "Car", Session.build.model.display_name)
	Kit.fact(you, "Power", "%d hp" % roundi(mine), PixelSkin.C_GO if mine >= rival_hp(p) else PixelSkin.C_BAD)
	Kit.fact(you, "Weight", "%d kg" % roundi(Session.build.to_spec().mass_kg))
	Kit.fact(you, "Nitrous", "yes" if Session.build.parts.has("nos") else "no")
	var deal := Kit.card(box, "", 1, tight)
	var away := TheList.why_not(c, p.id, here() if c != null else "", v.id if v != null else "")  # from the List you can look at anybody
	if away != "":
		deal.add_child(Kit.wrapped(away, PixelSkin.C_ACCENT))
	if c != null and (v == null or not TheList.is_at(c, p.id, v.id)):
		return  # no terms with somebody who isn't there
	if _back_to == "list":
		Kit.fact(deal, "Where", v.display_name)
	var kind := RaceTerms.kind_against(c, v, p.id)
	var fee := Career.fmt_money(RaceTerms.entry(kind, v))
	var win := Career.fmt_money(RaceTerms.prize(c, kind, v, 1, p.id))
	if c == null:
		deal.add_child(Kit.wrapped("A race for nothing but the win."))
	elif v.legal and Session.tonight().wet:
		var dry := venue_ids().filter(func(id): return not WorldData.venue(id).legal)
		deal.add_child(Kit.wrapped("The strip is closed by the rain. The street is open: %s." % ", ".join(dry.map(func(id): return WorldData.venue(id).display_name)) if not dry.is_empty() else "The strip is closed by the rain.", PixelSkin.C_BAD))
	elif v.region == "finals":
		deal.add_child(Kit.wrapped("A race among the best. Entry %s, win %s. (Only the bracket makes you number 1.)" % [fee, win]))
	elif kind == "friendly":
		deal.add_child(Kit.wrapped("They are not next to you on the ladder, so it's a friendly run: no entry."))
	elif v.legal:
		deal.add_child(Kit.wrapped("They are right above you on the ladder: beat them, best of three, and their place is yours. Entry %s." % fee))
	else:
		deal.add_child(Kit.wrapped("A street race. Entry %s." % fee))
	if c != null and not (v.legal and Session.tonight().wet):
		var pot := RaceTerms.pot(c, kind, v, p.id)
		var sums := Kit.row(deal, 12)
		deal.move_child(sums, 0)
		var prize := RaceTerms.prize(c, kind, v, 1, p.id)
		var bet := _bet_of(stake_pick) if stake_pick.begins_with("bet:") else 0  # more on it takes the place of the usual pot
		var gain := prize + (pot if stake_pick == "" else (roundi(bet * odds_against(p)) if bet > 0 else 0))
		Kit.figure(sums, "+" + Career.fmt_money(gain) + (" and their car" if stake_pick == "pink" else ""), "if you win" + _later_text(), PixelSkin.C_GO)
		Kit.figure(sums, "your car" if stake_pick == "pink" else Career.fmt_money(-(bet if bet > 0 else pot)), "if you lose", PixelSkin.C_BAD)
		if away != "":
			return  # what it is about, but nothing to agree on yet
		var more := Kit.wrapped("Put more on it? They go up to %s, or race for pink slips: the winner keeps both cars." % Career.fmt_money(RaceTerms.bet_limit(p, Career.venue_mult(v.id))), PixelSkin.C_DIM)
		deal.add_child(more)
		var stakes := HFlowContainer.new()
		deal.add_child(stakes)
		for s in STAKES:
			var b := Kit.button(stakes, _stake_name(s) if not s.begins_with("bet:") else Career.fmt_money(s.get_slice(":", 1).to_int()), func(): set_stake(s); _refresh())  # the line above says what they are: one row, also in Portuguese
			if s == stake_pick:
				b.add_theme_stylebox_override("normal", PixelSkin.button_box("pressed"))
				b.add_theme_color_override("font_color", PixelSkin.C_ACCENT)
		# Once something is put on it, what it means takes the place of the question.
		if stake_pick == "pink":
			more.text = "Loser hands over the keys. Their car is worth %s, yours %s." % [Career.fmt_money(Career.car_value(p.own_car())), Career.fmt_money(Career.car_value(Session.build))]
		elif stake_pick != "":
			more.text = "If you win, the bet pays x%.2f." % odds_against(p)
		if stake_pick != "":
			more.add_theme_color_override("font_color", PixelSkin.C_ACCENT)
			deal.move_child(more, stakes.get_index())
	if c != null:
		var sent := _sent_driver()
		if sent != "":
			deal.add_child(Kit.wrapped("%s drives your car tonight (change it in Tonight's events)." % AiProfile.get_profile(sent).display_name, PixelSkin.C_DIM))
		if stake_pick != "":
			var no := c.stake_refusal(_stake_against(p), v.id, p, Session.build, odds_against(p) if stake_pick == "pink" else -1.0)
			if no != "":
				deal.add_child(Kit.wrapped(no + ".", PixelSkin.C_BAD))
	var go := Kit.button(_rival_foot, "Challenge %s" % p.display_name, challenge.bind(p.id), true)
	go.disabled = away != "" or v != null and v.legal and Session.tonight().wet
	if c != null:
		_rival_foot.add_child(Kit.wrapped("A race takes an hour and a half of the night. After it, back to the meet or home to bed.", PixelSkin.C_DIM, PixelSkin.SMALL))


## Races a driver at the meet, whatever kind of race it is between you two here.
func challenge(id: String) -> String:
	var c := Session.career
	var v := current_venue()
	var away := TheList.why_not(c, id, here() if c != null else "", v.id if v != null else "")
	if away != "":
		return _race_refused(away)
	return start_friendly(id) if RaceTerms.kind_against(c, v, id) == "friendly" else start_heads_up(id)


## Hardcore, pink slips and no other car: the first press only asks. "" = go on.
var _last_car_asked := ""


func _last_car_question(p: AiProfile) -> String:
	var c := Session.career
	if c == null or c.difficulty != "hardcore" or not c.cars.is_empty() or stake_pick != "pink":
		return ""
	var key := "%s %d" % [p.id, c.day]
	if _last_car_asked == key:
		return ""
	_last_car_asked = key
	return "It is your last car. Lose it and the career is over. Press again to race for it"


## A run at the strip with someone you can't call out: no entry, a small prize, no place on the ladder.
func start_friendly(profile_id: String) -> String:
	var p := AiProfile.get_profile(profile_id)
	if p == null:
		return _race_refused("Unknown driver")
	var last := _last_car_question(p)
	if last != "":
		return _race_refused(last)
	var v := current_venue()
	var stake := _stake_against(p) if Session.career != null else {}
	var no := _stake_no(stake, p, v)
	if no != "":
		return _race_refused(no)
	if (v.legal and _rained_out()) or not _career_entry("friendly", v, p.id, stake):
		return race_message
	var ev := _at_venue(RaceEvent.heads_up(_you(), _rival(p), _seed()), v)
	ev.lanes.called = 1 if v.legal else -1
	_go_race(ev)
	return ""


func _refresh_offer() -> void:
	var box: VBoxContainer = _boxes.offer
	Kit.clear(box)
	Kit.note(box, cars_message)
	var c := Session.career
	if c == null or _offer_index < 0 or _offer_index >= c.car_offers.size():
		box.add_child(Kit.wrapped("It's gone. There will be others tomorrow.", PixelSkin.C_DIM))
		return
	var o: Dictionary = c.car_offers[_offer_index]
	var b := CarSave.parse(o.car)
	var top := Kit.row(Kit.card(box), 12)
	top.add_child(Kit.picture(CarThumb.texture(b.model.id, Livery.from_dict(o.car.get("livery")), CarThumb.fit_of(o.car)[0], CarThumb.fit_of(o.car)[1]), Vector2(150, 56)))
	var col := Kit.column(top, 2)
	col.add_child(Kit.text(b.model.display_name, PixelSkin.C_TEXT, PixelSkin.TITLE, "head"))
	col.add_child(Kit.text("%s, %s" % [b.model.category, EngineVoice.title(b.model.id)], PixelSkin.C_DIM))
	col.add_child(Kit.text(Career.fmt_money(o.price), PixelSkin.C_ACCENT, PixelSkin.TITLE, "head"))
	var cols := Kit.row(box)
	var facts := Kit.card(cols, "The car")
	Kit.fact(facts, "Mileage", CarAge.km_text(b.km))
	Kit.fact(facts, "Power now", "%d hp" % roundi(Dyno.run(b.to_spec()).peak_hp))
	Kit.fact(facts, "Power when new", "%d hp" % roundi(Dyno.run(CarBuild.stock(b.model).to_spec()).peak_hp))
	var pace := roundi((CarAge.wear_factor(b.km) - 1.0) * 100.0)
	Kit.fact(facts, "Parts wear out", "as usual" if absi(pace) < 3 else "%d%% %s" % [absi(pace), "slower" if pace < 0 else "faster"], PixelSkin.C_GO if pace < 3 else PixelSkin.C_BAD)
	var extras := b.parts.keys().filter(func(s): return b.model.stock_parts.get(s) != b.parts[s].id)
	if not extras.is_empty():
		facts.add_child(Kit.wrapped("With: " + ", ".join(extras.map(func(s): return PartLine.part_name(b.parts[s], b.line_of(s)))), PixelSkin.C_GO))
	var state := Kit.card(cols, "What you see")
	var slots: Array = b.parts.keys()
	slots.sort_custom(func(x, y): return float(b.wear.get(x, 0.0)) > float(b.wear.get(y, 0.0)))
	for slot in slots.slice(0, 5):
		_wear_row(state, PartText.slot(slot), float(b.wear.get(slot, 0.0)))
	var known := b.faults.filter(func(f): return f.diagnosed)
	if o.get("inspected", false):
		state.add_child(Kit.wrapped("Inspected: " + ("no faults." if known.is_empty() else ", ".join(known.map(func(f): return FaultCatalog.get_fault(f.id).display_name)) + "."), PixelSkin.C_GO if known.is_empty() else PixelSkin.C_BAD))
	else:
		state.add_child(Kit.wrapped("Nobody has looked under it. It may hide faults.", PixelSkin.C_ACCENT))
	_figures(Kit.card(box, "What it's good at"), b)
	var acts := Kit.row(box)
	Kit.button(acts, "Buy it for %s" % Career.fmt_money(o.price), _buy_offered, true).disabled = c.money < int(o.price)
	if not o.get("inspected", false):
		Kit.button(acts, "Inspect it, $%d and half an hour" % Career.INSPECT_COST, inspect_car.bind(_offer_index))


func _buy_offered() -> void:
	if buy_car(_offer_index) == "":
		_bought_a_car()


func _bought_a_car() -> void:
	close_window()
	race_message = "It's in your garage, under Your cars."
	_refresh_notices()


func _buy_from_dealer(id: String) -> void:
	if buy_new_car(id) == "":
		_bought_a_car()


func _pop_money() -> void:
	var now := Session.career.money if Session.career != null else -1
	if _money_shown >= 0 and now >= 0 and now != _money_shown:
		var p := MoneyPop.new()
		p.amount = now - _money_shown
		p.position = Vector2(352, 34)
		add_child(p)
	_money_shown = now


# --- notice board ------------------------------------------------------------------------

func _refresh_jobs() -> void:
	Kit.clear(_jobs_box)
	var c := Session.career
	if c == null:
		_jobs_box.add_child(Kit.wrapped(job_lines()[0]))
		return
	Kit.note(_jobs_box, _jobs_result, _jobs_result.begins_with("Paid") or _jobs_result.begins_with("Found"))
	var mine := _page_only == "bay"  # the customers' cars in your garage, not the board in the diner
	var board := _page_only == "board"
	if mine and not _has_customers():
		Kit.card(_jobs_box).add_child(Kit.wrapped("No customers' cars here. Take a job from the notice board in the diner.", PixelSkin.C_DIM))
		return
	if not mine or c.jobs.any(func(j): return j.accepted):
		_jobs_box.add_child(Kit.heading("Something is wrong with it"))
	for j in c.jobs:
		if mine and not j.accepted:
			continue
		var card := Kit.card(_jobs_box, "", 4)
		var head := Kit.row(card, 8)
		head.add_child(Kit.strong(j.customer.left(1).to_upper() + j.customer.substr(1)))
		head.add_child(Kit.fill(Kit.text("\"%s\"" % j.complaint)))
		head.add_child(Kit.dim(_due(int(j.due_day) - c.day)))
		head.add_child(Kit.strong("pays %s and the part" % Career.fmt_money(j.pay), PixelSkin.C_GO))
		if not j.accepted:
			Kit.button(head, "Take the job", accept_job.bind(j.id), true)
			continue
		if board:
			card.add_child(Kit.text("The car is in your garage, under Customers' cars.", PixelSkin.C_ACCENT))
			continue
		_job_steps(card, j)
	if c.jobs.is_empty():
		Kit.card(_jobs_box).add_child(Kit.wrapped("No broken cars today. New ones come every morning.", PixelSkin.C_DIM))
	if not mine or c.work.any(func(w): return w.accepted):
		_jobs_box.add_child(Kit.heading("Other work"))
	for w in c.work:
		if mine and not w.accepted:
			continue
		var card := Kit.card(_jobs_box, "", 2)
		var head := Kit.row(card, 8)
		head.add_child(Kit.strong(WorkOrders.KINDS[w.kind].title))
		head.add_child(Kit.fill(Kit.dim(w.who.left(1).to_upper() + w.who.substr(1))))
		head.add_child(Kit.dim(_due(int(w.due_day) - c.day)))
		head.add_child(Kit.strong("pays %s" % Career.fmt_money(w.pay), PixelSkin.C_GO))
		var r := Kit.row(card, 8)
		r.add_child(Kit.wrapped(w.text + "."))
		var left := WorkOrders.hours_left(c, w)
		if float(w.done) > 0.0:
			r.add_child(Meter.new(float(w.done) / float(w.hours), PixelSkin.C_ACCENT, 40))
		var slow := WorkOrders.slowdown(c, w) > 1.0
		r.add_child(Kit.text("%.1f h%s" % [left, " to go" if float(w.done) > 0.0 else ""], PixelSkin.C_BAD if slow else PixelSkin.C_TEXT))
		if w.accepted and board:
			r.add_child(Kit.text("In your garage", PixelSkin.C_ACCENT))
		elif w.accepted:
			Kit.ask(Kit.button(r, "Give it back", drop_work.bind(int(w.id))), "Give it back? Press again", drop_work.bind(int(w.id)))
			Kit.button(r, "Work on it", work_on.bind(int(w.id)), true).disabled = c.hours_left <= 0.0
		else:
			Kit.button(r, "Take it", take_work.bind(int(w.id)), true)
		if slow:
			card.add_child(Kit.text("You have no %s, so it takes three times as long." % PartText.tool(w.tool).to_lower(), PixelSkin.C_BAD, PixelSkin.SMALL))
	if c.work.is_empty():
		Kit.card(_jobs_box).add_child(Kit.wrapped("Nothing on the board.", PixelSkin.C_DIM))


static func _due(days: int) -> String:
	return "due today" if days <= 0 else ("due tomorrow" if days == 1 else "due in %d days" % days)


func take_work(id: int) -> String:
	return _job_done(WorkOrders.accept(Session.career, id)) if Session.career != null else "Career only"


func _has_customers() -> bool:
	var c := Session.career
	return c != null and (c.jobs.any(func(j): return j.accepted) or c.work.any(func(w): return w.accepted))


func drop_work(id: int) -> String:
	return _job_done(WorkOrders.give_up(Session.career, id)) if Session.career != null else "Career only"


func work_on(id: int) -> String:
	return _job_done(WorkOrders.work(Session.career, id)) if Session.career != null else "Career only"


# --- shop pages --------------------------------------------------------------------------

func _build_shop_panel() -> void:
	_shop_box = _paged("shop", [["new", "New"], ["order", "Order"], ["used", "Used"], ["junk", "Junkyard"], ["tools", "Tools"], ["storage", "Your storage"]])


func _refresh_shop() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var focus_key: String = focus.get_meta("focus_key", "") if focus != null and _shop_box.is_ancestor_of(focus) else ""
	var boxes: Dictionary = _pages.shop.boxes
	for id in boxes:
		Kit.clear(boxes[id])
	var c := Session.career
	if c == null:
		boxes["new"].add_child(Kit.wrapped("The shops are for careers. In the sandbox every part is free: fit it at the bench."))
		return
	_pages.shop.buttons.storage.text = "Your storage (%d)" % c.inventory.size()
	for id in ["new", "used", "junk", "tools", "storage"]:
		Kit.note(boxes[id], _shop_message, _shop_message.begins_with("Bought"))
	_shop_new(boxes["new"], c, focus_key, false)
	_shop_new(boxes.order, c, "", true)
	for i in c.used_offers.size():
		Kit.button(_part_row(boxes.used, c.used_offers[i]), "Buy " + Career.fmt_money(c.used_offers[i].price), buy_used.bind(i), true).disabled = c.money < int(c.used_offers[i].price)
	boxes.used.add_child(Kit.wrapped("One in four hides a fault nobody mentions.", PixelSkin.C_DIM))
	if c.used_offers.is_empty():
		boxes.used.add_child(Kit.wrapped("The shelves are empty. Come back tomorrow.", PixelSkin.C_DIM))
	boxes.junk.add_child(Kit.wrapped("Sold as found: half of them hide a fault.", PixelSkin.C_DIM))
	for i in c.junk_offers.size():
		Kit.button(_part_row(boxes.junk, c.junk_offers[i]), "Buy " + Career.fmt_money(c.junk_offers[i].price), buy_junk.bind(i), true).disabled = c.money < int(c.junk_offers[i].price)
	boxes.tools.add_child(Kit.wrapped("Any part can be fitted without its tool, but it takes three times as long and never less than a day.", PixelSkin.C_DIM))
	for t in Career.TOOLS:
		var r := Kit.row(Kit.card(boxes.tools), 8)
		r.add_child(Kit.picture(ArtLibrary.ui("tools/" + t), Vector2(30, 26)))
		var col := Kit.column(r, 0)
		col.add_child(Kit.fill(Kit.strong(PartText.tool(t))))
		col.add_child(Kit.wrapped(PartText.TOOL_USES.get(t, ""), PixelSkin.C_DIM, PixelSkin.SMALL))
		if c.has_tool(t):
			r.add_child(Kit.strong("You have it", PixelSkin.C_GO))
		else:
			var buy := Kit.button(r, "Buy " + Career.fmt_money(Career.TOOLS[t]), buy_tool.bind(t), true)
			buy.disabled = c.money < Career.TOOLS[t]
			buy.set_meta("focus_key", "tool " + str(t))
	if not c.orders.is_empty():
		boxes.storage.add_child(Kit.wrapped("Coming tomorrow: " + ", ".join(c.orders.map(func(o): return PartLine.part_name(PartCatalog.get_part(o.part), o.line))), PixelSkin.C_ACCENT))
	if c.inventory.is_empty():
		boxes.storage.add_child(Kit.wrapped("No spare parts. What you buy waits here until you fit it at the bench.", PixelSkin.C_DIM))
	for i in c.inventory.size():
		var r := _part_row(boxes.storage, c.inventory[i])
		var p := PartCatalog.get_part(c.inventory[i].part)
		Kit.button(r, "Fit it", _to_the_bench.bind(p.slot), true).disabled = not p.fits_car(Session.build.model)
		Kit.button(r, "Sell " + Career.fmt_money(Career.sell_value(c.inventory[i])), sell.bind(i))


## The bench, with the drawer of that slot open.
func _to_the_bench(slot: String) -> void:
	show_slot(slot)
	_part_list.deselect_all()
	open_window("parts")


## New parts: choose the part and the brand, see what it does beside what you have now, buy it. `order`: on the
## computer, cheaper and delivered tomorrow; else over the counter, today.
func _shop_new(box: VBoxContainer, c: Career, focus_key: String, order: bool) -> void:
	if order:  # the other pages show it themselves
		Kit.note(box, _shop_message, _shop_message.begins_with("Ordered"))
	if c.sale:
		Kit.note(box, "Supplier clearance: 25% off every new part today.", true)
	var part_row := Kit.row(box)
	part_row.add_child(Kit.dim("Part"))
	var pick := _narrow(OptionButton.new(), 250)
	var labels := shop_part_labels()
	var parts := _shop_parts()
	for i in parts.size():
		pick.add_item(labels[i])
		pick.set_item_metadata(i, parts[i].id)
		if parts[i].id == _shop_part:
			pick.select(i)
	part_row.add_child(pick)
	var line_row := Kit.row(box)
	line_row.add_child(Kit.dim("Brand"))
	var line := _line_picker(line_row)
	var blurb := Kit.fill(Kit.text(PartLine.get_line(shop_line).blurb))
	line_row.add_child(blurb)
	var card := Kit.card(box)
	var acts := Kit.row(box)
	var buy := Kit.button(acts, "", func():
		var id: String = pick.get_item_metadata(maxi(pick.selected, 0))
		if order:
			order_new(id, shop_line)
		else:
			buy_new(id, shop_line), true)
	acts.add_child(Kit.dim("10% off, in your storage tomorrow morning" if order else "Yours now. On your computer it's 10% cheaper, but comes tomorrow"))
	if not order:
		pick.set_meta("focus_key", "part")
		line.set_meta("focus_key", "line")
		buy.set_meta("focus_key", "buy")
	var show_part := func(i: int) -> void:
		_shop_part = pick.get_item_metadata(i)
		var one := PartLine.ONE_MAKER.has(PartCatalog.get_part(_shop_part).slot)
		line.disabled = one
		blurb.text = "Only one maker makes these" if one else PartLine.get_line(shop_line).blurb
		_shop_card(card, PartCatalog.get_part(_shop_part))
		var price := _shop_price(PartCatalog.get_part(_shop_part), PartLine.for_slot(PartCatalog.get_part(_shop_part).slot, shop_line))
		if order:
			price = roundi(price * Career.ORDER_RATE)
		buy.text = "%s for %s" % ["Order" if order else "Buy", Career.fmt_money(price)]
		buy.disabled = price > c.money
	pick.item_selected.connect(show_part)
	if pick.item_count > 0:
		show_part.call(maxi(pick.selected, 0))
	if order:
		return
	for key in [line, pick, buy]:
		if key.get_meta("focus_key") == focus_key and key.is_visible_in_tree():
			key.grab_focus()  # the list was rebuilt under the player's cursor


## Orders a new part on the computer.
func order_new(id: String, line := PartLine.STANDARD) -> String:
	if Session.career == null:
		return "Career only"
	var p := PartCatalog.get_part(id)
	if p == null:
		return "Unknown part"
	line = PartLine.for_slot(p.slot, line)
	if not p.fits_car(Session.build.model):
		return p.misfit(Session.build.model)
	var price := roundi(_shop_price(p, line) * Career.ORDER_RATE)
	var why := Session.can_work(0.0, price)
	if why == "":
		why = Session.career.order_part(p, line, price)
	_shop_message = why if why != "" else "Ordered: %s. It comes tomorrow morning." % PartLine.part_name(p, line)
	if why == "":
		Session.save_build()
	_refresh()
	_shop_message = ""
	return why


func _shop_card(card: VBoxContainer, p: Part) -> void:
	for ch in card.get_children():
		card.remove_child(ch)
		ch.queue_free()
	var c := Session.career
	var r := Kit.row(card, 10)
	r.add_child(Kit.picture(ArtLibrary.part(p.id), Vector2(60, 56)))
	var col := Kit.column(r, 2)
	col.add_child(Kit.fill(Kit.heading(PartLine.part_name(p, PartLine.for_slot(p.slot, shop_line)))))
	Kit.fact(col, "Goes on", PartText.slot(p.slot))
	Kit.fact(col, "Quality", ["", "Street", "Sport", "Race"][clampi(p.quality, 1, 3)])
	for l in fit_lines(p):
		col.add_child(Kit.text(l[0], l[1]))
	card.add_child(Kit.wrapped("This one: " + PartText.effects(p)))
	_part_gains(card, p)
	var now: Part = Session.build.parts.get(p.slot)
	card.add_child(Kit.wrapped("On the car now: " + ("nothing" if now == null else "%s, %s" % [_fitted_name(p.slot), PartText.effects(now)]), PixelSkin.C_DIM))


## What a part would do on your car: bars that move, and the words.
func _part_gains(parent: Control, p: Part) -> void:
	if Session.build.parts.get(p.slot) == p and Session.build.line_of(p.slot) == shop_line:
		return
	var d := CarStats.with_part(Session.build, p, shop_line)
	Kit.bars(parent, d.before.figures, CarStats.NAMES, d.after.figures)
	var said := CarStats.gains(d)
	parent.add_child(Kit.wrapped("On your car: " + ", ".join(said) + ".", PixelSkin.C_GO if d.after.et < d.before.et - 0.005 else PixelSkin.C_TEXT))


## "3.0 h", or what it takes without the tool: "10 h, 3 h with a car lift".
## How long fitting takes with its tool and without, and which of the two is you: [[line, colour], ...].
func fit_lines(p: Part) -> Array:
	var c := Session.career
	var h := Career.base_hours(p)
	if c == null:
		return [["To fit: %s of work" % _hours(h), PixelSkin.C_DIM]]
	var ready := "Ready: %s" % c.done_at(c.fit_hours(p))
	if Career.tool_for(p) == "":
		return [["To fit: %s, no special tool" % _hours(h), PixelSkin.C_TEXT], [ready, PixelSkin.C_DIM]]
	var slow := maxf(Career.NO_TOOL_MIN, h * Career.NO_TOOL_FACTOR)
	var own := c.has_tool(Career.tool_for(p))
	var tool := PartText.a_tool(Career.tool_for(p))
	return [["With %s: %s%s" % [tool, _hours(h), " (you have one)" if own else ""], PixelSkin.C_GO if own else PixelSkin.C_DIM],
		["By hand: %s%s" % [_hours(slow), "" if own else " (that's you)"], PixelSkin.C_DIM if own else PixelSkin.C_BAD], [ready, PixelSkin.C_DIM]]


func _fit_text(p: Part) -> String:
	var h := Career.base_hours(p)
	var real := Session.career.fit_hours(p) if Session.career != null else h
	return "%.1f h" % h if real <= h else "%d h, or %.1f h with %s" % [roundi(real), h, PartText.a_tool(Career.tool_for(p))]


func part_rows(slot: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var line := shop_line
	if Session.career != null:
		line = PartLine.STANDARD
		for i in Session.career.inventory.size():
			var item: Dictionary = Session.career.inventory[i]
			var own := PartCatalog.get_part(item.part)
			if own != null and own.slot == slot and own.fits_car(Session.build.model):
				rows.append({"text": "OWNED %s  %d%% worn   %s" % [_item_name(item), roundi(item.wear), _fit_text(own)], "id": own.id, "inv": i})
	var current: Part = Session.build.parts.get(slot)
	for p in PartCatalog.for_car(slot, Session.build.model):
		var mark := "Fitted: " if current != null and current.id == p.id else ""
		if mark == "" and _away():
			continue  # nothing to buy out there
		var price := PartLine.price(p, line)
		rows.append({"text": "%s%s   %s   %s%s" % [mark, p.display_name, ["", "street", "sport", "race"][clampi(p.quality, 1, 3)], Career.fmt_money(price) if price > 0 else "factory part",
			"   " + _fit_text(p) if p.install_hours > 0.0 else ""], "id": p.id, "inv": -1})
	return rows


## What the picked part does, under the list, and how long it takes to fit.
func _refresh_part_info() -> void:
	var sel := _part_list.get_selected_items()
	_fit_button.disabled = false
	_fit_button.text = "Fit this part"
	if sel.is_empty():
		_part_info.text = "Pick a part to see what it does."
		_fit_button.disabled = true
		return
	var row: Dictionary = _part_list.get_item_metadata(sel[0])
	var p := PartCatalog.get_part(row.id)
	_part_info.text = "What it does: " + PartText.effects(p)
	if Session.build.parts.get(p.slot) != p:
		_part_info.text += ". On your car: " + ", ".join(CarStats.gains(CarStats.with_part(Session.build, p, shop_line)).slice(0, 4))
	_part_info.text += "\n" + "   ".join(fit_lines(p).map(func(l): return l[0]))
	_fit_button.disabled = Session.career != null and row.inv < 0
	if Session.career != null and row.inv >= 0:
		_fit_button.text = "Fit it, %s" % _hours(Session.career.fit_hours(p))


## The menu of cars; from a place only one page shows.
func _used_cars(box: VBoxContainer, c: Career) -> void:
	box.add_child(Kit.wrapped("Cheaper, but with mileage, worn parts and sometimes hidden faults. An inspection finds the faults and brings the price down.", PixelSkin.C_DIM))
	for i in c.car_offers.size():
		var o: Dictionary = c.car_offers[i]
		var r := _car_row(box, o.car, "%s: " % o.kind.capitalize())
		var seen: bool = o.get("inspected", false)
		Kit.button(r, "Inspected" if seen else "Inspect $%d" % Career.INSPECT_COST, inspect_car.bind(i)).disabled = seen
		Kit.button(r, "Buy %s" % Career.fmt_money(o.price), buy_car.bind(i), true).set_meta("offer", i)
