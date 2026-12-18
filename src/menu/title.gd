extends Control
## Title screen: continue the career, start a new one (Normal / Hardcore), or the sandbox garage.

const GARAGE_SCENE := "res://src/garage/garage.tscn"

## Replaced in tests; switches scenes in the game.
var scene_changer: Callable = func(path: String): Fade.go(path)
## "continue", "normal", "hardcore", "sandbox", "controls", "quit" -> Button
var buttons := {}
var _status: Label
## Difficulty clicked once while a live career exists: a second click confirms the overwrite.
var _confirm := ""
var _menu: VBoxContainer
## The question after choosing a car, while it is open.
var asking: GameMenu = null
var starter: StarterScreen = null
var today: TodayScreen = null


func _ready() -> void:
	var from_today := Session.end_today()
	size = Vector2(480, 270)
	theme = PixelSkin.theme()
	var bg := ColorRect.new()
	bg.color = Color("181820")
	bg.size = size
	add_child(bg)
	var scene := ArtLibrary.ui("title")
	if scene != null:
		var pic := TextureRect.new()
		pic.texture = scene
		pic.size = size
		add_child(pic)
		move_child(pic, 1)
		add_child(TitleFx.new())
	var box := VBoxContainer.new()
	box.position = Vector2(16, 62)
	box.size = Vector2(150, 180)
	box.add_theme_constant_override("separation", 3)
	add_child(box)
	_menu = box
	Sound.ambience("crickets")
	var logo := TitleLogo.new()
	logo.position = Vector2(16, 14)
	add_child(logo)
	var ver := Label.new()
	ver.text = ("Preview of version %s. Your real career stays as it is." if Preview.on() else "version %s") % ProjectSettings.get_setting("application/config/version")
	if Preview.on():
		ver.add_theme_color_override("font_color", PixelSkin.C_ACCENT)
	ver.position = Vector2(4, 256)
	add_child(ver)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(150, 24)
	box.add_child(_status)
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 4)
	var pair2 := HBoxContainer.new()
	pair2.add_theme_constant_override("separation", 4)
	for b in [["continue", "Continue career", continue_career],
			["plus", "New Game+", new_game_plus],
			["normal", "New career - Normal", func(): new_career("normal")],
			["hardcore", "New career - Hardcore (broke = over)", func(): new_career("hardcore")],
			["sandbox", "Sandbox garage (free parts)", sandbox],
			["today", "Today's run", show_today],
			["lesson", "Learn to race", learn],
			["glossary", "Glossary", show_glossary],
			["controls", "Settings", show_controls],
			["player", "", show_player],
			["quit", "Quit", func(): get_tree().quit()]]:
		var btn := Button.new()
		btn.text = b[1]
		btn.pressed.connect(b[2])
		btn.visible = b[0] != "quit" or not Web.on()  # a browser tab is closed by its own cross
		var into: Control = {"today": pair, "lesson": pair, "glossary": pair2, "controls": pair2, "quit": pair2}.get(b[0], box)
		if into != box:
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if into.get_parent() == null:
				box.add_child(into)
		into.add_child(btn)
		buttons[b[0]] = btn
	var me := Web.player()
	buttons.player.visible = Web.on()
	buttons.player.text = "Player: " + me.name if not me.is_empty() else "Choose a name"
	_refresh()
	if Boot.crashed:
		_show_crash_note()
	if from_today:
		show_today()


const NEW_NAMES := {"normal": "New career - Normal", "hardcore": "New career - Hardcore (broke = over)"}


func status_text() -> String:
	return _status.text


func continue_career() -> void:
	var c := Session.peek_career()
	if c == null or c.over or not Session.load_career():
		_refresh()
		return
	scene_changer.call(GARAGE_SCENE)


func new_career(difficulty: String) -> void:
	var live := Session.peek_career()
	if live != null and not live.over and _confirm != difficulty:
		_confirm = difficulty
		_status.text = "This replaces your career (day %d) - click again to confirm" % live.day
		for k in ["normal", "hardcore"]:
			buttons[k].text = NEW_NAMES[k] if k != difficulty else "Replace your day %d career? Press again" % live.day
		return
	_confirm = ""
	choose_car(difficulty)


## The first car of the new career, one of four.
func choose_car(difficulty: String) -> StarterScreen:
	var s := StarterScreen.new()
	starter = s
	_behind(true)
	s.closed.connect(_behind.bind(false))
	s.chosen.connect(func(id: String):
		Session.start_career(difficulty, -1, id)
		s.queue_free()
		_behind(false)
		_ask_lesson())
	add_child(s)
	return s


