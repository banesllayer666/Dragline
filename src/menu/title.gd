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


func _ready() -> void:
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
	add_child(box)
	var logo := TitleLogo.new()
	logo.position = Vector2(16, 14)
	add_child(logo)
	var ver := Label.new()
	ver.text = "version %s" % ProjectSettings.get_setting("application/config/version")
	ver.position = Vector2(4, 256)
	add_child(ver)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(150, 24)
	box.add_child(_status)
	for b in [["continue", "Continue career", continue_career],
			["plus", "New Game+", new_game_plus],
			["normal", "New career - Normal", func(): new_career("normal")],
			["hardcore", "New career - Hardcore (broke = over)", func(): new_career("hardcore")],
			["sandbox", "Sandbox garage (free parts)", sandbox],
			["controls", "Controls and screen", show_controls],
			["player", "", show_player],
			["quit", "Quit", func(): get_tree().quit()]]:
		var btn := Button.new()
		btn.text = b[1]
		btn.pressed.connect(b[2])
		btn.visible = b[0] != "quit" or not Web.on()  # a browser tab is closed by its own cross
		box.add_child(btn)
		buttons[b[0]] = btn
	var me := Web.player()
	buttons.player.visible = Web.on()
	buttons.player.text = "Player: " + me.name if not me.is_empty() else "Choose a name"
	_refresh()
	if Boot.crashed:
		_show_crash_note()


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
	Session.start_career(difficulty)
	scene_changer.call(GARAGE_SCENE)


## Starts again from the bottom with the same car, against rivals who match it.
func new_game_plus() -> void:
	if _confirm != "plus":
		_confirm = "plus"
		buttons.plus.text = "Start again from the bottom? Press again"
		_status.text = "You keep the car you drive, its parts, your tools and your statistics. Other cars, parts and money stay behind. Every rival matches your car: only a near-perfect tune and drive win."
		return
	_confirm = ""
	if Session.load_career() and Session.start_new_game_plus() == "":
		scene_changer.call(GARAGE_SCENE)
	else:
		_refresh()


func show_controls() -> ControlsScreen:
	var c := ControlsScreen.new()
	var menu: Control = buttons.controls.get_parent()
	menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED  # only the front screen can be walked through
	c.closed.connect(func():
		menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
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
