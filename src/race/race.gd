extends Node2D
## The race screen. Solo mode (no Session.event): one DragRun, as in stage 1.
## Event mode: the next race of Session.event (heads-up, bracket round or 8-wide) as a MultiRace —
## the human lane reads the input map (keyboard / gamepad / mouse), other lanes are AI drivers.
## Online mode: the race the friends server sent (Net), as a NetRace — own car local, friends' cars
## from their snapshots; results come from the server.

const DT := 1.0 / 120.0
const GARAGE_SCENE := "res://src/garage/garage.tscn"
const RACE_SCENE := "res://src/race/race.tscn"
const PX_PER_M := 24.0
const GROUND_Y := 214.0
const CAMERA_LEAD_PX := 80.0
const BRAKE_DECEL_MPS2 := 8.0
const ROLL_OUT_DECEL_MPS2 := 6.0
const SKY_COLOR := Color("1b1f3a")
const LANE_COLORS := [Color("c8282d"), Color("2d6ac8"), Color("e0b020"), Color("2da84a"),
	Color("9a3cc8"), Color("e0702a"), Color("30b8c0"), Color("d0d0d0")]

## The human's run (solo or their lane in an event race). HUD and timeslip follow it.
var run: DragRun
var race: MultiRace = null
var race_def := {}
var human_lane := 0
var tree_type := ChristmasTree.TreeType.PRO
var spec: CarSpec
var track_view: TrackView
## The venue's night scene behind the strip.
var backdrop: BackdropView
var car_view: CarView
var lane_views: Array[CarView] = []
var camera: Camera2D
## Breakdowns and animals, as you see and hear them.
var mishaps: MishapShow
## Smoke and flames, the screen overlay, and how hard the camera is shaking (0..1). All for show.
var fx: RaceFx
var overlay: RaceOverlay
var trauma := 0.0
## The race from the driver's seat, over the side view while it is on.
var cockpit: CockpitView
var sound: RaceSound
## The steps of the first run (Session.lesson), and the menu while it is open.
var lesson: Lesson = null
var menu: GameMenu = null
## Engine revs of every lane as shown and heard: past the finish they fall with the car.
var shown_revs := PackedFloat32Array()
var _shake := RandomNumberGenerator.new()
var _was_shifting: Array[bool] = []
var _was_running: Array[bool] = []
var _was_broken: Array[bool] = []
var _surprise_shown := false
## Until when a second press gives the race up (ms), and whether the throttle was let go since the car is staged.
var _leaving_until := 0
var _creep_again := false
var hud: Hud
var timeslip_panel: TimeslipPanel
## Replaced in tests; switches scenes in the game.
var scene_changer: Callable = func(path: String): Fade.go(path)
## Test seam: when valid, called with the human's DragRun instead of reading the input map.
var human_input_override: Callable
## Clickable race buttons: "restart", "tree", "meet", "garage".
var buttons := {}
## The online race being shown (online mode), or null.
var net_race: NetRace = null

var _ai_drivers := {}  ## lane -> AiDriver
## Mouse-wheel notches waiting to be used as shifts (one per tick); fractional for trackpads.
var _wheel_up := 0.0
var _wheel_down := 0.0
var _view_front: Array[float] = []
var _coast: Array[float] = []
var _human_done := false
var _results_shown := false
var _ui: CanvasLayer
var _online := false
var _next_sent := false
var _lost_shown := false
var _pit_panel: PanelContainer = null
## Which lane to take (LaneCard), while that is the question. The race waits.
var lane_card: LaneCard = null
## The lane every car is in for this race (Lanes.LEFT, RIGHT), -1 = it doesn't matter; and how far ahead of the line it stands.
var _sides: Array[int] = []
var _ahead: Array[float] = []
var _jumped := false
## Drives your car when you sent a contracted driver (you watch).
var _driver_ai: AiDriver = null
## The recorded pass in the second lane of a solo run, or null.
var _ghost_run: GhostRun = null
## Today's run (Session.begin_today), or null; and the ghosts a test drive can race.
var _today: TodayTry = null
var _ghosts := NextGhost.new()
var _ghost_card: TodayCard = null


func _ready() -> void:
	RenderingServer.set_default_clear_color(SKY_COLOR)
	if not Net.pending_race.is_empty():
		Session.end_today()  # a friends race takes over
	elif Session.is_today():
		_today = TodayTry.new(self)
	spec = Session.build.to_spec()
	track_view = TrackView.new()
	track_view.px_per_m = PX_PER_M
	track_view.ground_y = GROUND_Y
	backdrop = BackdropView.new()
	_testing = Session.test_drive_m > 0.0 and Session.event == null and Net.pending_race.is_empty()
	backdrop.venue_id = TestGround.ID if _testing else (Session.venue_id if Session.venue_id != "" else "harlan_dragway")
	track_view.venue_id = backdrop.venue_id
	var at := WorldData.venue(backdrop.venue_id)
	track_view.flag_start = at != null and at.flag_start
	add_child(backdrop)
	add_child(track_view)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()
	fx = RaceFx.new()
	fx.z_index = 20
	fx.ground_y = GROUND_Y
	add_child(fx)
	_ui = CanvasLayer.new()
	add_child(_ui)
	cockpit = CockpitView.new()
	cockpit.visible = Settings.driver_view
	_ui.add_child(cockpit)
	sound = RaceSound.new()
	add_child(sound)
	Sound.ambience("crowd" if not _testing else ("crickets" if Session.phase() in ["evening", "night"] else "birds"))
	overlay = RaceOverlay.new()
	_ui.add_child(overlay)
	hud = Hud.new()
	_ui.add_child(hud)
	mishaps = MishapShow.new()
	mishaps.race = self
	mishaps.fx = fx
	mishaps.overlay = overlay
	mishaps.cockpit = cockpit
	add_child(mishaps)
	_ui.add_child(mishaps.signs)
	timeslip_panel = TimeslipPanel.new()
	_ui.add_child(timeslip_panel)
	_build_buttons(_ui)
	if Session.lesson:
		lesson = Lesson.new()
		hud.taught = true
		_ui.add_child(lesson)
		lesson.done.connect(go_to_garage)
		lesson.again.connect(func():
			start_new_run(Time.get_ticks_usec())
			lesson.restart())
	_online = Session.event == null and not Net.pending_race.is_empty()
	start_new_run(Time.get_ticks_usec())


func is_online_mode() -> bool:
	return _online


func is_event_mode() -> bool:
	return Session.event != null


func start_new_run(seed: int) -> void:
	if _road_week():
		var no := RoadWeek.line_up(Session.career, Session.build)
		Session.save_build()  # the hour is gone, even if the game is closed now
		if no != "":
			_results_shown = true
			run = null
			timeslip_panel.show_results("Road Week", [no] as Array[String], null, _key("garage") + " - back to the pits")
			return
	if not _online and not is_event_mode() and _career_test_night():
		if Session.test_passes >= _passes():
			_results_shown = true
			run = null
			timeslip_panel.show_results("Qualifying" if Session.career.night.get("kind") == "qualifying" else ("Speed run" if _speed_run() else "Test night"),
					["Best: %.0f km/h, worth %s" % [Units.kmh(float(Session.career.night.get("best_mph", 0.0))), Career.fmt_money(Under.speed_prize(float(Session.career.night.get("best_mph", 0.0))))] if _speed_run() else "The strip is closed - 3 passes a night"] as Array[String], null, _key("garage") + " - garage" + _meet_hint())
			_update_buttons()
			return
	_human_done = false
	_shift_point = null
	_results_shown = false
	_ghost_run = null
	if _ghost_card != null:
		_ghost_card.queue_free()
		_ghost_card = null
	_close_lane_card()
	_jumped = false
	timeslip_panel.visible = false
	fx.clear()
	overlay.clear()
	mishaps.start()
	trauma = 0.0
	_lead = CAMERA_LEAD_PX
	_wheel_up = 0.0
	_wheel_down = 0.0
	hud.brake_on = false
	if _online:
		if Net.pending_race.is_empty() and net_race != null:
			return
		_build_online_race(Net.pending_race)
		Net.pending_race = {}
	elif is_event_mode():
		if race_def.is_empty():
			race_def = Session.event.pending_human_race()
		if race_def.is_empty():
			_show_event_over()
			return
		Session.event.lanes.settle(Session.event, race_def)
		_build_event_race(seed)
	elif _today != null:
		race = null
		human_lane = 0
		_driver_ai = null
		run = _today.line_up(seed)
		if run == null:
			return
		spec = run.car.spec
		_ghost_run = _ghost_beside(run)
		_set_lane_views(1 if _ghost_run == null else 2)
	else:
		race = null
		human_lane = 0
		var v := WorldData.venue(track_view.venue_id)
		var night := Session.night_at(v) if _speed_run() else Session.tonight()
		spec = night.apply(Session.race_spec(), _solo_lane())  # wear and faults change between passes
		var far: float = v.finish_m if _speed_run() else (Session.test_drive_m if _testing else Timeslip.QUARTER_M)
		Mishap.before_run(spec, Session.build, far, {"air": night.air_c, "launches": _runs_here}, _runs_here == 0 and Session.test_passes == 0,
				_testing or (v != null and not v.legal), v != null and v.roofed)
		run = DragRun.new(spec, ChristmasTree.TreeType.FLAG if _speed_run() else tree_type, seed)
		if _speed_run():
			run.finish_m = v.finish_m
		elif _testing:
			run.finish_m = Session.test_drive_m
			if _tested > 0 and Session.career != null:
				Session.career.trip(TestGround.AGAIN_MIN)
			_tested += 1
		_driver_ai = null
		if _driver_qualifies():
			_driver_ai = AiDriver.new(AiProfile.get_profile(Session.driver_id), seed)
		_ghost_run = null
		if _testing and Session.test_against != NextGhost.NOBODY:
			Session.ghost = _ghosts.for_test(Session.test_against, spec, run.finish_m)
			_ghost_run = _ghost_beside(run)
		elif _driver_ai == null and not Session.ghost.is_empty():
			var theirs := NetProtocol.spec_from_dict(Session.ghost.car)
			_ghost_run = GhostRun.new(theirs if theirs != null else spec, Session.ghost)
		_set_lane_views(1 if _ghost_run == null else 2)
	hud.run = run
	if net_race != null:
		hud.lanes = net_race.lanes
	else:
		hud.lanes = race.lanes if race != null else ([] as Array[DragRun])
	hud.human_lane = human_lane
	if is_event_mode() and Session.event.surprise != "" and not _surprise_shown:
		_surprise_shown = true
		overlay.show_banner(Session.event.surprise, Color("ffb020"), 4.5, 76.0)
	hud.watch_text = "Watching %s - pit calls between runs" % AiProfile.get_profile(Session.event.driver_id).display_name \
		if _driver_ai != null and is_event_mode() and race != null else ""
	if _driver_ai != null and race == null and net_race == null:
		hud.watch_text = "%s is qualifying your car" % _driver_ai.profile.display_name
	if _road_week():
		hud.watch_text = RoadWeek.strip_text(Session.career, Session.build)
	if _today != null:
		hud.watch_text = _today.words()
	elif _testing and _ghost_run != null:
		hud.watch_text = TodayTry.against(Session.ghost)
	var dry := Fuel.short_of_money(Session.build, Session.career)
	if dry != "":
		hud.watch_text = dry  # it matters more than who drives
	hud.ahead = _ahead
	hud.lane_text = Session.event.lanes.told(Session.event, race_def) if is_event_mode() and race != null else ""
	hud.start_hint = _break_hint()
	_update_buttons()
	_update_views()
	if is_event_mode() and race != null and Session.event.lanes.asks():
		lane_card = LaneCard.open(_ui, Session.event, race_def)
		lane_card.chosen.connect(take_lane.bind(seed))
		hud.slip_out = true  # what to do next comes after this


