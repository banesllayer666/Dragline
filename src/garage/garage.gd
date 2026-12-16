extends Control
## The garage: install parts, tune, dyno, read the last run's data log, then go racing.
## UI is built in code for the 480×270 screen; all actions go through small public methods
## (install_part_id, set_tune, select_tab, start_race) so they are testable headless.

const RACE_SCENE := "res://src/race/race.tscn"
const TITLE_SCENE := "res://src/menu/title.tscn"
## Tabs that only exist in a career.
const CAREER_TABS: PackedStringArray = ["career", "shop", "jobs", "drivers"]
const TABS: PackedStringArray = ["career", "car", "parts", "tune", "dyno", "service", "shop", "jobs", "drivers", "style", "log", "race", "friends"]
## Diagnosis tests: kind -> [cost $, hours, label].
const SERVICE_TESTS := {"inspect": [0, 0.5, "Inspect"], "compression": [40, 1.0, "Compression test"],
	"multimeter": [20, 0.5, "Multimeter"], "scan": [60, 0.5, "Scan tool"], "dyno": [80, 1.0, "Dyno pull"]}
const STOCK_PART_COST := 150
const STAKES: PackedStringArray = ["", "bet:100", "bet:250", "bet:500", "bet:1000", "bet:2000", "pink"]
const FORMATS := [["heads_up", "Heads-up"], ["bracket", "Bracket"], ["wide", "8-wide"]]
const C_POWER := Color("ff9a3c")
const C_TORQUE := Color("4ad0ff")
const C_RPM := Color("ff6a6a")
const C_SPEED := Color("7aff8a")
const C_BOOST := Color("c08aff")

## Scalar tune fields: [field, label, min, max, step]. Real limits come from clamped_tune().
const SCALAR_FIELDS := [
	["afr", "Air/fuel", 10.5, 15.0, 0.1],
	["ignition_adv_deg", "Ignition adv", -6.0, 6.0, 1.0],
	["boost_psi", "Boost psi", 0.0, 30.0, 0.5],
	["final_drive", "Final drive", 2.5, 5.0, 0.01],
	["launch_rpm", "Launch rpm", 1000.0, 9000.0, 100.0],
	["rev_limiter_rpm", "Rev limiter", 4000.0, 9000.0, 100.0],
	["shift_light_rpm", "Shift light", 3000.0, 9000.0, 100.0],
	["tyre_pressure_psi", "Tyre psi (0=opt)", 0.0, 40.0, 0.5],
	["ballast_kg", "Ballast kg", 0.0, 150.0, 5.0],
	["front_shock", "Front shock", 0.0, 10.0, 1.0],
	["rear_shock", "Rear shock", 0.0, 10.0, 1.0],
]

var tab := "car"
## Replaced in tests; switches scenes in the game.
var scene_changer: Callable = func(path: String): Fade.go(path)

var _panels := {}
## tab -> its button.
var _nav := {}
var _summary: Label
var _cars_box: VBoxContainer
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
var _slot_select: OptionButton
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
var _service_label: Label
var _service_result: Label
var _service_slot: OptionButton
## Last message from the RACE tab (e.g. rained out).
var race_message := ""
var _race_info: Label
## Why the last race wasn't started, at the top of the tab where it can't be missed.
var _race_note: Label
var _header: Label
var _shop_label: Label
var _shop_box: VBoxContainer
var _jobs_box: VBoxContainer
var _jobs_result := ""
var _career_label: Label

var _venue_pick: OptionButton
var _travel_pick: OptionButton
var _raid_row: HBoxContainer
var _dial_spin: SpinBox
var _drivers_box: VBoxContainer
var _driver_pick: OptionButton
var _style_box: VBoxContainer
var _style_car: CarView
var _style_driver: DriverView
## Last STYLE tab answer ("" = done); shown on the tab.
var style_message := ""


func _ready() -> void:
	Session.ensure_loaded()
	_settle_career_night()
	size = Vector2(480, 270)
	theme = PixelSkin.theme()
	var bg := ColorRect.new()
	bg.color = Color("181820")
	bg.size = size
	add_child(bg)
	var room := ArtLibrary.ui("workshop")
	if room != null:
		var pic := TextureRect.new()
		pic.texture = room
		pic.size = size
		pic.modulate = Color(0.62, 0.62, 0.7)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pic)
	_header = Label.new()
	_header.position = Vector2(70, 0)
	add_child(_header)
	var nav := VBoxContainer.new()
	nav.name = "Nav"
	nav.position = Vector2(4, 4)
	nav.size = Vector2(60, 262)
	nav.add_theme_constant_override("separation", 1)
	add_child(nav)
	for t in TABS:
		var b := _nav_button("TEAM" if t == "drivers" else t.to_upper())
		b.icon = Icons.get_icon(t)
		b.pressed.connect(select_tab.bind(t))
		_nav[t] = b
		nav.add_child(b)
		b.visible = Session.career != null or not CAREER_TABS.has(t)
	var menu := _nav_button("MENU")
	menu.icon = Icons.get_icon("menu")
	menu.pressed.connect(to_title)
	nav.add_child(menu)
	for b in nav.get_children():
		if b.visible:
			b.call_deferred("grab_focus")  # gamepad / keyboard navigation starts here
			break
	_build_car_panel()
	_build_parts_panel()
	_build_tune_panel()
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
	select_tab("career" if Session.career != null else "car")


# --- public API ---------------------------------------------------------------

func select_tab(name: String) -> void:
	if not TABS.has(name):
		return
	FlightLog.mark("tab " + name)
	if name != tab:
		_fade_in(_panels[name])
		if name == "dyno":
			_dyno_graph.sweep()
	tab = name
	for t in _panels:
		_panels[t].visible = t == name
	for t in _nav:
		_nav[t].add_theme_stylebox_override("normal", PixelSkin.button_box("hover_pressed" if t == name else "normal"))
		_nav[t].add_theme_color_override("font_color", PixelSkin.C_ACCENT if t == name else PixelSkin.C_TEXT)
	_refresh()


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
	event_card.closed.connect(func(): event_card = null; _nav[tab].grab_focus())
	add_child(event_card)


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


## Money that came or went floats up from the header.
func _pop_money() -> void:
	var now := Session.career.money if Session.career != null else -1
	if _money_shown >= 0 and now >= 0 and now != _money_shown:
		var p := MoneyPop.new()
		p.amount = now - _money_shown
		p.position = Vector2(346, 24)
		add_child(p)
	_money_shown = now


## Solo test pass (no opponents). In a career it's a paid test-and-tune night at the strip.
func start_race(ghost := {}) -> String:
	var v := current_venue()
	if Session.career != null and not v.legal:
		return _race_refused("Test nights run at the strip")
	if not _career_entry("test", v):
		return race_message
	Session.test_passes = 0
	_go_race(null, ghost)
	return ""


## Heads-up: at a career strip it's a call-out up the ladder; on the street a grudge race.
func start_heads_up(profile_id: String) -> String:
	var p := AiProfile.get_profile(profile_id)
	if p == null:
		return _race_refused("Unknown driver")
	if Session.career != null and not Session.career.contract(p.id).is_empty():
		return _race_refused("%s drives for you" % p.display_name)
	var v := current_venue()
	if Session.career != null and v.legal and v.region != "finals" \
			and not Session.career.world.callout_targets(v.region, Session.career.team_ids()).has(p.id):
		return _race_refused("Call out a driver one or two places above you")
	var stake := _stake_against(p) if Session.career != null and not v.legal else {}
	if not stake.is_empty():
		if not Net.my_room().is_empty():
			return _race_refused("Leave the friends room before racing for stakes")
		var no := Session.career.stake_refusal(stake, v.id, p, Session.build)
		if no != "":
			return _race_refused(no)
	if (v.legal and _rained_out()) or not _career_entry("heads_up", v, p.id, stake):
		return race_message
	# A call-out at a career strip is a best-of-3 series (the night's three runs).
	var callout := Session.career != null and v.legal and v.region != "finals"
	var ev := RaceEvent.best_of_3(_you(), RaceEvent.ai_entrant(p), _seed()) if callout \
		else RaceEvent.heads_up(_you(), RaceEvent.ai_entrant(p), _seed())
	_go_race(_at_venue(ev, v))
	return ""


