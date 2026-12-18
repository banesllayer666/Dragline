class_name SettingsScreen
extends Control
## The settings, over whatever is on: sound, picture, language and help, and the way to the keys. The main menu, the garage
## and a race all open this same screen.

signal closed

const PAGES := [["sound", "Sound"], ["picture", "Picture"], ["races", "Races"], ["language", "Language and help"], ["keys", "Keys"]]
## Settings.breakdowns: what each choice is called, and what it means.
const BREAKDOWNS := [["Off", "Nothing breaks on a run. Parts still wear, and faults still come."],
	["Rare", "About a third as often as in real life."],
	["Realistic", "As often as you earn it: a fresh car about once in 150 runs, a worn-out one that is pushed hard once in 8."]]
## Settings.brake_once: what each way is called, and what it means.
const BRAKES := [["Hold", "It brakes as long as you hold it down, and you leave when you let go."],
	["Press once", "One press and it holds, the next one lets go: never two things to hold at once. The same on a gamepad."]]
const VOLUME_NAMES := {"volume": "Everything", "volume_engines": "Engines", "volume_effects": "Tools, tyres, buttons", "volume_ambience": "Surroundings"}

## What can be pressed, by name ("sound", "Full screen", "volume", ...).
var boxes := {}
var page := "sound"
var _body: VBoxContainer
var _keys: ControlsScreen = null


func _init() -> void:
	theme = PixelSkin.theme()
	size = Vector2(480, 270)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.04, 0.07, 0.8)
	dim.size = size
	add_child(dim)
	var plate := Panel.new()
	plate.position = Vector2(70, 26)
	plate.size = Vector2(340, 218)
	add_child(plate)
	var col := VBoxContainer.new()
	col.position = Vector2(82, 34)
	col.size = Vector2(316, 202)
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	col.add_child(Kit.text("Settings", PixelSkin.C_ACCENT, PixelSkin.TITLE, "head"))
	var tabs := Kit.row(col, 4)
	for p in PAGES:
		boxes[p[0]] = Kit.button(tabs, p[1], show_page.bind(p[0]))
	_body = Kit.column(col, 5)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	boxes["Done"] = Kit.button(Kit.row(col), "Done", close, true)
	show_page(page)
	boxes.Done.grab_focus.call_deferred()


func show_page(id: String) -> void:
	if id == "keys":
		_open_keys()
		return
	page = id
	for p in PAGES:
		boxes[p[0]].add_theme_stylebox_override("normal", PixelSkin.button_box("pressed" if p[0] == id else "normal"))
	Kit.clear(_body)
	match id:
		"sound":
			for v in Settings.VOLUMES:
				_volume_row(v)
			_body.add_child(Kit.dim("The engines you hear turn exactly as fast as the rev counter says.", PixelSkin.SMALL))
		"picture":
			_check("Full screen", Settings.fullscreen, "Fills the monitor (F11)", func(on): Boot.set_fullscreen(on))
			_check("Driver's seat", Settings.driver_view, "Races are seen from behind the wheel", func(on): Settings.driver_view = on)
			_check("Screen shake", Settings.shake, "The picture kicks at the start and when something breaks", func(on): Settings.shake = on)
			_check("Less flashing", Settings.calm, "No neon flicker, speed streaks or confetti", func(on): Settings.calm = on)
		"races":
			var row := Kit.row(_body)
			row.add_child(Kit.fill(Kit.text("Breakdowns")))
			for i in BREAKDOWNS.size():
				var b := Kit.button(row, BREAKDOWNS[i][0], set_breakdowns.bind(i))
				boxes[BREAKDOWNS[i][0]] = b
				if Mishap.setting() == i:
					b.add_theme_stylebox_override("normal", PixelSkin.button_box("pressed"))
			_body.add_child(Kit.wrapped(BREAKDOWNS[Mishap.setting()][1]))
			_body.add_child(Kit.wrapped("Tyres, engine, gearbox, turbo, plugs, starter, clutch, axle, and animals on the road. Never in your first two races. Rivals have them too.", PixelSkin.C_DIM, PixelSkin.SMALL))
			if Mishap.setting() != Settings.breakdowns:
				_body.add_child(Kit.wrapped("A Hardcore career is always realistic.", PixelSkin.C_ACCENT, PixelSkin.SMALL))
			var brake := Kit.row(_body)
			brake.add_child(Kit.fill(Kit.text("Transbrake")))
			for i in BRAKES.size():
				var b := Kit.button(brake, BRAKES[i][0], set_brake.bind(i == 1))
				boxes[BRAKES[i][0]] = b
				if int(Settings.brake_once) == i:
					b.add_theme_stylebox_override("normal", PixelSkin.button_box("pressed"))
			_body.add_child(Kit.wrapped(BRAKES[int(Settings.brake_once)][1], PixelSkin.C_DIM, PixelSkin.SMALL))
			var help := CheckBox.new()
			help.text = "Rivals ease off when I struggle"
			help.button_pressed = Settings.rival_help
			help.toggled.connect(set_rival_help)
			_body.add_child(help)
			boxes[help.text] = help
			_body.add_child(Kit.wrapped(_help_text(), PixelSkin.C_DIM, PixelSkin.SMALL))
		"language":
			var r := Kit.row(_body)
			r.add_child(Kit.fill(Kit.text("Language")))
			for l in [["en", "English"], ["pt_PT", "Português"]]:
				var b := Kit.button(r, l[1], set_language.bind(l[0]))
				b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
				boxes[l[0]] = b
				if Lang.now() == l[0]:
					b.add_theme_stylebox_override("normal", PixelSkin.button_box("pressed"))
			_check("Show hints", Settings.hints, "A short explanation the first time you come somewhere", func(on): Settings.hints = on)
			_check("Show everything from the start", Settings.show_all, "A new career opens things step by step. Tick this to have all of it at once", func(on): Settings.show_all = on)
			boxes["again"] = Kit.button(Kit.row(_body), "Show every hint again", func():
				Settings.hints_seen.clear()
				Settings.hints = true
				Settings.save()
				_show_again("language", "again"))
			_body.add_child(Kit.wrapped("The glossary in the menu explains everything, with pictures.", PixelSkin.C_DIM, PixelSkin.SMALL))