## Your word on the lanes (-1 = let them choose), and the cars line up.
func take_lane(lane: int, seed: int) -> void:
	var ev := Session.event
	if lane < 0:
		ev.lanes.let_them(ev, race_def, Session.career)
	else:
		ev.lanes.take(race_def, ev.lanes.who, lane)
	start_new_run(seed)


func _close_lane_card() -> void:
	if lane_card != null:
		lane_card.queue_free()
		lane_card = null


## Alone on a strip you are on the right. The airfield road is the same all over.
func _solo_lane() -> int:
	return -1 if _testing or Session.lesson else Lanes.SOLO


## On a grudge night somebody may have the break: what to do then.
func _break_hint() -> String:
	var gr := race as GrudgeRace
	if gr == null or gr.break_lane < 0 or human_lane < 0:
		return ""
	if Settings.brake_once:
		return ("Your break: press TRANSBRAKE (%s) again when you like" if gr.break_lane == human_lane else "Their break: press TRANSBRAKE (%s) again when they move") % _key("transbrake")
	return ("Your break: let go of TRANSBRAKE (%s) when you like" if gr.break_lane == human_lane else "Their break: let go of TRANSBRAKE (%s) when they move") % _key("transbrake")


## Alone on the airfield road, for the sake of knowing (TestGround).
var _testing := false
var _tested := 0
## Your runs since you came here, one right after the other.
var _runs_here := 0


## Alone through the Long Tunnel for money (Under).
func _speed_run() -> bool:
	return Session.career != null and not is_event_mode() and not _online and Session.career.night.get("kind") == "speed_run"


## A pass that counts for Road Week: alone, against the clock.
func _road_week() -> bool:
	return Session.career != null and not is_event_mode() and not _online and Session.career.night.get("kind") == "road_week"


func _passes() -> int:
	return Under.SPEED_TRIES if _speed_run() else 3


func read_input() -> RunInput:
	var i := RunInput.make(
		Input.get_action_strength("throttle"),
		_brake(),
		Input.is_action_just_pressed("shift_up") or _wheel_up >= 1.0,
		Input.is_action_just_pressed("shift_down") or _wheel_down >= 1.0,
		Input.is_action_pressed("nos"))
	if _wheel_up >= 1.0:
		_wheel_up -= 1.0
	if _wheel_down >= 1.0:
		_wheel_down -= 1.0
	return stop_at_the_beam(i)


## The transbrake as the player has it (Settings.brake_once): held down, or one press on and the next one off. Once the car has left
## it means nothing more.
func _brake() -> bool:
	var down := Input.is_action_pressed("transbrake")
	var pressed := down and not _brake_was  # a press, however long it is held
	_brake_was = down
	if not Settings.brake_once:
		return down
	if run == null or run.phase >= DragRun.Phase.RUNNING:
		hud.brake_on = false
	elif pressed:
		hud.brake_on = not hud.brake_on
	return hud.brake_on


var _brake_was := false


## Rolling up with the throttle held stops when the car is staged. Let go and press again to creep in deeper.
func stop_at_the_beam(i: RunInput) -> RunInput:
	if run == null or run.phase != DragRun.Phase.STAGED:
		_creep_again = false
	elif not i.transbrake:
		if i.throttle < 0.1:
			_creep_again = true
		elif not _creep_again:
			i.throttle = 0.0
	return i


## Mouse wheel notches press and release in one frame, so they are latched here for read_input.
func _input(event: InputEvent) -> void:
	var pit_key := event.is_action_pressed("pit") and not event.is_echo()
	if _pit_panel == null and pit_key and pit_allowed():
		get_viewport().set_input_as_handled()
		pit_open()
		return
	if _pit_panel != null and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		pit_close()
		return
	if menu == null and _pit_panel == null and not event.is_echo() and (event.is_action_pressed("menu") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE)):
		get_viewport().set_input_as_handled()
		open_menu()
		return
	if event is InputEventMouseButton and event.pressed:
		var notch: float = event.factor if event.factor > 0.0 else 1.0
		match KeyBinds.wheel_action(event.button_index):
			"shift_up":
				_wheel_up += notch
			"shift_down":
				_wheel_down += notch


## R: solo → restart the pass. Event → after the race, go on; during it, forfeit (a race can't
## be wiped and re-run, so a red light still loses).
func restart() -> void:
	if lane_card != null and is_event_mode():  # given up before it was chosen
		_close_lane_card()
	if _online:
		_online_restart()
	elif _today != null:
		if _today.tries_left() > 0:
			start_new_run(Time.get_ticks_usec())
		else:
			overlay.show_banner("This was your last try today" if _human_done else "This is your last try: there is no restart", Color("ffb22e"), 4.0, 60.0)
	elif not is_event_mode():
		_wear_if_abandoned()
		var ruined := Mishap.refusal(Session.build)
		if ruined != "" and _human_done:
			overlay.show_banner(ruined, Color("ff6b5e"), 5.0, 60.0)
			return
		start_new_run(Time.get_ticks_usec())
	elif _results_shown:
		continue_event()
	elif _driver_ai != null:
		return  # your driver is racing; nothing to forfeit from the pit wall
	elif run != null and run.phase != DragRun.Phase.FINISHED:
		run.disqualify("Forfeit")
		_update_buttons()


func continue_event() -> void:
	race_def = {}
	start_new_run(Time.get_ticks_usec())


## The tree type is fixed for the whole of an event.
func toggle_tree() -> void:
	if is_event_mode() or _online or _speed_run() or _today != null:
		return
	_wear_if_abandoned()
	tree_type = ChristmasTree.TreeType.FULL if tree_type == ChristmasTree.TreeType.PRO \
		else ChristmasTree.TreeType.PRO
	start_new_run(Time.get_ticks_usec())


func go_to_garage() -> void:
	if Session.lesson:
		scene_changer.call(Session.end_lesson())
		return
	if _today != null and _trying() and not _sure("Leaving uses up this try. Press again to leave"):
		return
	# Leaving before the line gives the race up. With money or the car on it, only the second press does.
	var staked: bool = Session.career != null and not Session.career.night.get("stake", {}).is_empty()
	var driving := run != null and run.phase != DragRun.Phase.FINISHED
	if is_event_mode() and Session.career != null and not Session.career.night.is_empty():
		var still_in: bool = _results_shown and Session.event != null and not Session.event.is_done() and Session.event.human_alive()
		if staked and driving and not _results_shown and not _sure("Leaving gives up the race and what you put on it. Press again to leave"):
			return
		if still_in and not _sure("You're through to the next round. Leaving gives up the prize. Press again to leave"):
			return
	_give_up()


## Is a race on that leaving would lose?
func is_racing() -> bool:
	return run != null and run.phase != DragRun.Phase.FINISHED and not _results_shown and (is_event_mode() or (_online and net_race != null and net_race.is_racing()))