## You + 7 AI drivers in an elimination bracket (a career's strip: the region's drivers).
func start_bracket() -> String:
	var v := current_venue()
	if Session.career != null and not v.legal:
		return _race_refused("Brackets run at the strip")
	if _rained_out() or not _career_entry("bracket", v):
		return race_message
	_go_race(_at_venue(RaceEvent.bracket(_field(), _seed()), v))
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
		field.append(_you() if id == "player" else RaceEvent.ai_entrant(AiProfile.get_profile(id)))
	if not _career_entry("main_event", v):
		return race_message
	_go_race(_at_venue(RaceEvent.bracket(field, _seed()), v))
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
	ev.conditions = Session.tonight() if v.legal and not street else Session.tonight().street()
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


## Venues you can race at now: a career's current region; the sandbox has them all.
func venue_ids() -> Array:
	var list: Array[Venue] = []
	if Session.career != null:
		list = WorldData.venues_in(Session.career.world.region)
	else:
		for r in WorldData.regions():
			list.append_array(WorldData.venues_in(r.id))
	return list.map(func(v): return v.id)


func current_venue() -> Venue:
	var ids := venue_ids()
	if not ids.has(Session.venue_id) and not ids.is_empty():
		Session.venue_id = ids[0]
	return WorldData.venue(Session.venue_id)


func select_venue(id: String) -> String:
	if not venue_ids().has(id):
		return _race_refused("That venue isn't in this region")
	Session.venue_id = id
	race_message = ""
	_refresh()
	return ""


## `ghost`: a recorded pass to race on a solo run.
func _go_race(ev: RaceEvent, ghost := {}) -> void:
	FlightLog.mark("race %s in a %s" % [ev.format if ev != null else "solo", Session.build.model.id])
	Session.ghost = ghost
	if ev != null:
		ev.driver_id = _sent_driver()
	Session.event = ev
	Session.save_build()
	scene_changer.call(RACE_SCENE)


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
func _field() -> Array:
	var field := [_you()]
	var drivers: Array[AiProfile] = AiProfile.all()
	if Session.career != null:
		var region := Session.career.world.region
		drivers = AiProfile.finals_field() if region == "finals" else AiProfile.for_region(region)
		if region == "finals":
			drivers.reverse()
	drivers.reverse()
	for p in drivers:
		if field.size() < RaceEvent.MAX_ENTRANTS and (Session.career == null or Session.career.contract(p.id).is_empty()):
			field.append(RaceEvent.ai_entrant(p))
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


## field is a Tune field, or "gear_N", "nos_jet_N", "nos_from_N" (N from 1).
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
		"Adder   %s" % ("none" if adder == null else "%s  %.1f psi" % [_fitted_name("power_adder"), b.tune.boost_psi]),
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

func _panel(name: String) -> Control:
	var p := Panel.new()
	p.position = Vector2(70, 14)
	p.size = Vector2(406, 252)
	add_child(p)
	_panels[name] = p
	return p


func _build_car_panel() -> void:
	var p := _panel("car")
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(4, 4)
	scroll.size = Vector2(398, 250)
	p.add_child(scroll)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(384, 0)
	scroll.add_child(box)
	_car_stage = CarStage.new()
	box.add_child(_car_stage)
	_summary = Label.new()
	box.add_child(_summary)
	_cars_box = VBoxContainer.new()
	box.add_child(_cars_box)


func _build_parts_panel() -> void:
	var p := _panel("parts")
	_slot_select = OptionButton.new()
	_slot_select.position = Vector2(6, 6)
	_slot_select.size = Vector2(150, 16)
	for slot in Part.SLOTS:
		_slot_select.add_item(slot.replace("_", " "))
	_slot_select.item_selected.connect(func(_i): _refresh())
	p.add_child(_slot_select)
	_installed = Label.new()
	_installed.position = Vector2(164, 8)
	p.add_child(_installed)
	_part_list = ItemList.new()
	_part_list.position = Vector2(6, 28)
	_part_list.size = Vector2(394, 178)
	p.add_child(_part_list)
	_line_select = _line_picker(p)
	_line_select.position = Vector2(6, 209)
	_line_hint = Label.new()
	_line_hint.position = Vector2(110, 211)
	p.add_child(_line_hint)
	var install := Button.new()
	install.text = "Install"
	install.position = Vector2(6, 230)
	install.pressed.connect(_install_selected)
	p.add_child(install)
	var remove := Button.new()
	remove.text = "Remove"
	remove.position = Vector2(60, 230)
	remove.pressed.connect(func(): remove_slot(_current_slot()))
	p.add_child(remove)
	_reason = Label.new()
	_reason.position = Vector2(120, 234)
	_reason.add_theme_color_override("font_color", Color("ff7a7a"))
	p.add_child(_reason)


func _build_tune_panel() -> void:
	var p := _panel("tune")
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(4, 4)
	scroll.size = Vector2(398, 254)
	p.add_child(scroll)
	_tune_box = VBoxContainer.new()
	scroll.add_child(_tune_box)
	for f in SCALAR_FIELDS:
		_add_spin(f[0], f[1], f[2], f[3], f[4])
	for i in 5:
		_add_spin("gear_%d" % (i + 1), "Gear %d ratio" % (i + 1), 0.5, 4.5, 0.01)
	for i in 3:
		_add_spin("nos_jet_%d" % (i + 1), "NOS stage %d hp" % (i + 1), 0.0, 150.0, 5.0)
		_add_spin("nos_from_%d" % (i + 1), "  from gear", 1.0, 5.0, 1.0)


func _add_spin(field: String, label: String, lo: float, hi: float, step: float) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(110, 0)
	row.add_child(l)
	var sb := SpinBox.new()
	sb.min_value = lo
	sb.max_value = hi
	sb.step = step
	sb.custom_minimum_size = Vector2(90, 0)
	sb.value_changed.connect(func(v):
		if not _refreshing:
			set_tune(field, v))
	row.add_child(sb)
	_tune_box.add_child(row)
	_spins[field] = sb


func _build_dyno_panel() -> void:
	var p := _panel("dyno")
	_dyno_graph = GraphView.new()
	_dyno_graph.position = Vector2(6, 6)
	_dyno_graph.size = Vector2(394, 210)
	p.add_child(_dyno_graph)
	_dyno_peaks = Label.new()
	_dyno_peaks.position = Vector2(6, 222)
	p.add_child(_dyno_peaks)
	_nos_check = CheckBox.new()
	_nos_check.text = "with NOS"
	_nos_check.position = Vector2(300, 220)
	_nos_check.toggled.connect(func(_on): _refresh())
	p.add_child(_nos_check)