func set_language(id: String) -> void:
	Settings.language = id
	Settings.save()
	Lang.apply()
	_show_again("language", id)


func set_breakdowns(to: int) -> void:
	Settings.breakdowns = clampi(to, 0, 2)
	Settings.save()
	_show_again("races", BREAKDOWNS[Settings.breakdowns][0])


func set_brake(once: bool) -> void:
	Settings.brake_once = once
	Settings.save()
	_show_again("races", BRAKES[int(once)][0])


func set_rival_help(on: bool) -> void:
	Settings.rival_help = on
	Settings.save()
	_show_again("races", "Rivals ease off when I struggle")


## What the catch-up does (RivalMemory): in general, or for the career being played.
func _help_text() -> String:
	var c := Session.career
	if c != null and c.difficulty != "normal":
		return "Normal careers only: this one has no help."
	if c != null and Settings.rival_help:
		return RivalMemory.help_line(c)
	return "Slow at the lights or losing? Rivals start up to 0.08 s later. Normal careers only."


## The page is built anew, and with it the button that was pressed: the keyboard goes on standing there.
func _show_again(id: String, on: String) -> void:
	show_page(id)
	boxes[on].grab_focus()


func _volume_row(id: String) -> void:
	var r := Kit.row(_body)
	r.add_child(Kit.fill(Kit.text(VOLUME_NAMES[id])))
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 10
	s.step = 1
	s.value = Settings.get_volume(id)
	s.custom_minimum_size = Vector2(130, 14)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(s)
	var n := Kit.text(str(int(s.value)))
	n.custom_minimum_size.x = 16
	r.add_child(n)
	s.value_changed.connect(func(v):
		Settings._set_volume(id, int(v))
		n.text = str(int(v))
		Sound.apply()
		Settings.save()
		if id == "volume_engines":
			Sound.play("gear")
		else:
			Sound.play("click"))
	boxes[id] = s


func _check(title: String, on: bool, what: String, done: Callable) -> void:
	var c := CheckBox.new()
	c.text = title
	c.button_pressed = on
	c.toggled.connect(func(v):
		done.call(v)
		Settings.save())
	_body.add_child(c)
	boxes[title] = c
	_body.add_child(Kit.dim("     " + what, PixelSkin.SMALL))


func _open_keys() -> void:
	if _keys != null:
		return
	_keys = ControlsScreen.new()
	add_child(_keys)
	_keys.closed.connect(func():
		_keys = null
		boxes["keys"].grab_focus.call_deferred())


func close() -> void:
	Settings.save()
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if _keys == null and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