## Out of the race, whatever it costs (go_to_garage asks first when something is at stake).
func _give_up() -> void:
	if _today != null:
		scene_changer.call(Session.today_back())
		return
	_finish_if_you_have()
	_wear_if_abandoned()
	if net_race != null and net_race.is_racing() and not _results_shown:
		var mine := net_race.my_run()
		if mine.phase != DragRun.Phase.FINISHED:
			net_race.forfeit()
			Net.send(net_race.result_payload())
	if not _online and not Session.lesson and Session.place in ["meet", "under"] and (Session.career == null or Session.career.night.is_empty()):
		Session.place = "garage"  # home: the meet has its own button
	Session.close_night()
	scene_changer.call(GARAGE_SCENE)


## Where "back to the meet" goes after this race ("meet" or "under"), or "" when it can't: only from a meet, and in a
## career only while the night goes on (Career.night_goes_on).
func meet_place() -> String:
	if Session.lesson or _online or _testing or _road_week() or not Session.place in ["meet", "under"]:
		return ""
	var c := Session.career
	if c == null:
		return Session.place
	if c.over:
		return ""
	if c.night.is_empty():
		return Session.place if Session.night_open and Session.night_open_day == c.day else ""
	return Session.place if c.night_goes_on() else ""


## Back to the meet the race came from, for another (the M key). In a career the event is settled first and the
## night goes on; leaving a race you are still in gives it up, so that takes two presses.
func back_to_meet() -> void:
	var to := meet_place()
	if to == "" or is_racing():
		return
	var still_in: bool = is_event_mode() and _results_shown and Session.event != null and not Session.event.is_done() and Session.event.human_alive()
	if still_in and not _sure("You're through to the next round. Leaving gives up the prize. Press again to leave"):
		return
	_finish_if_you_have()
	_wear_if_abandoned()
	var under := Session.underground
	if Session.career != null and not Session.career.night.is_empty():
		Session.settle_career_night(true)
		if not Session.night_open:  # the night couldn't go on after all
			_give_up()
			return
	Session.place = to
	Session.underground = under and to == "meet"
	FlightLog.mark("back to the " + to)
	scene_changer.call(GARAGE_SCENE)


## True on the second press within five seconds; the first one only says what it would do.
func _sure(what: String) -> bool:
	if Time.get_ticks_msec() < _leaving_until:
		_leaving_until = 0
		return true
	_leaving_until = Time.get_ticks_msec() + 5000
	overlay.show_banner(what, Color("ff6b5e"), 5.0, 60.0)
	return false


## The restart key or button: in a race it gives up, so that takes two presses.
func ask_restart() -> void:
	if _today != null and _trying() and _today.tries_left() > 0 and not _sure("Press again to give up this try"):
		return
	var racing: bool = run != null and run.phase != DragRun.Phase.FINISHED and not _results_shown and _driver_ai == null and (is_event_mode() or (_online and net_race != null and net_race.is_racing()))
	if not racing or _sure("Press again to give up the race"):
		restart()


## A try at today's run that isn't over.
func _trying() -> bool:
	return run != null and run.phase != DragRun.Phase.FINISHED


## Leaving (or closing the game) after you crossed the line: the others finish first, so the result
## counts. Leaving before that is still giving up.
func _finish_if_you_have() -> void:
	if race == null or net_race != null or not is_event_mode() or _results_shown or run.phase != DragRun.Phase.FINISHED:
		return
	var guard := 0
	while not race.is_finished() and guard < 120 * 60:
		_step_event()
		guard += 1
	if race.is_finished() and not _results_shown:
		_show_race_results()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_finish_if_you_have()


func _build_buttons(ui: CanvasLayer) -> void:
	var box := HBoxContainer.new()
	box.position = Vector2(300, 4)
	box.theme = PixelSkin.theme()
	ui.add_child(box)
	box.resized.connect(func(): box.position.x = minf(300.0, 476.0 - box.size.x))  # long key names stay on the screen
	for b_spec in [["menu", _key("menu") + " menu", open_menu], ["restart", _key("restart") + " restart", ask_restart], ["tree", _key("toggle_tree") + " tree", toggle_tree], ["view", _key("view") + " view", toggle_view], ["pit", _key("pit") + " pit stop", pit_open],
			["meet", _key("meet") + " meet", back_to_meet], ["garage", _key("garage") + " leave", go_to_garage]]:
		var b := Button.new()
		b.text = b_spec[1]
		b.focus_mode = Control.FOCUS_NONE  # Space is the transbrake; never let it click a button
		b.add_theme_font_size_override("font_size", 8)
		b.pressed.connect(b_spec[2])
		box.add_child(b)
		buttons[b_spec[0]] = b


## The menu over a race: settings, glossary, and the way out. A race against the computer waits while it is open.
func open_menu() -> void:
	if menu != null:
		return
	var racing := is_racing()
	var staked: bool = Session.career != null and not Session.career.night.get("stake", {}).is_empty()
	var out := ("Leave" if _today == null or not _trying() else "Leave: this uses up the try") if not racing else ("Give up and leave: you lose what you put on it" if staked else "Give up the race and leave")
	var extra := [["leave", out, func():
		if _today != null:
			_give_up()
			return
		if Session.lesson:
			go_to_garage()
		else:
			_give_up(), racing]]
	if racing and _driver_ai == null:
		extra.push_front(["forfeit", "Give up this race, stay here", restart, true])
	var was := is_physics_processing()
	if net_race == null:
		set_physics_process(false)
		sound.hush()
	menu = GameMenu.open(_ui, "Race", "Keep racing" if racing else "Go on", extra)
	menu.closed.connect(func():
		menu = null
		if was:
			set_physics_process(true))


func _build_event_race(seed: int) -> void:
	var ev: RaceEvent = Session.event
	var specs: Array[CarSpec] = []
	_ai_drivers.clear()
	human_lane = -1
	for k in race_def.entrants.size():
		var e: Dictionary = ev.entrants[race_def.entrants[k]]
		if e.is_human:
			human_lane = k
			var cond: Conditions = ev.conditions if ev.conditions != null else Conditions.standard()
			var mine := cond.apply(Session.race_spec(), ev.lanes.side_of(race_def.entrants[k]))
			EngineHeat.apply(mine, ev.engine_c)
			if ev.driver_id != "" and ev.plan.get("soft_launch", false):
				mine.launch_rpm = maxf(mine.idle_rpm + 500.0, mine.launch_rpm - 800.0)
			specs.append(mine)
			_driver_ai = null
			if ev.driver_id != "" and AiProfile.get_profile(ev.driver_id) != null:
				_driver_ai = AiDriver.new(AiProfile.get_profile(ev.driver_id), seed * 8 + k)
				_driver_ai.set_plan(ev.plan)
				_driver_ai.nos_from = _driver_nos_from(ev.plan, _driver_ai.profile)
		else:
			specs.append(ev.race_spec(race_def.entrants[k]))
			_ai_drivers[k] = AiDriver.new(e.profile, seed * 8 + k)
	Mishap.before_race(ev, race_def.entrants, specs, _runs_here)
	if ev.no_times:
		race = GrudgeRace.new(specs, seed, ev.finish_m, race_def.entrants.map(func(i): return ev.ahead.get(i, 0.0)), race_def.entrants.find(ev.break_for), ev.break_for == race_def.entrants[human_lane])
	else:
		race = MultiRace.new(specs, ev.tree_type, seed, ev.finish_m, ev.race_delays(race_def.entrants), ev.race_dials(race_def.entrants))
	run = race.lanes[maxi(human_lane, 0)]
	if human_lane >= 0 and Mishap.refusal(Session.build) != "":  # broken in the run before: the other one drives alone
		run.disqualify("The car is ruined")
	_set_lane_views(specs.size())


func _set_lane_views(n: int) -> void:
	for v in lane_views:
		v.queue_free()
	lane_views.clear()
	_view_front.clear()
	_coast.clear()
	for list in [_was_shifting, _was_running, _was_broken]:
		list.resize(n)
		list.fill(false)
	_note_lanes(n)
	track_view.set_lanes(n, lane_spacing(n))
	track_view.finish_m = (run.finish_m + _ahead[clampi(human_lane, 0, n - 1)]) if run != null else Timeslip.QUARTER_M
	track_view.queue_redraw()
	var names := _lane_names(n)
	for i in n:
		var v := CarView.new()
		v.body_color = LANE_COLORS[display_order(i) % LANE_COLORS.size()]
		v.scale = Vector2.ONE * (1.0 if n <= 2 else 0.5)
		v.label = names[i]
		v.own_smoke = false
		v.model_id = CarCatalog.id_for_name(_lane_car_name(i))
		if net_race != null and i < net_race.looks.size():
			v.livery = Livery.from_dict(net_race.looks[i])
			if i < net_race.fits.size():
				v.tyre_part = net_race.fits[i][0]
				v.wheel_part = net_race.fits[i][1]
			if net_race.rival_cars[i] != "":
				v.model_id = net_race.rival_cars[i]
		if race != null and net_race == null and is_event_mode():
			var e: Dictionary = Session.event.entrants[race_def.entrants[i]]
			if not e.is_human and e.profile != null:
				v.livery = e.profile.look()
				v.model_id = e.profile.car_id()
				v.tyre_part = e.profile.tyres()
				v.wheel_part = e.profile.wheels()
		if _ghost_run != null and race == null and net_race == null and i == 1:
			v.livery = Livery.from_dict(Session.ghost.look)
			var fit := WheelArt.clean_fit(Session.ghost.get("fit"))
			v.tyre_part = fit[0]
			v.wheel_part = fit[1]
			v.modulate.a = 0.6
		v.z_index = n - _row(i)  # the front lane draws on top
		add_child(v)
		lane_views.append(v)
		_view_front.append(DragRun.START_FRONT_M)
		_coast.append(0.0)
	car_view = lane_views[clampi(human_lane, 0, n - 1)]
	if human_lane >= 0 and (net_race == null or net_race.my_lane >= 0):
		car_view.livery = Session.livery
		car_view.tyre_part = Session.build.parts.tyres.id if Session.build.parts.has("tyres") else ""
		car_view.wheel_part = Session.build.parts.wheels.id if Session.build.parts.has("wheels") else ""