## A new driver can do a run with somebody explaining it first.
func _ask_lesson() -> void:
	var m := GameMenu.open(self, "First time here?", "Straight to my garage", [["lesson", "Show me how to race first", func(): learn(true)]])
	m.buttons.settings.visible = false
	m.buttons.glossary.visible = false
	asking = m
	m.closed.connect(func():
		asking = null
		if not Session.lesson:
			scene_changer.call(GARAGE_SCENE))


## One run alone with every step explained, in the car you have (a new career goes on afterwards).
func learn(then_career := false) -> void:
	Session.begin_lesson(then_career)
	scene_changer.call("res://src/race/race.tscn")


func show_glossary() -> Glossary:
	var g := Glossary.new()
	_behind(true)
	g.closed.connect(func():
		_behind(false)
		buttons.glossary.grab_focus())
	add_child(g)
	return g


## One race a day, the same for everybody (TodaysRun); no career needed.
func show_today() -> TodayScreen:
	today = TodayScreen.new()
	_behind(true)
	today.closed.connect(func():
		today = null
		_behind(false)
		buttons.today.grab_focus())
	today.started.connect(func(): scene_changer.call("res://src/race/race.tscn"))
	add_child(today)
	return today


## Only the front screen can be walked through.
func _behind(on: bool) -> void:
	_menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if on else Control.FOCUS_BEHAVIOR_INHERITED


## Starts again from the bottom with the same car, against rivals who match it.
func new_game_plus() -> void:
	if _confirm != "plus":
		_confirm = "plus"
		buttons.plus.text = "Start again from the bottom? Press again"
		_status.text = "You keep the car you drive, its parts, your tools and your statistics. Other cars, parts and money stay behind. Every rival matches your car: only a near-perfect tune and drive win."
		return
	_confirm = ""
	var no := "" if Session.load_career() else "There is no career to start from"
	if no == "":
		no = Session.start_new_game_plus()
	if no == "":
		scene_changer.call(GARAGE_SCENE)
	else:
		_refresh()
		_status.text = no


func show_controls() -> SettingsScreen:
	var c := SettingsScreen.new()
	_behind(true)
	c.closed.connect(func():
		_behind(false)
		buttons.controls.grab_focus())
	add_child(c)
	return c


## The last session crashed: where the report is, so it can be sent.
func _show_crash_note() -> void:
	var b := Button.new()
	b.text = "The game crashed last time.\nOpen the folder with crash_report.txt"
	b.position = Vector2(290, 6)
	b.pressed.connect(func():
		OS.shell_open(ProjectSettings.globalize_path("user://"))
		b.queue_free())
	add_child(b)


## In a browser: the code that opens this career elsewhere; pressed again, another player.
func show_player() -> void:
	if _confirm == "player" or Web.player().is_empty():
		Web.change_player()
		return
	_confirm = "player"
	_status.text = "Your code: %s. It opens your career in another browser." % Web.player().code
	buttons.player.text = "Not %s? Press again" % Web.player().name


func sandbox() -> void:
	Session.enter_sandbox()
	scene_changer.call(GARAGE_SCENE)


func _refresh() -> void:
	var c := Session.peek_career()
	buttons.continue.disabled = c == null or c.over
	buttons.plus.visible = c != null and c.world.won and not c.over
	buttons.plus.text = "New Game+" if c == null or c.round_no == 0 else "New Game+ %d" % (c.round_no + 1)
	if not Session.career_exists():
		_status.text = "No career yet"
	elif c == null and Session.career_too_new():
		_status.text = "Your career was saved by a newer version of the game: update it to go on"
	elif c == null:
		_status.text = "Career save damaged - start a new one"
	elif c.over:
		_status.text = "Career over (day %d) - start a new one" % c.day
	else:
		_status.text = "Day %d %s   %s   %s%s" % [c.day, c.weekday(), Career.fmt_money(c.money), c.mode_name(),
			"   - Number 1!" if c.world.won else ""]
	var first: Button = buttons.normal if buttons.continue.disabled else buttons.continue
	PixelSkin.make_primary(first)
	(func():
		if is_instance_valid(first) and first.get_focus_mode_with_override() != Control.FOCUS_NONE:
			first.grab_focus()).call_deferred()