func _build_race_panel() -> void:
	var p := _panel("race")
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(4, 4)
	scroll.size = Vector2(398, 254)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(384, 0)
	scroll.add_child(box)
	_venue_pic = _picture(null)
	box.add_child(_venue_pic)
	var where := HBoxContainer.new()
	box.add_child(where)
	_venue_pick = OptionButton.new()
	_venue_pick.item_selected.connect(func(i): select_venue(_venue_pick.get_item_metadata(i)))
	where.add_child(_venue_pick)
	_travel_pick = OptionButton.new()
	where.add_child(_travel_pick)
	_button(where, "Travel", func(): travel(_travel_pick.get_item_metadata(maxi(_travel_pick.selected, 0)) if _travel_pick.item_count > 0 else ""))
	_race_note = Label.new()
	_race_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_race_note.add_theme_color_override("font_color", Color("ff7a7a"))
	box.add_child(_race_note)
	var solo := Button.new()
	solo.text = "Solo test pass"
	solo.pressed.connect(func(): start_race())
	var solo_row := HBoxContainer.new()
	box.add_child(solo_row)
	solo_row.add_child(solo)
	_button(solo_row, "Race your best run", race_own_best)
	var row := HBoxContainer.new()
	box.add_child(row)
	_opponent = OptionButton.new()
	row.add_child(_opponent)
	_opponent.item_selected.connect(func(_i): _refresh_odds())
	_stake_pick = OptionButton.new()
	for s in STAKES:
		_stake_pick.add_item(_stake_name(s))
	_stake_pick.item_selected.connect(func(i): set_stake(STAKES[i]))
	row.add_child(_stake_pick)
	var hu := Button.new()
	hu.text = "Heads-up"
	hu.pressed.connect(func(): start_heads_up(_opponent.get_item_metadata(maxi(_opponent.selected, 0)) if _opponent.item_count > 0 else ""))
	row.add_child(hu)
	_odds_label = Label.new()
	row.add_child(_odds_label)
	var rival := HBoxContainer.new()
	box.add_child(rival)
	_rival_face = _picture(null)
	rival.add_child(_rival_face)
	_rival_car = _picture(null)
	rival.add_child(_rival_car)
	_rival_text = Label.new()
	rival.add_child(_rival_text)
	var br := Button.new()
	br.text = "Bracket - 8 cars"
	br.pressed.connect(start_bracket)
	var meet_row := HBoxContainer.new()
	box.add_child(meet_row)
	meet_row.add_child(br)
	_button(meet_row, "Qualifying (Fri)", start_qualifying)
	_button(meet_row, "Main event", start_main_event)
	var dial_row := HBoxContainer.new()
	box.add_child(dial_row)
	_driver_pick = OptionButton.new()
	_driver_pick.item_selected.connect(func(i): set_driver(_driver_pick.get_item_metadata(i)))
	dial_row.add_child(_driver_pick)
	_dial_spin = SpinBox.new()
	_dial_spin.min_value = 2.0
	_dial_spin.max_value = 30.0
	_dial_spin.step = 0.01
	_dial_spin.value = 13.2
	_dial_spin.prefix = "dial"
	dial_row.add_child(_dial_spin)
	_button(dial_row, "Dial-in bracket", func(): start_dial_in(_dial_spin.value))
	_button(dial_row, "Predict", func(): _dial_spin.value = snappedf(predicted_et() + RaceRules.DIAL_MARGIN, 0.01))
	var wd := Button.new()
	wd.text = "Street 8-wide - you + 7 drivers"
	wd.pressed.connect(start_wide)
	box.add_child(wd)
	var night := Button.new()
	night.text = "Next night (new weather)"
	night.pressed.connect(func(): next_night())
	box.add_child(night)
	var raid_row := HBoxContainer.new()
	box.add_child(raid_row)
	_button(raid_row, "Pay the fine", raid_pay_fine)
	_button(raid_row, "Run for it", raid_run)
	_raid_row = raid_row
	_race_info = Label.new()
	_race_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_race_info)


func _build_log_panel() -> void:
	var p := _panel("log")
	_log_graph = GraphView.new()
	_log_graph.position = Vector2(6, 6)
	_log_graph.size = Vector2(394, 230)
	p.add_child(_log_graph)
	_log_label = Label.new()
	_log_label.position = Vector2(8, 240)
	p.add_child(_log_label)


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

func _current_slot() -> String:
	return Part.SLOTS[maxi(_slot_select.selected, 0)]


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


func _refresh() -> void:
	_refreshing = true
	if _header != null:
		_header.text = header_text()
	match tab:
		"car":
			_summary.text = "\n".join(summary_lines())
			_refresh_cars()
		"parts":
			_refresh_parts()
		"tune":
			_refresh_tune()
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
			_career_label.text = "\n".join(career_lines())
		"race":
			_refresh_race()
	_refreshing = false
	_pop_money()
	_show_event()


func _refresh_parts() -> void:
	var slot := _current_slot()
	var current: Part = Session.build.parts.get(slot)
	_installed.text = "Fitted: %s" % ("none" if current == null else _fitted_name(slot))
	var sel := _part_list.get_selected_items()
	var chosen: Dictionary = _part_list.get_item_metadata(sel[0]) if not sel.is_empty() else {}
	_part_list.clear()
	for row in part_rows(slot):
		var i := _part_list.add_item(row.text, ArtLibrary.part(row.id))
		_part_list.set_item_metadata(i, row)
		if row.id == chosen.get("id") and row.inv == chosen.get("inv"):
			_part_list.select(i)
	_line_select.visible = Session.career == null
	_line_select.select(PartLine.ORDER.find(shop_line))
	_line_hint.text = "Line: " + PartLine.get_line(shop_line).blurb if Session.career == null else "Pick an OWNED part to fit it; buy more in the SHOP."