## The display name of the car in lane `i` (it travels with the car, online too).
func _lane_car_name(i: int) -> String:
	var runs: Array[DragRun] = [run] as Array[DragRun]
	if _ghost_run != null and race == null:
		runs.append(_ghost_run)
	if net_race != null:
		runs = net_race.lanes
	elif race != null:
		runs = race.lanes
	return runs[i].car.spec.display_name if i < runs.size() and runs[i] != null and runs[i].car != null else ""


func _lane_names(n: int) -> Array[String]:
	var out: Array[String] = []
	for i in n:
		if net_race != null:
			out.append(net_race.names[i])
		elif race == null:
			out.append("" if i == 0 else _ghost_name())
		else:
			out.append(Session.event.entrants[race_def.entrants[i]].name)
	return out


static func lane_spacing(n: int) -> float:
	return 0.0 if n <= 1 else maxf(24.0, 120.0 / n) if n > 2 else 40.0


## 0 for the human (front lane, red), then the other lanes in order.
func display_order(i: int) -> int:
	if human_lane <= 0:
		return i
	return 0 if i == human_lane else (i + 1 if i < human_lane else i)


## Screen y of a lane's ground line: the right lane is the front (bottom) one, and the human's where that makes no difference.
func lane_y(i: int) -> float:
	return GROUND_Y - _row(i) * lane_spacing(lane_views.size())


func _row(i: int) -> int:
	return (0 if _sides[i] == Lanes.RIGHT else 1) if i < _sides.size() and _sides[i] >= 0 else display_order(i)


## Who is in which lane and how far out, and what their rubber looks like, for this race.
func _note_lanes(n: int) -> void:
	_sides.resize(n)
	_sides.fill(-1)
	_ahead.resize(n)
	_ahead.fill(0.0)
	if race != null and net_race == null and is_event_mode():
		for i in n:
			_sides[i] = Session.event.lanes.side_of(race_def.entrants[i])
			_ahead[i] = float(Session.event.ahead.get(race_def.entrants[i], 0.0))
		if Session.event.lanes.asks() and n == 2:  # nobody has chosen yet: the track shows both, and you stand on the right
			for i in n:
				_sides[i] = Lanes.RIGHT if i == human_lane else Lanes.LEFT
	elif race == null and net_race == null and _solo_lane() >= 0:
		for i in n:
			_sides[i] = Lanes.RIGHT if i == 0 else Lanes.LEFT
	var c := _night()
	var differ := _sides[0] >= 0 and not c.has_equal_lanes()
	track_view.inks = [Lanes.ink(c.lane_grip[Lanes.RIGHT]), Lanes.ink(c.lane_grip[Lanes.LEFT])] if differ else []
	track_view.bumps = [c.lane_bump[Lanes.RIGHT], c.lane_bump[Lanes.LEFT]] if differ else []
	track_view.stands = []
	for i in n:
		if _ahead[i] > 0.0:
			track_view.stands.append([_row(i), _ahead[i]])
	var mine := _sides[clampi(human_lane, 0, n - 1)]
	cockpit.lane_ink = Vector2(Lanes.ink(c.lane_grip[mine]), Lanes.ink(c.lane_grip[1 - mine])) if differ else Vector2.ONE
	cockpit.lane_bump = Vector2(c.lane_bump[mine], c.lane_bump[1 - mine]) if differ else Vector2.ZERO
	cockpit.finish_m = track_view.finish_m if run == null else run.finish_m + _ahead[clampi(human_lane, 0, n - 1)]
	var at := WorldData.venue(track_view.venue_id)
	track_view.flag_start = at != null and at.flag_start or race is GrudgeRace
	cockpit.flag_start = track_view.flag_start


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_tree"):
		toggle_tree()
		return
	if Input.is_action_just_pressed("garage"):
		go_to_garage()
		return
	if Input.is_action_just_pressed("meet"):
		back_to_meet()
		return
	if Input.is_action_just_pressed("view"):
		toggle_view()
	if Input.is_action_just_pressed("restart"):
		ask_restart()
		return
	if not _online and not Net.pending_race.is_empty() and (Session.career == null or Session.career.night.is_empty()):
		# A friends room started a race: it takes over from a solo pass or offline event.
		Session.event = null
		set_physics_process(false)
		scene_changer.call(RACE_SCENE)
		return
	if _online:
		_read_net_messages()
		if Net.state == Net.State.OFFLINE and not _lost_shown:
			_show_connection_lost()
	if run == null or lane_card != null:
		return
	if lesson != null and lesson.visible:
		if lesson.is_reading():
			return
		lesson.advance(run)
	if net_race != null:
		_step_online()
	elif race == null:
		_step_solo()
	else:
		_step_event()
	_update_views()


## Side view or driver's seat; the choice is kept.
func toggle_view() -> void:
	Settings.driver_view = not Settings.driver_view
	Settings.save()
	cockpit.visible = Settings.driver_view
	_update_views()


func _human_input() -> RunInput:
	if _driver_ai != null and (is_event_mode() or _driver_qualifies()):
		return _driver_ai.input_for(run)
	if human_input_override.is_valid():
		return human_input_override.call(run)
	return read_input()


func _step_solo() -> void:
	run.step(_human_input(), DT)
	if _ghost_run != null:
		_ghost_run.tree = run.tree
		_ghost_run.step(null, DT)
	if run.phase == DragRun.Phase.FINISHED and not _human_done and _today != null:
		_human_done = true
		hud.watch_text = ""
		timeslip_panel.show_slip(run, "Today's run")
		_today.finished(run)
	elif run.phase == DragRun.Phase.FINISHED and not _human_done:
		_on_human_finished()
		if Session.career != null and not Session.career.night.is_empty():
			_tell_challenges(Session.record_race(run, {"hired": _driver_ai != null, "kind": str(Session.career.night.kind)}))
		if _ghost_run != null:
			hud.watch_text = ghost_result() if _ghost_run.you == null else ""
		_tell_shift_point()
		timeslip_panel.show_slip(run)
		if _testing:
			Session.note_test(run)
			if Session.test_against == NextGhost.NEXT and run.finish_m == Timeslip.QUARTER_M:
				NextGhost.ask_ladder(Ghost.car_class(run.car.spec), float(Session.test_best(run.finish_m).get("et", 0.0)))
			if Session.test_against != NextGhost.NOBODY and run.timeslip != null and run.timeslip.is_complete():
				_ghost_card = TodayCard.open(_ui, "%.3f s" % run.timeslip.et_s(), Units.distance(run.finish_m), TodayTry.ghost_lines(Session.ghost if _ghost_run != null else {}, run.timeslip.et_s(), _ghosts.for_test(Session.test_against, run.car.spec, run.finish_m)))
		Session.last_slip_lines = timeslip_panel.lines().duplicate()


func _step_event() -> void:
	if race.is_finished():
		if not _results_shown:
			_show_race_results()
		return
	var inputs: Array[RunInput] = []
	for i in race.lanes.size():
		if i == human_lane:
			inputs.append(_human_input())
		else:
			inputs.append(_ai_drivers[i].input_for(race.lanes[i]))
	race.step(inputs, DT)
	if run.phase == DragRun.Phase.FINISHED and not _human_done:
		_on_human_finished()


func _on_human_finished() -> void:
	_human_done = true
	_runs_here += 1
	_count_test_pass()
	var clocks := not (race != null and is_event_mode() and Session.event.no_times)
	if _driver_ai == null and clocks:
		Net.post_run(run)
	Session.last_log = run.data_log if clocks else null
	if LaneChoice.felt(run) != "":
		run.data_log.events.append({"t": run.car.time_s, "text": LaneChoice.felt(run)})
	if run.timeslip != null and run.timeslip.has_left() and Knock.words(run.car.spec.knock_room) != "":
		run.data_log.events.append({"t": run.car.time_s, "text": Knock.words(run.car.spec.knock_room)})
	Session.after_run(run, -1, _night(), "friends" if net_race != null else track_view.venue_id, _driver_ai.profile.display_name if _driver_ai != null else "")
	_what_now()
	if race != null and is_event_mode() and run.timeslip != null and run.timeslip.has_left():
		EngineHeat.ran(Session.event, Session.build)
	if Net.state == Net.State.ONLINE:
		Net.send_car()  # a new fault changes the car for the next event


## On the slip and in the run log: what to do about what happened, and what the car says is near.
func _what_now() -> void:
	if run.timeslip == null or not run.timeslip.has_left():
		return
	if Session.advice != "":
		run.data_log.events.append({"t": run.car.time_s, "text": Session.advice})
	elif Mishap.share() > 0.0 and not Session.lesson:
		var near := Mishap.sign_of(Session.build)
		if not near.is_empty():
			run.data_log.events.append({"t": run.car.time_s, "text": near.text})


## The air and the track this race runs in.
func _night() -> Conditions:
	if net_race != null:
		return net_race.conditions
	if race != null and Session.event != null:
		return Session.event.conditions if Session.event.conditions != null else Conditions.standard()
	return Session.night_at(WorldData.venue(track_view.venue_id)) if _speed_run() else Session.tonight()


func _show_race_results() -> void:
	_results_shown = true
	var ev: RaceEvent = Session.event
	var order: Array[int] = []
	var lines: Array[String] = []
	for r in race.results():
		var entrant: int = race_def.entrants[r.lane]
		order.append(entrant)
		var what := result_text(r) if not ev.no_times else (race as GrudgeRace).told(r)
		lines.append("%d. %s  %s" % [r.place, ev.entrants[entrant].name, what])
		if r.lane == human_lane:
			_celebrate(int(r.place))
	if run.disqualified_reason.begins_with("Broke"):
		ev.human_broke = true
	var label: String = race_def.label
	ev.lanes.note(ev, race_def, race)
	ev.report(order)
	_record_event_race(ev)
	_settle_if_career(ev)
	if _human_still_in(ev) and not ev.is_done() and EngineHeat.power(ev.engine_c) < 0.99:
		run.data_log.events.append({"t": run.car.time_s, "text": "The engine is hot: see the pits"})
	var footer: String
	if ev.is_done():
		footer = "Champion: %s   %s - garage" % [ev.entrants[ev.champion()].name, _key("garage")] + _meet_hint()
	elif _human_still_in(ev):
		footer = _key("restart") + " - next race"
	else:
		footer = "Out! %s - see the rest" % _key("restart")
	_tell_shift_point()
	timeslip_panel.show_results(label, lines, run.timeslip if not ev.no_times else null, footer, run.data_log.events)
	_update_buttons()
	Session.last_slip_lines = timeslip_panel.lines().duplicate()


## "   M - back to the meet" on the results, when that is a way to go.
func _meet_hint() -> String:
	var to := meet_place()
	if to == "" and _end_why != "":
		return "   " + _end_why
	return "" if to == "" else "   %s - %s" % [_key("meet"), "back to the meet" if to == "meet" else "back to the market"]


## Why the night ended with this race, when it came from the meet (Career.night_end_why), for the results.
var _end_why := ""


## A career race from the meet: leaving goes home to bed and the day ends.
func _night_from_meet() -> bool:
	var c := Session.career
	if c == null or c.over or Session.lesson or _online or _testing or _road_week() or not Session.place in ["meet", "under"]:
		return false
	return not c.night.is_empty() or (Session.night_open and Session.night_open_day == c.day)


## A race the car won goes on its record (CarWins): against a much slower car it counts, but does nothing for its name.
func _count_win(won: bool) -> void:
	if not won or human_lane < 0 or race == null:
		return
	var mine := Ghost.power_index(race.lanes[human_lane].car.spec)
	var theirs := 0.0
	for i in race.lanes.size():
		if i != human_lane:
			theirs = maxf(theirs, Ghost.power_index(race.lanes[i].car.spec))
	var pink: bool = Session.career != null and Session.career.night.get("stake", {}).get("type") == "pink"
	var fame := CarWins.fame_for(mine, theirs, pink)
	if _handicapped():
		fame = minf(fame, CarWins.HANDICAP_FAME)  # the handicap made it even, so it was no great feat
	Session.count_win(fame)
	if Session.career == null:
		Session.save_build()


## A race with a handicap: a dial-in (the tree starts the cars apart), a head start or the break on a grudge night.
func _handicapped() -> bool:
	if race == null:
		return false
	if not race.delays.is_empty():
		return true
	var gr := race as GrudgeRace
	if gr != null and gr.break_lane >= 0:
		return true
	for lane in race.lanes:
		if not is_equal_approx(lane.finish_m, race.lanes[0].finish_m):
			return true
	return false


## Into the career's statistics; a challenge it finished is told on the banner.
func _record_event_race(ev: RaceEvent) -> void:
	if human_lane >= 0 and race != null:
		for r in race.results():
			if r.lane == human_lane:
				_count_win(int(r.get("place", 0)) == 1 and race.lanes.size() > 1)
	if Session.career == null or human_lane < 0:
		return
	var rows := race.results()
	var mine := {}
	var other := INF
	for r in rows:
		if r.lane == human_lane:
			mine = r
	for r in rows:
		if r.lane != human_lane and not r.get("dnf", false) and not r.get("red_light", false):
			other = minf(other, float(r.total_s))
	var rival := ""
	if race_def.entrants.size() == 2:
		var p: AiProfile = ev.entrants[race_def.entrants[1 - human_lane]].profile
		rival = p.id if p != null else ""
	var won: bool = int(mine.get("place", 0)) == 1
	var done := Session.record_race(run, {"hired": ev.driver_id != "", "kind": str(Session.career.night.get("kind", ev.format)), "rival": rival, "won": won, "place": int(mine.get("place", 0)),
		"of": rows.size(), "margin": other - float(mine.get("total_s", INF)) if won and other < INF and not ev.no_times else 9.0, "no_times": ev.no_times, "finish": ev.finish_m,
		"event_won": ev.is_done() and ev.champion() >= 0 and ev.entrants[ev.champion()].is_human})
	_tell_challenges(done)


func _tell_challenges(done: Array[String]) -> void:
	if not done.is_empty():
		overlay.show_banner("Challenge done: " + done[0], Color("ffb22e"), 6.0, 60.0)
		Session.challenge_news.append_array(done)


func _human_still_in(ev: RaceEvent) -> bool:
	for i in ev.entrants.size():
		if ev.entrants[i].is_human:
			return ev.is_alive(i)
	return false


## The player's key for a race action, for hints and buttons.
static func _key(action: String) -> String:
	return KeyBinds.hint(action)


## Whether the buttons name a gamepad's controls now.
var _named_for_pad := false


func _update_buttons() -> void:
	if buttons.is_empty():
		return
	_named_for_pad = KeyBinds.on_pad
	for n in [["menu", "menu", " menu"], ["tree", "toggle_tree", " tree"], ["view", "view", " view"], ["pit", "pit", " pit stop"], ["meet", "meet", " meet" if meet_place() != "under" else " market"], ["garage", "garage", " home to bed" if _night_from_meet() else " leave"]]:
		buttons[n[0]].text = _key(n[1]) + n[2]
	buttons.meet.visible = meet_place() != "" and not is_racing()
	var b: Button = buttons.restart
	var r := _key("restart")
	if _online:
		if _results_shown:
			b.text = r + " next"
		elif net_race != null and net_race.is_racing():
			b.text = r + " forfeit"
		else:
			b.text = r + " -"
	elif not is_event_mode():
		b.text = r + " restart"
	elif _results_shown:
		b.text = r + " next"
	else:
		b.text = r + " forfeit"
	buttons.tree.disabled = is_event_mode() or _online or _speed_run() or _today != null
	buttons.pit.disabled = not pit_allowed()


func _show_event_over() -> void:
	_results_shown = true
	var ev: RaceEvent = Session.event
	_settle_if_career(ev)
	var footer := _key("garage") + " - garage"
	if ev.is_done():
		footer = "Champion: %s   %s - garage" % [ev.entrants[ev.champion()].name, _key("garage")]
	footer += _meet_hint()
	timeslip_panel.show_results("Final standings", ev.standings(), null, footer)
	_update_buttons()


func _update_views() -> void:
	if run == null:
		return
	var lanes: Array[DragRun] = []
	if net_race != null:
		lanes = net_race.lanes
	elif race == null:
		lanes.append(run)
		if _ghost_run != null:
			lanes.append(_ghost_run)
	else:
		lanes = race.lanes
	for i in lanes.size():
		var lane: DragRun = lanes[i]
		var crossed := lane.timeslip != null and lane.timeslip.is_complete()
		if lane.phase == DragRun.Phase.FINISHED and (crossed or lane.car.broken):  # a broken car rolls out
			if _coast[i] == 0.0 and _view_front[i] < lane.finish_m + _ahead[i] + 1.0:
				_coast[i] = lane.car.speed_mps
				_view_front[i] = lane.front_m + _ahead[i]
			_coast[i] = maxf(0.0, _coast[i] - (BRAKE_DECEL_MPS2 if crossed else ROLL_OUT_DECEL_MPS2) * DT)
			_view_front[i] += _coast[i] * DT
		else:
			_view_front[i] = lane.front_m + _ahead[i]
		var v := lane_views[i]
		v.scale.x = v.scale.y  # a car that came round is drawn narrower (MishapShow)
		v.position = Vector2(_view_front[i] * PX_PER_M, lane_y(i))
		var finished := lane.phase == DragRun.Phase.FINISHED
		v.update_state(0.0, lane.car.wheelspin and lane.phase == DragRun.Phase.RUNNING, lane.car.nos_active and not finished, 0.0, PX_PER_M)
		_animate_lane(i, lane, v, finished)
	_show_revs(lanes)
	var h := clampi(focus_lane(), 0, lanes.size() - 1)
	if net_race != null and hud.run != lanes[h]:
		hud.run = lanes[h]
		hud.human_lane = h
	hud.display_speed_mps = _coast[h] if lanes[h].phase == DragRun.Phase.FINISHED else lanes[h].car.speed_mps
	hud.revs = shown_revs[h]
	_show_mishaps(lanes, h)
	_animate_screen(lanes[h])
	var heard := []
	for i in lanes.size():
		heard.append({"run": lanes[i], "view": lane_views[i], "revs": shown_revs[i], "front": _view_front[i]})
	sound.advance(heard, h, hud.display_speed_mps, _lit_now, cockpit.visible, DT)
	_count_row()
	var mid_y := GROUND_Y - (lane_views.size() - 1) * lane_spacing(lane_views.size()) * 0.5
	camera.position = Vector2(_view_front[h] * PX_PER_M + _lead, minf(135.0, mid_y - 40.0))
	backdrop.scroll_x = camera.position.x
	backdrop.ground_y = track_view.top_y() - 40.0 - camera.position.y + 135.0
	hud.slip_out = timeslip_panel.visible or lane_card != null
	hud.quiet = overlay.banner() != ""
	overlay.left = hud.clear_x() if run.phase < DragRun.Phase.RUNNING else 8.0
	if _named_for_pad != KeyBinds.on_pad:
		_update_buttons()
	hud.from_ai = _driver_ai != null
	hud.coach = Session.career == null or int(Session.career.records.sums.races) < 5
	hud.stage_left_s = maxf(0.0, race.arm_timeout_s - (race.time_s - race._first_ready_s)) if race != null and race.tree == null and race._first_ready_s >= 0.0 else -1.0
	hud.queue_redraw()