## The PARTS list for a slot: in a career the parts you own first (each one, with its line and wear), then
## the catalogue. {"text", "id", "inv": index in storage or -1}
func part_rows(slot: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var line := shop_line
	if Session.career != null:
		line = PartLine.STANDARD
		for i in Session.career.inventory.size():
			var item: Dictionary = Session.career.inventory[i]
			var own := PartCatalog.get_part(item.part)
			if own != null and own.slot == slot and own.fits_car(Session.build.model):
				rows.append({"text": "OWNED %s  %d%% worn  %dh%s" % [_item_name(item), roundi(item.wear), int(own.install_hours),
					_tool_note(own)], "id": own.id, "inv": i})
	var current: Part = Session.build.parts.get(slot)
	for p in PartCatalog.for_car(slot, Session.build.model):
		var mark := "* " if current != null and current.id == p.id else "  "
		rows.append({"text": "%s%s  $%d  %s  %dh%s" % [mark, p.display_name, PartLine.price(p, line), "★".repeat(p.quality),
			int(p.install_hours), _tool_note(p)], "id": p.id, "inv": -1})
	return rows


func _tool_note(p: Part) -> String:
	return "" if p.required_tool == "" else " [%s]" % p.required_tool


## A part in storage or for sale, with its line.
func _item_name(item: Dictionary) -> String:
	return PartLine.part_name(PartCatalog.get_part(item.part), item.get("line"))


## The part fitted in `slot`, with its line.
func _fitted_name(slot: String) -> String:
	return PartLine.part_name(Session.build.parts[slot], Session.build.line_of(slot))


func _refresh_tune() -> void:
	var t := Session.build.clamped_tune()
	for f in SCALAR_FIELDS:
		_spins[f[0]].set_value_no_signal(t.get(f[0]))
	for i in 5:
		var sb: SpinBox = _spins["gear_%d" % (i + 1)]
		sb.get_parent().visible = i < t.gear_ratios.size()
		if i < t.gear_ratios.size():
			sb.set_value_no_signal(t.gear_ratios[i])
	for i in 3:
		var on := i < t.nos_jets_hp.size()
		_spins["nos_jet_%d" % (i + 1)].get_parent().visible = on
		_spins["nos_from_%d" % (i + 1)].get_parent().visible = on
		if on:
			_spins["nos_jet_%d" % (i + 1)].set_value_no_signal(t.nos_jets_hp[i])
			_spins["nos_from_%d" % (i + 1)].set_value_no_signal(t.nos_stage_from_gear[i])


func _refresh_dyno() -> void:
	if Session.career != null and not Session.career.has_tool("dyno"):
		_dyno_graph.set_series([] as Array[Dictionary])
		_dyno_peaks.text = "Needs a dyno - buy one in the SHOP"
		return
	var d := dyno_result()
	var series: Array[Dictionary] = [
		{"x": d.rpm, "y": d.power_hp, "color": C_POWER, "label": "hp"},
		{"x": d.rpm, "y": d.torque_nm, "color": C_TORQUE, "label": "Nm"},
	]
	_dyno_graph.set_series(series)
	_dyno_peaks.text = dyno_text()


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
	_log_label.text = "AFR %.1f   spin %.2f s   wheelie %.2f s   (orange spin, blue NOS, green wheelie)" % [
		log.afr[0], spin / DataLog.SAMPLE_HZ, lift / DataLog.SAMPLE_HZ]
	var series: Array[Dictionary] = [
		{"x": log.t_s, "y": log.rpm, "color": C_RPM, "label": "rpm"},
		{"x": log.t_s, "y": log.speed_mph, "color": C_SPEED, "label": "mph"},
	]
	var max_boost := 0.0
	for v in log.boost_psi:
		max_boost = maxf(max_boost, v)
	if max_boost > 0.0:
		series.append({"x": log.t_s, "y": log.boost_psi, "color": C_BOOST, "label": "psi"})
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
	Net.host(port, name, key)
	_refresh()


func friends_disconnect() -> void:
	Net.disconnect_from_server()
	_refresh()


## `stake` (heads-up only): "", "bet:<dollars>" or "pink".
func create_room(format: String, room_size: int, stake := "") -> void:
	var st := _friend_stake(stake)
	if not st.is_empty():
		var no := "Stakes are for heads-up rooms" if format != "heads_up" else Session.friend_stake_refusal(st)
		if no != "":
			Net.last_error = no
			_refresh()
			return
	Net.send_car()
	Net.send({"t": "create_room", "format": format, "size": room_size, "stake": st})


static func _friend_stake(s: String) -> Dictionary:
	if s == "pink":
		return {"type": "pink"}
	return {"type": "bet", "amount": s.get_slice(":", 1).to_int(), "odds": 1.0} if s.begins_with("bet:") else {}


## Agrees to your room's stake with the car you drive.
func accept_stake() -> void:
	var st: Dictionary = Career.clean_stake(Net.my_room().get("stake"))
	var no := Session.friend_stake_refusal(st) if not st.is_empty() else "Nothing at stake here"
	Net.last_error = no
	if no == "":
		Net.accepted = Session.stake_ticket(st)
		Net.send_car()
		Net.send({"t": "accept_stake", "car": Net.accepted.car})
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
	Net.send_car()  # race with the car as it is now
	Net.send({"t": "start_room"})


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


func _process(_delta: float) -> void:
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
	if tab == "friends":
		var sig := "%d|%s|%s|%s" % [Net.state, Net.last_error, str(Net.players), str(Net.rooms) + str(Net.ladder) + Net.stake_note + str(Session.career.friend_stake if Session.career != null else {})]
		if sig != _friends_sig:
			_refresh()


func _build_friends_panel() -> void:
	var p := _panel("friends")
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(4, 4)
	scroll.size = Vector2(398, 254)
	p.add_child(scroll)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(384, 0)
	scroll.add_child(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	_addr_edit = _edit(row, "server:port", Net.settings.get("address", ""), 130)
	var nick := Session.driver_look.nickname if Session.driver_look.nickname != "You" else ""
	_name_edit = _edit(row, "your name", Net.settings.get("name", "") if Net.settings.get("name", "") != "" else nick, 90)
	_key_edit = _edit(row, "group key", Net.settings.get("key", ""), 90)
	_key_edit.secret = true
	var row2 := HBoxContainer.new()
	box.add_child(row2)
	_button(row2, "Connect", func(): friends_connect(_addr_edit.text, _name_edit.text, _key_edit.text))
	_button(row2, "Host here", func(): friends_host(_port_of(_addr_edit.text), _name_edit.text, _key_edit.text))
	_button(row2, "Disconnect", friends_disconnect)
	_friends_label = Label.new()
	_friends_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_friends_label)
	var row3 := HBoxContainer.new()
	box.add_child(row3)
	_format_select = OptionButton.new()
	for f in FORMATS:
		_format_select.add_item(f[1])
	_format_select.select(1)
	row3.add_child(_format_select)
	_size_spin = SpinBox.new()
	_size_spin.min_value = 2
	_size_spin.max_value = RaceEvent.MAX_ENTRANTS
	_size_spin.value = RaceEvent.MAX_ENTRANTS
	_size_spin.prefix = "racers"
	row3.add_child(_size_spin)
	_friend_stake_pick = OptionButton.new()
	for s in STAKES:
		_friend_stake_pick.add_item(_stake_name(s))
	row3.add_child(_friend_stake_pick)
	_button(row3, "Create room", func(): create_room(FORMATS[maxi(_format_select.selected, 0)][0], int(_size_spin.value), STAKES[maxi(_friend_stake_pick.selected, 0)]))
	_button(row3, "Leave", leave_room)
	_button(row3, "Start", start_room)
	var hint := Label.new()
	hint.text = "Empty places are filled with AI drivers."
	box.add_child(hint)
	_rooms_box = HFlowContainer.new()
	box.add_child(_rooms_box)
	_ladder_box = VBoxContainer.new()
	box.add_child(_ladder_box)


func _edit(parent: Control, placeholder: String, text: String, width: float) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.text = text
	e.custom_minimum_size = Vector2(width, 0)
	parent.add_child(e)
	return e


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b


static func _port_of(address: String) -> int:
	var parts := address.strip_edges().rsplit(":", true, 1)
	if parts.size() == 2 and parts[1].is_valid_int():
		return int(parts[1])
	return NetProtocol.DEFAULT_PORT


func _refresh_friends() -> void:
	_friends_sig = "%d|%s|%s|%s" % [Net.state, Net.last_error, str(Net.players), str(Net.rooms) + str(Net.ladder) + Net.stake_note + str(Session.career.friend_stake if Session.career != null else {})]
	_friends_label.text = "\n".join(friends_lines())
	for c in _rooms_box.get_children():
		c.queue_free()
	join_buttons.clear()
	for ch in _ladder_box.get_children():
		ch.queue_free()
	if Session.career != null and not Session.career.friend_stake.is_empty():
		_button(_rooms_box, "Give up the stake (counts as lost)", give_up_stake)
	if Net.state != Net.State.ONLINE:
		return
	var mine := Net.my_room()
	var deal = mine.get("stake", {})
	if deal is Dictionary and not deal.is_empty() and not mine.get("offers", {}).has(str(Net.my_id)):
		_button(_rooms_box, "Accept: your %s for %s" % [Session.build.model.display_name, _deal_name(deal)], accept_stake)
	for r in Net.rooms:
		if not mine.is_empty() and int(r.id) == int(mine.id):
			continue
		var b := _button(_rooms_box, "Join room #%d" % int(r.id), join_room.bind(int(r.id)))
		b.disabled = r.started or r.members.size() >= int(r.size)
		join_buttons[int(r.id)] = b
	_ladder_box.add_child(_label("Friends ladder, quarter-mile (press one to race the ghost)  -  your car: %s" % Ghost.car_class(Session.build.to_spec())))
	for c in Ghost.CLASSES:
		var rows = Net.ladder.get(c, [])
		if not (rows is Array):
			continue
		for i in rows.size():
			var r = rows[i]
			if r is Dictionary and NetProtocol.is_number(r.get("et")) and NetProtocol.is_number(r.get("mph")):
				var row_button := _button(_ladder_box, "%s #%d  %s  %.3f s @ %.1f  %s" % [c, i + 1, r.get("name"), r.et, r.mph, r.get("car")],
					ask_ghost.bind(str(r.get("name")), c))
				row_button.clip_text = true  # a very long name must not widen the tab


# --- service (wear, diagnosis, replacement) -----------------------------------

## Runs a diagnosis test; faults it can find become known. Returns what the test showed.
func run_test(kind: String) -> Array[String]:
	var lines: Array[String] = []
	if not SERVICE_TESTS.has(kind):
		lines.append("No such test")
		return lines
	var t: Array = SERVICE_TESTS[kind]
	if kind == "dyno" and Session.career != null and not Session.career.has_tool("dyno"):
		lines.append("Needs a dyno - buy one in the SHOP")
		return lines
	var why := Session.can_work(float(t[1]), int(t[0]))
	if why != "":
		lines.append(why)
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
	Session.charge(int(t[0]), float(t[1]), t[2])
	_set_service_result(lines)
	return lines


## Fits a new part of the same kind in `slot`: wear 0, that slot's faults gone. Costs the part.
func replace_part(slot: String) -> String:
	var part: Part = Session.build.parts.get(slot)
	if part == null:
		return "Nothing fitted there"
	var line := Session.build.line_of(slot)
	var free := Session.under_warranty(slot)
	var cost := 0 if free else PartLine.scale_price(part.price if part.price > 0 else STOCK_PART_COST, line)
	var title := PartLine.part_name(part, line)
	var hours := maxf(0.5, part.install_hours)
	var why := Session.can_work(hours, cost, true)
	if why != "":
		return why
	Session.build.replace_part(slot)
	Session.charge(cost, hours, "Replace " + title, true)
	if Net.state == Net.State.ONLINE:
		Net.send_car()  # friends race the repaired car
	var msg := "Replaced %s: %s, %.1f h" % [title, "free (warranty)" if free else "$%d" % cost, hours]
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


func _build_service_panel() -> void:
	var p := _panel("service")
	_service_label = _scrolled_label(p, Rect2(4, 4, 262, 204))
	var col := VBoxContainer.new()
	col.position = Vector2(270, 4)
	col.size = Vector2(130, 200)
	p.add_child(col)
	for kind in SERVICE_TESTS:
		var t: Array = SERVICE_TESTS[kind]
		_button(col, "%s $%d" % [t[2], t[0]], func(): run_test(kind))
	_service_slot = OptionButton.new()
	for slot in Part.SLOTS:
		_service_slot.add_item(slot)
	col.add_child(_service_slot)
	_button(col, "Replace part", func(): replace_part(_service_slot.get_item_text(maxi(_service_slot.selected, 0))))
	_service_result = _scrolled_label(p, Rect2(4, 212, 398, 44))


## Text of any length in a fixed place: it wraps at the side and scrolls down.
func _scrolled_label(parent: Control, r: Rect2) -> Label:
	var scroll := ScrollContainer.new()
	scroll.position = r.position
	scroll.size = r.size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(r.size.x - 14, 0)
	scroll.add_child(l)
	return l


func _set_service_result(lines: Array[String]) -> void:
	if _service_result != null:
		_service_result.text = "\n".join(lines)
	_refresh()


func _refresh_service() -> void:
	_service_label.text = "\n".join(service_lines())


# --- weather ------------------------------------------------------------------

## Rolls tonight's weather (a new night) and saves it.
func next_night(seed := -1) -> void:
	if Session.career != null:
		return  # in a career nights pass by racing or resting
	var rng := RandomNumberGenerator.new()
	rng.seed = seed if seed >= 0 else Time.get_ticks_usec()
	Session.conditions = Conditions.roll(rng)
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
		lines.append("At %s (%s, %s)" % [v.display_name, "1/8 mile" if v.finish_m < Timeslip.QUARTER_M else "1/4 mile",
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
			for id in w.callout_targets(w.region, Session.career.team_ids()):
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
		c.difficulty.capitalize()]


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
		return "You don't own one - buy it in the SHOP"
	return _fit_stored(idx)


## Fits the part at `idx` in storage: needs its tool and the hours; the old part goes to storage.
func _fit_stored(idx: int) -> String:
	var c := Session.career
	if idx < 0 or idx >= c.inventory.size():
		return "You don't own that part"
	var part := PartCatalog.get_part(c.inventory[idx].part)
	if part.required_tool != "" and not c.has_tool(part.required_tool):
		return "Needs a %s" % part.required_tool.replace("_", " ")
	if not part.fits_car(Session.build.model):
		return part.misfit(Session.build.model)
	var hours := maxf(0.5, part.install_hours)
	var why := Session.can_work(hours, 0, true)
	if why != "":
		return why
	var item: Dictionary = c.inventory[idx]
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
		Session.build.add_fault(item.fault, snappedf(c.rng.randf_range(FaultModel.AT_MIN_M, FaultModel.AT_MAX_M), 1.0))
	Session.charge(0, hours, "Fit " + _item_name(item), true)
	return ""


func _career_remove(slot: String) -> String:
	var part: Part = Session.build.parts.get(slot)
	if part == null:
		return "Nothing fitted there"
	if not CarBuild.OPTIONAL_SLOTS.has(slot):
		return "%s can't be left empty" % slot
	var hours := maxf(0.5, part.install_hours) * 0.5
	var why := Session.can_work(hours)
	if why != "":
		return why
	var title := _fitted_name(slot)
	_take_off(slot)
	var reason := Session.build.remove(slot)
	Session.charge(0, hours, "Remove " + title)
	return reason


## Puts the part fitted in `slot` (if any) into the inventory, keeping its wear and first fault.
func _take_off(slot: String) -> void:
	var old: Part = Session.build.parts.get(slot)
	if old == null:
		return
	var fault := ""
	for f in Session.build.faults:
		var flt := FaultCatalog.get_fault(f.id)
		if flt != null and flt.slot == slot:
			fault = f.id
			break
	Session.career.inventory.append(Career.make_item(old.id, float(Session.build.wear.get(slot, 0.0)), fault, Session.build.line_of(slot)))


# --- shop (career) ------------------------------------------------------------

func buy_new(id: String, line := PartLine.STANDARD) -> String:
	if Session.career == null:
		return "Career only"
	var p := PartCatalog.get_part(id)
	if p == null:
		return "Unknown part"
	if not p.fits_car(Session.build.model):
		return p.misfit(Session.build.model)
	var price := _shop_price(p, line)
	var why := Session.can_work(0.0, price)
	if why != "":
		return why
	Session.career.spend(price, "Bought " + PartLine.part_name(p, line))
	Session.career.inventory.append(Career.make_item(p.id, 0.0, "", line))
	return _shop_done()


## A new part's price today (25 % off on a sale day).
func _shop_price(p: Part, line: String) -> int:
	var price := PartLine.scale_price(p.price if p.price > 0 else STOCK_PART_COST, line)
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
		return why
	Session.career.spend(int(o.price), "Bought %s %s" % [kind, _item_name(o)])
	Session.career.inventory.append(Career.make_item(o.part, o.wear, o.fault, o.get("line")))
	offers.remove_at(index)
	return _shop_done()


func buy_tool(id: String) -> String:
	if Session.career == null:
		return "Career only"
	if not Career.TOOLS.has(id):
		return "Unknown tool"
	if Session.career.has_tool(id):
		return "You already have one"
	var why := Session.can_work(0.0, Career.TOOLS[id])
	if why != "":
		return why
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


func _shop_done() -> String:
	Session.save_build()
	_refresh()
	return ""


func _build_shop_panel() -> void:
	var p := _panel("shop")
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(4, 4)
	scroll.size = Vector2(398, 244)
	p.add_child(scroll)
	_shop_box = VBoxContainer.new()
	_shop_box.custom_minimum_size = Vector2(384, 0)
	scroll.add_child(_shop_box)


func _refresh_shop() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var focus_key: String = focus.get_meta("focus_key", "") if focus != null and _shop_box.is_ancestor_of(focus) else ""
	for ch in _shop_box.get_children():
		ch.queue_free()
	var head := Label.new()
	head.text = "\n".join(shop_lines())
	_shop_box.add_child(head)
	var c := Session.career
	if c == null:
		return
	var line_row := HBoxContainer.new()
	_shop_box.add_child(line_row)
	_line_picker(line_row).set_meta("focus_key", "line")
	line_row.add_child(_label(PartLine.get_line(shop_line).blurb))
	var new_row := HBoxContainer.new()
	_shop_box.add_child(new_row)
	var pick := OptionButton.new()
	var labels := shop_part_labels()
	var parts := _shop_parts()
	for i in parts.size():
		pick.add_item(labels[i])
		pick.set_item_metadata(i, parts[i].id)
		if parts[i].id == _shop_part:
			pick.select(i)
	pick.item_selected.connect(func(i): _shop_part = pick.get_item_metadata(i))
	new_row.add_child(pick)
	pick.set_meta("focus_key", "part")
	var buy := _button(new_row, "Buy new", func(): buy_new(pick.get_item_metadata(maxi(pick.selected, 0)), shop_line))
	buy.set_meta("focus_key", "buy")
	var shown := _picture(ArtLibrary.part(str(pick.get_item_metadata(maxi(pick.selected, 0))))) if pick.item_count > 0 else _picture(null)
	new_row.add_child(shown)
	pick.item_selected.connect(func(i): shown.texture = ArtLibrary.part(pick.get_item_metadata(i)))
	for key in [line_row.get_child(0), pick, buy]:
		if key.get_meta("focus_key") == focus_key:
			key.grab_focus()  # the list was rebuilt under the player's cursor
	_shop_box.add_child(_label("Used today:"))
	for i in c.used_offers.size():
		var o: Dictionary = c.used_offers[i]
		_button(_shop_box, "%s  %d%% worn  %s" % [_item_name(o), roundi(o.wear),
			Career.fmt_money(o.price)], buy_used.bind(i)).icon = ArtLibrary.part(o.part)
	_shop_box.add_child(_label("Junkyard today (as found - may hide a fault):"))
	for i in c.junk_offers.size():
		var o: Dictionary = c.junk_offers[i]
		_button(_shop_box, "%s  %d%% worn  %s" % [_item_name(o), roundi(o.wear), Career.fmt_money(o.price)], buy_junk.bind(i)).icon = ArtLibrary.part(o.part)
	var tools_row := HFlowContainer.new()
	_shop_box.add_child(tools_row)
	for t in Career.TOOLS:
		var b := _button(tools_row, "%s %s" % [t.replace("_", " "), Career.fmt_money(Career.TOOLS[t])], buy_tool.bind(t))
		b.icon = ArtLibrary.ui("tools/" + t)
		b.disabled = c.has_tool(t)
	_shop_box.add_child(_label("Storage (sell):"))
	for i in c.inventory.size():
		var item: Dictionary = c.inventory[i]
		_button(_shop_box, "Sell %s  %d%% worn  %s" % [_item_name(item), roundi(item.wear),
			Career.fmt_money(Career.sell_value(item))], sell.bind(i)).icon = ArtLibrary.part(item.part)


func _shop_parts() -> Array[Part]:
	var out: Array[Part] = []
	for part in PartCatalog.all():
		if part.price > 0 and part.fits_car(Session.build.model):
			out.append(part)
	return out


## New parts with their price in the picked line.
func shop_part_labels() -> Array[String]:
	var out: Array[String] = []
	for part in _shop_parts():
		out.append("%s %s" % [part.display_name, Career.fmt_money(_shop_price(part, shop_line))])
	return out


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l


# --- jobs (career) --------------------------------------------------------------

func accept_job(id: int) -> String:
	return _job_done(Session.career.accept_job(id) if Session.career != null else "Career only")


func job_test(id: int, kind: String) -> Array[String]:
	var out: Array[String] = ["Career only"] if Session.career == null else Session.career.job_test(id, kind)
	_jobs_result = "\n".join(out)
	_job_done("")
	return out


func job_replace(id: int, slot: String) -> String:
	return _job_done(Session.career.job_replace(id, slot) if Session.career != null else "Career only")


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


func _build_jobs_panel() -> void:
	var p := _panel("jobs")
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(4, 4)
	scroll.size = Vector2(398, 244)
	p.add_child(scroll)
	_jobs_box = VBoxContainer.new()
	_jobs_box.custom_minimum_size = Vector2(384, 0)
	scroll.add_child(_jobs_box)


func _refresh_jobs() -> void:
	for ch in _jobs_box.get_children():
		ch.queue_free()
	var lines := job_lines()
	if Session.career == null:
		_jobs_box.add_child(_label(lines[0]))
		return
	for j in Session.career.jobs:
		var l := _label("%s #%d %s: \"%s\" - %s, due day %d%s%s" % ["BAY" if j.accepted else "Offer", j.id, j.customer,
			j.complaint, Career.fmt_money(j.pay), j.due_day, " (found)" if j.diagnosed else "", " (fixed)" if j.fixed else ""])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size = Vector2(380, 0)
		_jobs_box.add_child(l)
		var row := HBoxContainer.new()
		_jobs_box.add_child(row)
		if not j.accepted:
			_button(row, "Accept", accept_job.bind(j.id))
			continue
		for kind in Career.JOB_TEST_HOURS:
			_button(row, kind.left(5), job_test.bind(j.id, kind))
		var slot_pick := OptionButton.new()
		for slot in (load(Career.STOCK_MODEL) as CarModel).stock_parts:
			slot_pick.add_item(slot)
		row.add_child(slot_pick)
		_button(row, "Replace $150", func(): job_replace(j.id, slot_pick.get_item_text(maxi(slot_pick.selected, 0))))
		_button(row, "Deliver", deliver_job.bind(j.id))
	if _jobs_result != "":
		var r := _label(_jobs_result)
		r.autowrap_mode = TextServer.AUTOWRAP_WORD
		r.custom_minimum_size = Vector2(380, 0)
		_jobs_box.add_child(r)


# --- career race nights ---------------------------------------------------------

## In a career, pays tonight's entry; false (with race_message set) if it can't be paid.
func _career_entry(kind: String, v: Venue = null, opponent := "", stake := {}) -> bool:
	if Session.career == null:
		return true
	var why := Session.career.start_night(kind, v.id if v != null else "", opponent, stake)
	if why == Career.RAIDED:
		Session.save_build()
		why = "Police! The night is over before it started"
	if why != "":
		race_message = why
		_refresh()
		return false
	return true


## Back from a race night: prize money by the real result (none if left early), and the day ends.
func _settle_career_night() -> void:
	if Session.career == null:
		return
	Session.settle_career_night()
	Session.event = null
	if Session.last_night_message != "":
		race_message = Session.last_night_message
		Session.last_night_message = ""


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
	lines.append("Loan: %s of %s   (2%% a week, 10%% repaid with the bills)" % [Career.fmt_money(c.loan),
		Career.fmt_money(c.loan_limit())])
	lines.append("Tonight: " + c.conditions.summary() + ("   racing: " + c.night.kind if not c.night.is_empty() else ""))
	lines.append("%s mode%s" % [c.difficulty.capitalize(), "  - losing everything ends the career" if c.difficulty == "hardcore" else ""])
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
	if c == null or c.over:
		return
	if not c.pending_raid.is_empty():
		race_message = "Deal with the police first (RACE tab)"
		_refresh()
		return
	c.night = {}
	c.end_day()
	race_message = ""
	Session.save_build()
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


func _build_career_panel() -> void:
	var p := _panel("career")
	_career_label = Label.new()
	_career_label.position = Vector2(6, 4)
	p.add_child(_career_label)
	var row := HBoxContainer.new()
	row.position = Vector2(6, 226)
	p.add_child(row)
	_button(row, "Rest (end the day)", rest)
	_button(row, "Borrow $500", func(): borrow(Career.LOAN_STEP))
	_button(row, "Repay $500", func(): repay(mini(Career.LOAN_STEP, Session.career.loan) if Session.career != null else 0))


## Moves the career to another unlocked region (costs money and the day).
func travel(region_id: String) -> String:
	if Session.career == null:
		return "Career only"
	var why := Session.career.travel(region_id)
	if why == "":
		Session.venue_id = ""
		Session.save_build()
	race_message = why
	_refresh()
	return why


## Opponents offered on the RACE tab: call-out targets at a career strip, the region's drivers on
## the street, everyone in the sandbox.
func _opponent_ids() -> Array:
	var v := current_venue()
	if Session.career == null:
		return AiProfile.all().map(func(p): return p.id)
	var w := Session.career.world
	if v != null and v.legal and w.region != "finals":
		return w.callout_targets(w.region, Session.career.team_ids())
	return AiProfile.for_region(w.region).map(func(p): return p.id).filter(func(id): return not Session.career.team_ids().has(id))


func _refresh_race() -> void:
	_driver_pick.clear()
	_driver_pick.add_item("You drive")
	_driver_pick.set_item_metadata(0, "")
	_driver_pick.visible = Session.career != null and not Session.career.contracts.is_empty()
	if Session.career != null:
		for ct in Session.career.contracts:
			_driver_pick.add_item("Send " + AiProfile.get_profile(ct.id).display_name)
			_driver_pick.set_item_metadata(_driver_pick.item_count - 1, ct.id)
			if ct.id == Session.driver_id:
				_driver_pick.select(_driver_pick.item_count - 1)
	_raid_row.visible = Session.career != null and not Session.career.pending_raid.is_empty()
	_race_note.text = race_message
	_race_note.visible = race_message != ""
	_race_info.text = "\n".join(race_lines().filter(func(l): return race_message == "" or not l.contains(race_message)))
	_venue_pic.texture = _venue_strip(current_venue().id) if current_venue() != null else null
	_venue_pick.clear()
	for id in venue_ids():
		_venue_pick.add_item(WorldData.venue(id).display_name)
		_venue_pick.set_item_metadata(_venue_pick.item_count - 1, id)
		if id == current_venue().id:
			_venue_pick.select(_venue_pick.item_count - 1)
	var chosen: String = _opponent.get_item_metadata(_opponent.selected) if _opponent.selected >= 0 else ""
	_opponent.clear()
	for id in _opponent_ids():
		var prof := AiProfile.get_profile(id)
		if prof != null:
			_opponent.add_item("%s  %s" % [prof.display_name, "*".repeat(prof.skill)])
			_opponent.set_item_metadata(_opponent.item_count - 1, prof.id)
			if prof.id == chosen:
				_opponent.select(_opponent.item_count - 1)
	_stake_pick.visible = Session.career != null and current_venue() != null and not current_venue().legal
	_refresh_odds()
	_travel_pick.clear()
	_travel_pick.visible = Session.career != null
	if Session.career != null:
		for r in Session.career.world.unlocked:
			if r != Session.career.world.region:
				_travel_pick.add_item("%s ($%d)" % [WorldData.region(r).display_name, 300 * WorldData.region(r).number])
				_travel_pick.set_item_metadata(_travel_pick.item_count - 1, r)


func raid_pay_fine() -> String:
	if Session.career == null:
		return "Career only"
	var why := Session.career.raid_pay_fine()
	race_message = why if why != "" else "Fine paid - the night is over"
	Session.save_build()
	_refresh()
	return why


func raid_run() -> String:
	if Session.career == null:
		return "Career only"
	var msg := Session.career.raid_run()
	race_message = msg
	Session.save_build()
	_refresh()
	return msg


static func _money(n: float) -> String:
	return Career.fmt_money(roundi(n))


# --- dial-in brackets ---------------------------------------------------------

## What your car should run tonight at this venue (a steady driver's solo pass), for your dial-in.
func predicted_et() -> float:
	var v := current_venue()
	var spec := Session.tonight().apply(Session.build.to_spec()) if v == null or v.legal \
		else Session.tonight().street().apply(Session.build.to_spec())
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
		return _career_action("No room for their decal - take one off in STYLE")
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


func _build_drivers_panel() -> void:
	var p := _panel("drivers")
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(4, 4)
	scroll.size = Vector2(398, 244)
	p.add_child(scroll)
	_drivers_box = VBoxContainer.new()
	_drivers_box.custom_minimum_size = Vector2(384, 0)
	scroll.add_child(_drivers_box)


func _refresh_drivers() -> void:
	for ch in _drivers_box.get_children():
		ch.queue_free()
	if race_message != "" and Session.career != null:
		_drivers_box.add_child(_label("! " + race_message))
	_drivers_box.add_child(_label("\n".join(driver_lines())))
	var c := Session.career
	if c == null:
		return
	var row := HFlowContainer.new()
	_drivers_box.add_child(row)
	for ct in c.contracts:
		_button(row, "Release " + AiProfile.get_profile(ct.id).display_name, fire_driver.bind(ct.id)).icon = ArtLibrary.portrait(ct.id)
	var free := HFlowContainer.new()
	_drivers_box.add_child(free)
	for p in AiProfile.for_region(c.world.region):
		if p.hireable and c.contract(p.id).is_empty():
			_button(free, "Sign\n" + p.display_name.replace(" ", "\n"), hire_driver.bind(p.id)).icon = ArtLibrary.portrait(p.id)
	_drivers_box.add_child(_label("Garage staff (%d h a day now):" % int(c.day_hours())))
	for kind in Career.STAFF:
		var job: Dictionary = Career.STAFF[kind]
		if c.staff.has(kind):
			_button(_drivers_box, "Let the %s go" % kind, fire_staff.bind(kind))
		else:
			_button(_drivers_box, "Hire an %s: +%d h a day, %s a week" % [kind, int(job.hours), Career.fmt_money(job.wage)] if kind == "apprentice"
				else "Hire a %s: +%d h a day, %s a week, reputation %d" % [kind, int(job.hours), Career.fmt_money(job.wage), job.rep], hire_staff.bind(kind))
	_drivers_box.add_child(_label("Sponsors (%d of %d) - wins count with their decal on the car:" % [c.deals.size(), Career.MAX_DEALS]))
	for s in Career.SPONSOR_DEALS:
		var terms: Dictionary = Career.SPONSOR_DEALS[s]
		if not c.deal(s).is_empty():
			_button(_drivers_box, "Drop %s (%d of %d wins this week)" % [s, c.deal(s).wins, terms.wins], drop_sponsor.bind(s)).icon = _badge(s)
		else:
			_button(_drivers_box, "Sign %s: %s a week for %d wins, reputation %d" % [s, Career.fmt_money(terms.pay), terms.wins, terms.rep],
				sign_sponsor.bind(s)).icon = _badge(s)


## A sponsor's badge: "Vortex Oil" is art/sponsors/vortex_oil.png.
static func _badge(sponsor: String) -> Texture2D:
	return ArtLibrary.sponsor(sponsor)


# --- style (customisation) --------------------------------------------------------

## Body-shop work in a career: field -> [cost $, hours]. Fields not listed are free.
const LOOK_COSTS := {"body": [200, 2.0], "stripe_color": [200, 2.0], "roof": [200, 2.0], "stripe": [150, 1.0],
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


func _build_style_panel() -> void:
	var p := _panel("style")
	_style_car = CarView.new()
	_style_car.position = Vector2(150, 60)
	p.add_child(_style_car)
	_style_driver = DriverView.new()
	_style_driver.position = Vector2(170, 20)
	p.add_child(_style_driver)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(4, 70)
	scroll.size = Vector2(398, 178)
	p.add_child(scroll)
	_style_box = VBoxContainer.new()
	_style_box.custom_minimum_size = Vector2(384, 0)
	scroll.add_child(_style_box)


func _refresh_style() -> void:
	_style_car.model_id = Session.build.model.id
	_style_car.livery = Session.livery
	_style_car.queue_redraw()
	_style_driver.look = Session.driver_look
	_style_driver.queue_redraw()
	for ch in _style_box.get_children():
		ch.queue_free()
	var look_label := _label("\n".join(style_lines()))
	look_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_box.add_child(look_label)
	if style_message != "":
		_style_box.add_child(_label("! " + style_message))
	var l := Session.livery.to_dict()
	for f in Livery.COLOUR_FIELDS:
		_style_box.add_child(_pick_row(f, Array(Livery.PALETTE), str(l[f])))
	for f in Livery.OPTIONS:
		_style_box.add_child(_pick_row(f, Livery.OPTIONS[f], str(l[f])))
	_style_box.add_child(_pick_row("number", ["-1"] + range(100).map(func(i): return str(i)), str(l.number)))
	_style_box.add_child(_pick_row("ride", ["-2", "-1", "0", "1", "2"], str(l.ride)))
	var spons := HFlowContainer.new()
	_style_box.add_child(spons)
	for s in Livery.SPONSORS:
		var c := CheckBox.new()
		c.text = s
		c.icon = _badge(s)
		c.button_pressed = Session.livery.sponsors.has(s)
		c.toggled.connect(func(_on): style_pick("sponsor", s))
		spons.add_child(c)
	var nick_row := HBoxContainer.new()
	_style_box.add_child(nick_row)
	var nick := _edit(nick_row, "nickname", Session.driver_look.nickname, 100)
	_button(nick_row, "Set nickname", func(): style_pick("driver_nickname", nick.text))
	var dl := Session.driver_look.to_dict()
	_style_box.add_child(_pick_row("driver_skin", Array(DriverLook.SKINS), dl.skin))
	_style_box.add_child(_pick_row("driver_hair_style", Array(DriverLook.HAIR_STYLES), dl.hair_style))
	_style_box.add_child(_pick_row("driver_hair_color", Array(DriverLook.HAIR_COLOURS), dl.hair_color))
	_style_box.add_child(_pick_row("driver_helmet", Array(Livery.PALETTE), dl.helmet))
	_style_box.add_child(_pick_row("driver_suit", Array(Livery.PALETTE), dl.suit))


## A labelled OptionButton for one look field.
func _pick_row(field: String, options: Array, current: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_child(_label(field.trim_prefix("driver_").replace("_", " ")))
	var pick := OptionButton.new()
	pick.set_meta("look_field", field)
	var swatches := field in Livery.COLOUR_FIELDS or field in ["driver_helmet", "driver_suit", "driver_skin", "driver_hair_color"]
	for o in options:
		pick.add_item(str(o).replace("_", " "))
		pick.set_item_metadata(pick.item_count - 1, o)
		if swatches:
			pick.set_item_icon(pick.item_count - 1, _swatch(str(o)))
		if str(o) == current:
			pick.select(pick.item_count - 1)
	pick.item_selected.connect(func(i):
		var v = pick.get_item_metadata(i)
		style_pick(field, int(v) if field in ["number", "ride"] else v))
	row.add_child(pick)
	return row


## A compact tab button, so every tab fits down the 270 px screen.
func _nav_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 7)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("h_separation", 3)
	return b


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


static func _stake_name(s: String) -> String:
	if s == "":
		return "No stake"
	return "Pink slips" if s == "pink" else "Bet " + Career.fmt_money(s.get_slice(":", 1).to_int())


## The picked stake as the career takes it, with tonight's odds against `p`.
func _stake_against(p: AiProfile) -> Dictionary:
	if stake_pick == "pink":
		return {"type": "pink"}
	if stake_pick.begins_with("bet:"):
		return {"type": "bet", "amount": stake_pick.get_slice(":", 1).to_int(), "odds": odds_against(p)}
	return {}


## The best your car should do tonight on the street: sensible shifts (whatever the shift light says) and
## NOS from the gear that helps most, driven by you (a steady driver) or the driver you send.
func my_best_et() -> float:
	var v := current_venue()
	var spec := Session.tonight().street().apply(Session.build.to_spec())
	spec.shift_light_rpm = spec.rev_limiter_rpm - 150.0
	var d := _sent_driver()
	var driver: AiProfile = AiProfile.get_profile(d if d != "" else "veteran").duplicate()
	var best := INF
	for gear in [1, 2, 3]:
		driver.nos_from_gear = gear
		best = minf(best, AiDriver.typical_et(driver, spec, v.finish_m if v != null else Timeslip.QUARTER_M))
	return best


## The last odds worked out and what for (two cars' runs are simulated: too slow for every refresh).
var _odds_key := 0
var _odds := 1.0


## What a bet pays against `p` tonight, from what both cars should run.
func odds_against(p: AiProfile) -> float:
	var v := current_venue()
	var key := hash([p.id, v.id if v != null else "", _sent_driver(), CarSave.to_dict(Session.build, Session.livery), Session.tonight().to_dict()])
	if key == _odds_key:
		return _odds
	var theirs := Session.tonight().street().apply(p.build().to_spec())
	_odds_key = key
	_odds = Career.bet_odds(my_best_et(), AiDriver.typical_et(p, theirs, v.finish_m if v != null else Timeslip.QUARTER_M))
	return _odds


## The picked rival: face, car in its paint, and a line about them.
func _refresh_rival() -> void:
	var p := AiProfile.get_profile(_opponent.get_item_metadata(_opponent.selected)) if _opponent.selected >= 0 else null
	_rival_face.texture = ArtLibrary.portrait(p.id) if p != null else null
	_rival_car.texture = CarThumb.texture(p.car_id(), p.look()) if p != null else null
	_rival_text.text = "%s\n%s\n%s" % [p.display_name, CarCatalog.get_model(p.car_id()).display_name, p.personality] if p != null else ""


## A strip of the venue's backdrop (the part above the road), at its own size.
static func _venue_strip(venue_id: String) -> Texture2D:
	var tex := ArtLibrary.backdrop(venue_id)
	if tex == null:
		return null
	var a := AtlasTexture.new()
	a.atlas = tex
	a.region = Rect2(0, 82, tex.get_width(), 52)
	return a


func _refresh_odds() -> void:
	_refresh_rival()
	_odds_label.text = ""
	if not _stake_pick.visible or stake_pick == "" or _opponent.selected < 0:
		return
	var p := AiProfile.get_profile(_opponent.get_item_metadata(_opponent.selected))
	if p == null:
		return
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
	return "%s  %s  %d%% worn%s%s" % [b.model.display_name, CarAge.km_text(b.km), roundi(wear), "  %d upgrade%s" % [extras, "" if extras == 1 else "s"] if extras > 0 else "",
		"  %d known faults" % known if known > 0 else ""]


## A car line with its name on a line of its own (beside the picture there is little width left).
static func _two_lines(line: String) -> String:
	var at := line.find("  ")
	return line if at < 0 else line.left(at) + "\n" + line.substr(at + 2)


## A saved car's picture in its paint.
func _car_picture(d: Dictionary) -> TextureRect:
	return _picture(CarThumb.texture(str(d.get("model", "")), Livery.from_dict(d.get("livery"))))


## A picture at its own size (pixel art is never stretched).
func _picture(tex: Texture2D) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _refresh_cars() -> void:
	_car_stage.show_car(Session.build, Session.livery)
	for ch in _cars_box.get_children():
		ch.queue_free()
	if cars_message != "":
		_cars_box.add_child(_label("! " + cars_message))
	var c := Session.career
	if c == null:
		var pick := HBoxContainer.new()
		_cars_box.add_child(pick)
		pick.add_child(_label("Sandbox - start from another car:"))
		var cond := OptionButton.new()
		for o in [["new", "New"], ["used", "Used (90,000 km)"], ["worn", "Worn out (220,000 km)"]]:
			cond.add_item(o[1])
			cond.set_item_metadata(cond.item_count - 1, o[0])
			if o[0] == sandbox_condition:
				cond.select(cond.item_count - 1)
		cond.item_selected.connect(func(i): sandbox_condition = cond.get_item_metadata(i))
		pick.add_child(cond)
		for kind in CarCatalog.CATEGORIES:
			_cars_box.add_child(_label(kind))
			var flow := HFlowContainer.new()
			_cars_box.add_child(flow)
			for m in CarCatalog.in_category(kind):
				var b := _button(flow, m.display_name, pick_model.bind(m.id))
				b.icon = CarThumb.texture(m.id)
				b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
				b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	_cars_box.add_child(_label("Worth %s.  Garage: %d of %d places" % [Career.fmt_money(Career.car_value(Session.build)), c.cars.size() + 1, c.bays()]))
	for i in c.cars.size():
		var row := HBoxContainer.new()
		_cars_box.add_child(row)
		row.add_child(_car_picture(c.cars[i]))
		row.add_child(_label(_two_lines(car_line(c.cars[i]))))
		_button(row, "Drive", drive_car.bind(i))
		_button(row, "Sell " + Career.fmt_money(Career.car_sell_price(CarSave.parse(c.cars[i]))), sell_car.bind(i))
	_dealer_row(c)
	_cars_box.add_child(_label("Used cars today (cheaper; tired, and may hide faults):"))
	for i in c.car_offers.size():
		var o: Dictionary = c.car_offers[i]
		var row := HBoxContainer.new()
		_cars_box.add_child(row)
		row.add_child(_car_picture(o.car))
		_button(row, "%s: %s\n%s" % [o.kind.capitalize(), _two_lines(car_line(o.car)), Career.fmt_money(o.price)], buy_car.bind(i))
		var look := _button(row, "Inspected" if o.get("inspected", false) else "Inspect $%d" % Career.INSPECT_COST, inspect_car.bind(i))
		look.disabled = o.get("inspected", false)


## The dealer: every model new, at full price, with its picture and what new means.
func _dealer_row(c: Career) -> void:
	_cars_box.add_child(_label("New cars (0 km, full power, wear slower, %d-day warranty):" % Career.WARRANTY_DAYS))
	var row := HBoxContainer.new()
	_cars_box.add_child(row)
	var shown := _picture(null)
	shown.custom_minimum_size = Vector2(142, 46)
	row.add_child(shown)
	var col := VBoxContainer.new()
	row.add_child(col)
	var pick := OptionButton.new()
	for m in CarCatalog.all():
		pick.add_item("%s  %s" % [m.display_name, m.category])
		pick.set_item_metadata(pick.item_count - 1, m.id)
		if m.id == _dealer_model:
			pick.select(pick.item_count - 1)
	col.add_child(pick)
	var buy := _button(col, "", func(): buy_new_car(_dealer_model))
	var show_model := func(i: int) -> void:
		_dealer_model = pick.get_item_metadata(i)
		var price := Career.new_car_price(CarCatalog.get_model(_dealer_model))
		shown.texture = CarThumb.texture(_dealer_model)
		buy.text = "Buy new  %s" % Career.fmt_money(price)
		buy.disabled = price > c.money
	pick.item_selected.connect(show_model)
	show_model.call(maxi(pick.selected, 0))