## Your perfect shifts in a row, seen and heard. A miss says nothing: the count is just gone.
func _count_row() -> void:
	hud.yours = _driver_ai == null and (net_race == null or net_race.my_lane >= 0)
	hud.row_age += DT
	var was := int(hud.row.now)
	hud.row = ShiftRow.of(run.car.shift_log)
	if int(hud.row.now) > was:
		hud.row_age = 0.0
		if hud.yours:
			sound.good_shift(int(hud.row.now))
	if _asks_shift_point() and run.phase >= DragRun.Phase.RUNNING:
		if _shift_point == null or not _shift_point.suits(run):
			_shift_point = ShiftPoint.new(run)
		_shift_point.work(SHIFT_POINT_US)


## Whether the lamp was the right moment to shift, worked out on the way (µs a step).
var _shift_point: ShiftPoint = null
const SHIFT_POINT_US := 700


## Not where nobody may know a time, and not for somebody who is paid to drive.
func _asks_shift_point() -> bool:
	return hud.yours and not Session.lesson and not (is_event_mode() and Session.event.no_times) and ShiftPoint.asked_for(run)


## Onto the slip with it, unless there are more important things to read.
func _tell_shift_point() -> void:
	if run == null or not _asks_shift_point() or run.data_log.events.size() >= 3:
		return
	var words := ShiftPoint.words(run, _shift_point)
	if words != "" and not run.data_log.events.any(func(e): return e.text == words):
		run.data_log.events.append({"t": run.car.time_s, "text": words})


func _show_mishaps(lanes: Array[DragRun], h: int) -> void:
	var speeds: Array[float] = []
	var names: Array[String] = []
	for i in lanes.size():
		speeds.append(_coast[i] if lanes[i].phase == DragRun.Phase.FINISHED else lanes[i].car.speed_mps)
		names.append(lane_views[i].label)
	mishaps.advance(lanes, lane_views, _view_front, speeds, names, h, net_race == null or net_race.my_lane >= 0, DT)


func _show_revs(lanes: Array[DragRun]) -> void:
	shown_revs.resize(lanes.size())
	for i in lanes.size():
		var car := lanes[i].car
		shown_revs[i] = car.engine_rpm
		if lanes[i].phase == DragRun.Phase.FINISHED and car.speed_mps > 0.0:
			shown_revs[i] = maxf(car.spec.idle_rpm, car.engine_rpm * _coast[i] / car.speed_mps) if not car.broken else 0.0


# --- animation (for show: nothing here changes a race) ---------------------------

const BRAKING_FROM_MPS := 12.0
## How far the camera looks ahead while the car brakes.
const BRAKING_LEAD_PX := 8.0
var _lead := CAMERA_LEAD_PX
var _lit_now: Array[String] = []


func _animate_lane(i: int, lane: DragRun, v: CarView, finished: bool) -> void:
	var car := lane.car
	var coasting := _coast[i] > 0.0
	var speed := _coast[i] if finished else car.speed_mps
	var accel := -BRAKE_DECEL_MPS2 if coasting else (car.accel_mps2 if lane.phase == DragRun.Phase.RUNNING else 0.0)
	v.animate(_coast[i] if finished else car.wheel_speed_mps, accel, {"rpm": 0.0 if car.broken else car.engine_rpm,
		"wheelie": car.wheelie and lane.phase == DragRun.Phase.RUNNING, "shifting": car.is_shifting, "twist": car.twist if lane.phase == DragRun.Phase.RUNNING else 0.0}, DT, PX_PER_M)
	var size := v.scale.x
	var tail := v.position + Vector2(v.tail_x(), -7.0) * size
	var wheels := v.sprite_wheels()
	var tyre := v.position + Vector2(wheels[0].x if wheels.size() == 2 else CarView.REAR_WHEEL_X, 0.0) * size
	var px_s := speed * PX_PER_M
	var burning := lane.phase == DragRun.Phase.STAGING and car.wheel_speed_mps > 4.0
	if burning or (v.spinning and not finished):
		fx.tyre_smoke(i, tyre, 1.0 if burning else 0.7, size, DT)
	if car.nos_active and not finished:
		fx.nos_flame(i, tail, px_s, size, DT)
	if car.is_shifting and not _was_shifting[i] and lane.phase == DragRun.Phase.RUNNING:
		fx.shift_flame(tail, px_s, size)
		if i == human_lane:
			_kick(0.35)
	if car.broken and speed > 1.0:
		fx.tyre_smoke(i, tyre, 0.25, size, DT)
	if lane.phase == DragRun.Phase.RUNNING and not _was_running[i] and i == human_lane:
		_kick(0.75)
	if i == human_lane and not _jumped and LaneChoice.passed_bump(lane):
		_jumped = true
		_kick(0.7)
	if car.broken:
		if not _was_broken[i]:
			fx.sparks(v.position + Vector2(-50, -4) * size, px_s)
			if i == human_lane:
				_kick(1.0)
		if car.trouble == null or car.trouble.kind != Trouble.AXLE:  # an axle doesn't burn
			fx.breakdown(i, v.position + Vector2(-24, -20) * size, px_s, DT)
	_was_shifting[i] = car.is_shifting
	_was_running[i] = lane.phase == DragRun.Phase.RUNNING
	_was_broken[i] = car.broken


func _kick(strength: float) -> void:
	trauma = minf(1.0, maxf(trauma, strength))


func _animate_screen(lane: DragRun) -> void:
	var lit: Array[String] = []
	if lane.tree != null:
		lit.assign(lane.tree.lit_lights(lane.time_s) if hud.start_hint == "" else ([] as Array[String]))  # with the break nothing lights or sounds
	if lane.stage_lit() and lane.phase != DragRun.Phase.FINISHED:
		lit.append("stage")
	if lane.timeslip != null and lane.timeslip.red_light():
		lit.append("red")
	_lit_now = lit
	fx.lit = lit if not track_view.flag_start else ([] as Array[String])
	fx.lights_at = Vector2(3.0 * PX_PER_M, track_view.top_y() - 96.0)
	fx.advance(DT)
	overlay.speed_mps = hud.display_speed_mps if not cockpit.visible else 0.0
	overlay.advance(DT)
	hud.from_seat = cockpit.visible
	if cockpit.visible:
		_seat(lane, lit)
	if lane.car.nos_active and lane.phase == DragRun.Phase.RUNNING:
		_kick(0.3)
	_lead = lerpf(_lead, BRAKING_LEAD_PX if hud.display_speed_mps > BRAKING_FROM_MPS and lane.phase == DragRun.Phase.FINISHED else CAMERA_LEAD_PX, minf(1.0, DT * 3.0))
	trauma = maxf(0.0, trauma - DT * 1.8)
	var push := trauma * trauma * 5.0 if Settings.shake else 0.0
	camera.offset = Vector2(_shake.randf_range(-push, push), _shake.randf_range(-push, push)).round()


## What the driver sees: your car's inside, and the others where they are beside and ahead of you.
func _seat(lane: DragRun, lit: Array[String]) -> void:
	var h := clampi(focus_lane(), 0, lane_views.size() - 1)
	cockpit.model_id = lane_views[h].model_id
	cockpit.livery = lane_views[h].livery
	cockpit.tyre_part = lane_views[h].tyre_part
	cockpit.wheel_part = lane_views[h].wheel_part
	cockpit.frame_part = Session.build.parts.frame.id if Session.build != null and Session.build.parts.has("frame") else ""
	cockpit.driver_look = Session.driver_look
	cockpit.venue_id = backdrop.venue_id
	cockpit.run = lane
	cockpit.revs = shown_revs[h]
	cockpit.front_m = _view_front[h]
	cockpit.speed_mps = hud.display_speed_mps
	cockpit.pitch = lane_views[h].pitch
	cockpit.trauma = trauma
	cockpit.lit = lit
	# One step at a time: a choice between typed arrays loses the type, and alone on the strip nothing was drawn at all.
	var runs: Array[DragRun] = [run]
	if net_race != null:
		runs = net_race.lanes
	elif race != null:
		runs = race.lanes
	elif _ghost_run != null:
		runs.append(_ghost_run)
	cockpit.others.clear()
	var n := 0
	for i in runs.size():
		if i == h:
			continue
		n += 1
		var v := lane_views[i]
		# One each side in turn: right, left, two to the right, ...
		var side := float((n + 1) / 2) * (1.0 if n % 2 == 1 else -1.0)
		if _sides[h] >= 0 and _sides[i] >= 0:
			side = float(_sides[i] - _sides[h])
		cockpit.others.append({"run": runs[i], "model": v.model_id, "livery": v.livery, "tyre": v.tyre_part, "wheel": v.wheel_part, "pitch": v.pitch, "front": _view_front[i], "side": side})
	cockpit.advance(DT)


## The end of a race with others in it: a banner, and confetti for the winner.
func _celebrate(place: int) -> void:
	if place == 1:
		overlay.show_banner("YOU WIN!", Color("3cff6a"))
		Sound.play("cheer")
		Sound.play("applause")
		overlay.celebrate()
	elif place > 1:
		overlay.show_banner("YOU LOSE" if lane_views.size() == 2 else "%d%s PLACE" % [place, {2: "ND", 3: "RD"}.get(place, "TH")], Color("ff6a6a"))


# --- online mode --------------------------------------------------------------

## The lane the camera and HUD follow: the player's own, or the leader when watching.
func focus_lane() -> int:
	if net_race == null or net_race.my_lane >= 0:
		return human_lane
	var best := 0
	for i in net_race.lanes.size():
		if net_race.lanes[i].front_m > net_race.lanes[best].front_m:
			best = i
	return best


func _build_online_race(def: Dictionary) -> void:
	net_race = NetRace.new(def, Net.my_id)
	race = null
	_next_sent = false
	human_lane = maxi(net_race.my_lane, 0)
	run = net_race.lanes[human_lane] if not net_race.lanes.is_empty() else null
	_set_lane_views(net_race.lanes.size())


func _read_net_messages() -> void:
	if Net.stake_note != "":
		hud.watch_text = Net.stake_note
	for m in Net.take_race_messages():
		var rid := int(m.get("race_id", -1)) if (m.get("race_id") is float or m.get("race_id") is int) else -1
		if m.t == "race":
			if net_race == null or rid != net_race.race_id:
				Net.pending_race = m
				start_new_run(0)
			continue
		if net_race == null or rid != net_race.race_id:
			continue
		match m.t:
			"tree":
				if (m.get("delay_s") is float or m.get("delay_s") is int) and m.get("out") is Array:
					var wait = m.get("wait_s")
					net_race.on_tree(float(m.delay_s), m.out, float(wait) if (wait is float or wait is int) else 0.0)
			"state":
				if (m.get("lane") is float or m.get("lane") is int) and m.get("s") is Dictionary:
					net_race.on_state(int(m.lane), m.s)
			"results":
				_show_online_results(m)
	if Net.pending_race.has("race_id") and net_race != null and int(Net.pending_race.race_id) == net_race.race_id:
		Net.pending_race = {}


func _step_online() -> void:
	var input := _human_input() if net_race.is_racing() else RunInput.make(0.0, false)
	net_race.step(input, DT)
	for m in net_race.take_outgoing():
		Net.send(m)
	if net_race.is_racing() and run.phase == DragRun.Phase.FINISHED and not _human_done:
		_on_human_finished()


func _online_restart() -> void:
	if net_race == null:
		return
	if _results_shown:
		if not _next_sent:
			_next_sent = true
			Net.send({"t": "next"})
	elif net_race.is_racing():
		net_race.forfeit()
	_update_buttons()


func _show_online_results(m: Dictionary) -> void:
	_results_shown = true
	var lines: Array[String] = []
	var rows = m.get("rows", [])
	if rows is Array:
		for r in rows:
			if r is Dictionary:
				lines.append("%d. %s  %s" % [int(r.get("place", 0)), str(r.get("name", "?")), str(r.get("text", ""))])
				if net_race != null and net_race.my_lane >= 0 and str(r.get("name", "")) == net_race.names[net_race.my_lane]:
					_celebrate(int(r.get("place", 0)))
	var standings = m.get("standings", [])
	if lines.is_empty() and standings is Array:
		for s in standings:
			lines.append(str(s))
	var footer: String
	match str(m.get("status", "")):
		"done":
			footer = "Champion: %s   %s - garage" % [str(m.get("champion", "?")), _key("garage")]
		"out":
			footer = "Out! %s - watch the rest" % _key("restart")
		_:
			footer = _key("restart") + " - next race"
	var slip: Timeslip = net_race.my_run().timeslip if net_race.is_racing() else null
	_tell_shift_point()
	var notes: Array[Dictionary] = net_race.my_run().data_log.events if net_race.is_racing() else ([] as Array[Dictionary])
	timeslip_panel.show_results(str(m.get("label", "")), lines, slip, footer, notes)
	Session.last_slip_lines = timeslip_panel.lines().duplicate()
	_update_buttons()


func _show_connection_lost() -> void:
	_lost_shown = true
	_results_shown = true
	var why := Net.last_error if Net.last_error != "" else "Disconnected from the server"
	timeslip_panel.show_results("Connection lost", [why] as Array[String], null, _key("garage") + " - garage")
	_update_buttons()


## A solo pass thrown away after launch (R, T, G) still wore the car.
func _wear_if_abandoned() -> void:
	if race != null or net_race != null or run == null or _human_done or _today != null:
		return
	if run.timeslip != null and run.timeslip.has_left():
		_human_done = true
		_count_test_pass()
		Session.after_run(run)


## In a career the prize is paid as soon as the player's result is known (won, or out), so closing
## the game on this screen can't lose it.
func _settle_if_career(ev: RaceEvent) -> void:
	if Session.career != null and (ev.is_done() or not ev.human_alive()):
		if not Session.career.night.is_empty():
			_end_why = Session.career.night_end_why() if _night_from_meet() else ""
		Session.settle_career_night(meet_place() != "")  # the night may go on: the player chooses, the meet or home
		if Net.state == Net.State.ONLINE:
			Net.send_car()  # a lost pink slip changes the car you bring


func _career_test_night() -> bool:
	return Session.career != null and ["test", "qualifying", "speed_run"].has(str(Session.career.night.get("kind", "")))


# --- pit stop (between runs of an event) ----------------------------------------

## Pit-level tune fields (spec: no part swaps or deep tuning at the track).
const PIT_FIELDS: PackedStringArray = ["tyre_pressure_psi", "launch_rpm", "boost_psi", "nos_jet_1", "ignition_adv_deg"]
## Driver plan fields -> RaceEvent.plan keys.
const PLAN_FIELDS := {"plan_short_shift": "short_shift", "plan_nos_from": "nos_from", "plan_soft_launch": "soft_launch"}


func pit_allowed() -> bool:
	return is_event_mode() and _results_shown and not Session.event.is_done() and Session.event.human_alive()


func pit_set(field: String, value) -> String:
	if not pit_allowed():
		return "Pit stops are between runs"
	if PLAN_FIELDS.has(field):
		var key: String = PLAN_FIELDS[field]
		if key == "nos_from" and (int(value) < -1 or int(value) > 4):
			return "NOS from must be -1 (own call) to 4"
		Session.event.plan[key] = int(value) if key == "nos_from" else bool(value)
		return ""
	if not PIT_FIELDS.has(field):
		return "Not a pit adjustment"
	var t := Session.build.tune
	if field == "launch_rpm" and t.stall_rpm > 0.0:
		return "An automatic leaves at the speed its converter is set to"
	if field == "nos_jet_1":
		if t.nos_jets_hp.is_empty():
			return "No nitrous fitted"
		t.nos_jets_hp[0] = float(value)
	else:
		t.set(field, float(value))
	Session.build.apply_clamp()
	Session.save_build()
	return ""


func pit_lines() -> Array[String]:
	var t := Session.build.clamped_tune()
	var lines: Array[String] = ["PIT - pit-level changes only",
		"Tyres %s   Launch %d rpm   Boost %.2f bar" % ["optimum" if t.tyre_pressure_psi <= 0.0 else "%.2f bar" % Units.bar(t.tyre_pressure_psi),
			roundi(t.stall_rpm if t.stall_rpm > 0.0 else t.launch_rpm), Units.bar(t.boost_psi)],
		"NOS jet 1: %s   Ignition %+.0f deg" % ["-" if t.nos_jets_hp.is_empty() else "%d hp" % roundi(t.nos_jets_hp[0]), t.ignition_adv_deg]]
	if is_event_mode():
		var p: Dictionary = Session.event.plan
		lines.append("Driver plan: Short-shift %s   NOS from %s   Soft launch %s" % ["on" if p.short_shift else "off",
			"own call" if p.nos_from < 0 else ("never" if p.nos_from == 0 else "gear %d" % p.nos_from), "on" if p.soft_launch else "off"])
	return lines


## The engine between two rounds: "wait" lets it cool while the others have patience, "ice" costs money, and fouled plugs can be
## cleaned in the same time ("plugs"). "" or why not.
func pit_engine(what: String) -> String:
	if not pit_allowed():
		return "Pit stops are between runs"
	var why := EngineHeat.ice(Session.event, Session.build, Session.career) if what == "ice" else EngineHeat.wait(Session.event, Session.build)
	if why == "" and what == "plugs":
		if Session.career != null:
			Session.career.spend(mini(Mishap.PLUGS_PRICE, Session.career.money), "Cleaned the plugs")
		Mishap.clean_plugs(Session.build)
	if why == "" and what in ["ice", "plugs"]:
		Session.save_build()
	return why


## The engine's line in the pit panel: how hot it is, how long you may wait, and what can be done about it.
func _pit_engine_row(rows: VBoxContainer, said: String) -> void:
	var ev: RaceEvent = Session.event
	var r := Kit.row(rows, 4)
	var hot := EngineHeat.power(ev.engine_c) < 0.995
	r.add_child(Kit.wrapped("%s. %s" % [EngineHeat.words(ev.engine_c), said if said != "" else EngineHeat.waiting(ev)], PixelSkin.C_BAD if hot or said != "" else PixelSkin.C_TEXT))
	var cool := Kit.button(r, "Let it cool, %d min" % int(EngineHeat.WAIT_STEP_MIN), func(): pit_open(pit_engine("wait")))
	cool.disabled = EngineHeat.minutes_left(ev) < EngineHeat.WAIT_STEP_MIN
	if Session.build.has_fault(Mishap.PLUG_FAULT):
		Kit.button(r, "Clean the plugs", func(): pit_open(pit_engine("plugs"))).disabled = cool.disabled
	if Session.build.effects().get("ice", false):
		var ice := Kit.button(r, "Ice it" + (", $%d" % EngineHeat.ICE_PRICE if Session.career != null else ""), func(): pit_open(pit_engine("ice")))
		ice.disabled = ev.iced


var _pad := PadStep.new()


func _process(delta: float) -> void:
	if _pit_panel != null:
		_pad.advance(get_viewport().gui_get_focus_owner(), PadStep.way(), delta)


## A small panel with the pit adjustments (opened with the Pit button). `said`: why the last thing asked for didn't work.
func pit_open(said := "") -> void:
	if not pit_allowed():
		return
	if _pit_panel != null:
		_pit_panel.queue_free()
	_pit_panel = PanelContainer.new()
	_pit_panel.position = Vector2(8, 30)
	_pit_panel.theme = PixelSkin.theme()
	_ui.add_child(_pit_panel)
	var rows := VBoxContainer.new()
	_pit_panel.add_child(rows)
	var top := Kit.row(rows, 6)
	var engine := not Session.build.model.is_electric()
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(450 if not engine else 262, 72 if engine else 92)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	top.add_child(scroll)
	if engine:
		var plug := Kit.column(top)
		plug.custom_minimum_size.x = 180
		Plugs.show(plug, Session.build.plugs)
		_pit_engine_row(rows, said)
	var info := Label.new()
	info.text = "\n".join(pit_lines())
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(436 if not engine else 250, 0)
	scroll.add_child(info)
	var box := GridContainer.new()  # two columns, so everything and Done stay on the screen
	box.columns = 2
	rows.add_child(box)
	var t := Session.build.clamped_tune()
	for f in [["tyre_pressure_psi", 0.0, 40.0, 0.5, t.tyre_pressure_psi], ["launch_rpm", 1000.0, 9000.0, 100.0, t.launch_rpm],
			["boost_psi", 0.0, 30.0, 0.5, t.boost_psi], ["ignition_adv_deg", -6.0, 6.0, 1.0, t.ignition_adv_deg]]:
		if f[0] == "launch_rpm" and t.stall_rpm > 0.0:
			continue  # an automatic's is the converter's
		var s := SpinBox.new()
		s.prefix = {"tyre_pressure_psi": "Tyres (0 = best)", "launch_rpm": "Launch at", "boost_psi": "Boost", "ignition_adv_deg": "Ignition advance"}[f[0]]
		s.prefix = Lang.t(s.prefix)  # (a number box doesn't translate it by itself)
		var by: float = Units.BAR_PER_PSI if f[0].ends_with("_psi") else 1.0
		s.min_value = f[1] * by
		s.max_value = snappedf(f[2] * by, 0.05) if by != 1.0 else f[2]
		s.step = f[3] if by == 1.0 else 0.05
		s.suffix = "bar" if by != 1.0 else ""
		s.value = f[4] * by
		s.focus_mode = Control.FOCUS_NONE
		s.value_changed.connect(func(v): pit_set(f[0], v / by))
		box.add_child(s)
	if not t.nos_jets_hp.is_empty():
		var j := SpinBox.new()
		j.prefix = Lang.t("Nitrous stage 1")
		j.min_value = 0.0
		j.max_value = 300.0
		j.step = 5.0
		j.value = t.nos_jets_hp[0]
		j.focus_mode = Control.FOCUS_NONE
		j.value_changed.connect(func(v): pit_set("nos_jet_1", v))
		box.add_child(j)
	var nf := OptionButton.new()
	nf.focus_mode = Control.FOCUS_NONE
	for o in [[-1, "NOS: own call"], [0, "NOS: never"], [1, "NOS from 1st"], [2, "NOS from 2nd"], [3, "NOS from 3rd"], [4, "NOS from 4th"]]:
		nf.add_item(o[1])
		nf.set_item_metadata(nf.item_count - 1, o[0])
		if o[0] == int(Session.event.plan.nos_from):
			nf.select(nf.item_count - 1)
	nf.item_selected.connect(func(i): pit_set("plan_nos_from", nf.get_item_metadata(i)))
	box.add_child(nf)
	for p in [["plan_short_shift", "Short-shift"], ["plan_soft_launch", "Soft launch"]]:
		var c := CheckBox.new()
		c.text = p[1]
		c.button_pressed = Session.event.plan[PLAN_FIELDS[p[0]]]
		c.focus_mode = Control.FOCUS_NONE
		c.toggled.connect(func(on): pit_set(p[0], on))
		box.add_child(c)
	var done := Button.new()
	done.text = "Done"
	done.pressed.connect(pit_close)
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var foot := Kit.row(rows, 4)
	foot.add_child(done)
	var now := Kit.button(foot, "Race now", func():
		pit_close()
		continue_event())
	now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Nobody is driving now, so the keyboard and the gamepad may walk through it. (A number box is stood on in its field.)
	for c in box.get_children():
		c.focus_mode = Control.FOCUS_ALL if not c is SpinBox else Control.FOCUS_NONE
		if c is SpinBox:
			c.get_line_edit().focus_mode = Control.FOCUS_ALL
	if done.is_inside_tree():
		done.grab_focus()


func pit_close() -> void:
	if _pit_panel != null:
		_pit_panel.queue_free()
		_pit_panel = null


## How a result reads on the results slip: the time, why it didn't count, or (dial-in) ET on the dial.
static func result_text(r: Dictionary) -> String:
	if r.get("dnf", false) or r.get("red_light", false):
		return str(r.get("reason", ""))
	if r.has("dial"):
		var on := "ET %.3f on %.2f" % [float(r.et), float(r.dial)]
		return (str(r.reason) + " " + on) if float(r.get("breakout", 0.0)) > 0.0 else on
	return "%.3f" % float(r.total_s)


## Fields the pit offers right now (NOS jet only with nitrous fitted).
func pit_field_names() -> Array:
	var out := []
	for f in PIT_FIELDS:
		if f != "nos_jet_1" or not Session.build.clamped_tune().nos_jets_hp.is_empty():
			out.append(f)
	out.append_array(PLAN_FIELDS.keys())
	return out


## A sent driver's NOS gear: the plan's, else their own habit, else (with nitrous fitted) the car's
## own NOS setting — so "own call" never leaves your nitrous unused.
func _driver_nos_from(plan: Dictionary, p: AiProfile) -> int:
	var from := int(plan.get("nos_from", -1))
	if from >= 0:
		return from
	if p.nos_from_gear > 0:
		return p.nos_from_gear
	var t := Session.build.clamped_tune()
	if Session.build.parts.has("nos") and not t.nos_stage_from_gear.is_empty():
		return maxi(1, t.nos_stage_from_gear[0])
	return 0


## The contracted driver you send also drives the qualifying passes.
func _driver_qualifies() -> bool:
	var c := Session.career
	return c != null and net_race == null and not is_event_mode() and c.night.get("kind") == "qualifying" \
		and not c.contract(Session.driver_id).is_empty()


## A career test night counts passes that left the line (re-staging doesn't use one).
func _count_test_pass() -> void:
	if _road_week() and run != null and run.timeslip != null and run.timeslip.has_left():
		RoadWeek.note_pass(Session.career, run.timeslip.et_s() if run.timeslip.is_complete() else 0.0)
	if net_race == null and not is_event_mode() and _career_test_night() and run != null and run.timeslip != null and run.timeslip.has_left():
		Session.test_passes += 1
		if run.timeslip.is_complete():
			Session.career.qualify_pass(run.timeslip.et_s())
			if _speed_run() and not run.timeslip.red_light():
				Session.career.night["best_mph"] = maxf(float(Session.career.night.get("best_mph", 0.0)), run.timeslip.mph())


# --- ghosts ---------------------------------------------------------------------

## The chosen ghost in the lane beside you; it leaves when you do. Null when there is none.
func _ghost_beside(mine: DragRun) -> GhostRun:
	if Session.ghost.is_empty():
		return null
	var theirs := NetProtocol.spec_from_dict(Session.ghost.car)
	var g := GhostRun.new(theirs if theirs != null else spec, Session.ghost)
	g.finish_m = mine.finish_m
	g.you = mine
	return g


func _ghost_name() -> String:
	if Session.ghost.get("house", false):
		return Session.ghost.name
	return "Your best" if Session.ghost.name == "You" else "%s's ghost" % Session.ghost.name


## Who got to the line first after green, and by how much.
func ghost_result() -> String:
	if run.timeslip == null or not run.timeslip.is_complete():
		return "%s won" % _ghost_name()
	if Ghost.from_green_s(run) < 0.0:
		return "Red light - %s won" % _ghost_name()
	var mine := Ghost.from_green_s(run) + run.timeslip.et_s()
	var gap := _ghost_run.total_s() - mine
	if gap > 0.0:
		return "You beat %s by %.3f s" % [_ghost_name() if Session.ghost.name != "You" else "your best run", gap]
	return "%s won by %.3f s" % [_ghost_name(), -gap]
