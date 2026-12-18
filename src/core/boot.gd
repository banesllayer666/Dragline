extends Node
## Autoload "Boot": command-line modes of the game (after `--`):
##   --selftest                          checks the game's content is all there, then quits
##   --server --key <key> [--port 7777]  runs the friends server (key also from RG_KEY)

const CARS := 59  ## and 22 more when their pictures are drawn (CarCatalog.WAITING_FOR_ART)
const PARTS := 200
const DRIVERS := 48
const VENUES := 29


## The session before this one ended in a crash (see FlightLog); the title says so.
var crashed := false


func _ready() -> void:
	Settings.load_from()
	Lang.apply()
	Sound.apply.call_deferred()
	var args := OS.get_cmdline_user_args()
	if Web.on():  # the browser owns the window, and a closed tab isn't a crash
		Settings.fullscreen = false
	elif DisplayServer.get_name() != "headless" and args.is_empty():
		crashed = FlightLog.start(FlightLog.LIVE, FlightLog.REPORT, FlightLog.previous_engine_log())
		_fits = true
		fit_screen()
	if args.has("--selftest"):
		var missing := self_test()
		for m in missing:
			printerr("selftest: " + m)
		print("selftest: %s" % ("OK" if missing.is_empty() else "%d problems" % missing.size()))
		get_tree().quit(0 if missing.is_empty() else 1)
	elif args.has("--server"):
		var o := server_options(args, OS.get_environment("RG_KEY"))
		if o.has("error"):
			printerr(o.error)
			get_tree().quit(2)
			return
		Engine.max_fps = 120
		if Net.run_dedicated(o.key, o.port) != OK:
			printerr("Can't listen on port %d" % o.port)
			get_tree().quit(1)
			return
		print("Redline Garage friends server %s listening on port %d" % [NetProtocol.version(), o.port])


## Only a game with a window follows the monitor (not servers, tests or the self-test).
var _fits := false
## The monitor the window was last fitted to: [number, size].
var _monitor := []
var _look_in := 0.5


func fit_screen() -> void:
	if not _fits:
		return
	var w := get_window()
	ScreenFit.apply(w, Settings.fullscreen, w.current_screen)
	_monitor = [w.current_screen, DisplayServer.screen_get_size(w.current_screen)]
	FlightLog.mark("screen %s, window %s%s" % [_monitor[1], w.size, " (full)" if Settings.fullscreen else ""])


func set_fullscreen(on: bool) -> void:
	Settings.fullscreen = on
	if Web.on():
		get_window().mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED
		return
	Settings.save()
	fit_screen()


func _input(event: InputEvent) -> void:
	KeyBinds.saw(event)
	if _fits and ScreenFit.is_toggle(event):
		get_viewport().set_input_as_handled()
		set_fullscreen(not Settings.fullscreen)


## Moved to another monitor, or the monitor's resolution changed: fit again. (A size the player dragged is kept.)
func _process(delta: float) -> void:
	_look_in -= delta
	if not _fits or _look_in > 0.0:
		return
	_look_in = 0.5
	var w := get_window()
	if w.mode != Window.MODE_MINIMIZED and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) \
			and _monitor != [w.current_screen, DisplayServer.screen_get_size(w.current_screen)]:
		fit_screen()


func _exit_tree() -> void:
	FlightLog.stop()


## What is missing from this build (nothing = []). Packaging can drop files the code only finds by listing folders.
static func self_test() -> Array[String]:
	var out: Array[String] = []
	var drivers := 0
	var venues := 0
	for r in WorldData.regions():
		drivers += AiProfile.for_region(r.id).size() if r.id != "finals" else 0
		for v in WorldData.venues_in(r.id):
			venues += 1
	var counts := [["cars", CarCatalog.all().size(), CARS], ["parts", PartCatalog.all().size(), PARTS],
		["drivers", drivers, DRIVERS], ["venues", venues, VENUES]]
	for c in counts:
		if c[1] != c[2]:
			out.append("%s: found %d of %d" % c)
	if FaultCatalog.for_slot("ignition").is_empty():
		out.append("faults: none")
	for m in CarCatalog.all():
		if ArtLibrary.car_layers(m.id).size() < 4 or ArtLibrary.car_anchors(m.id).get("wheels", []).size() != 2:
			out.append("art: " + m.display_name)
	for r in WorldData.regions().map(func(x): return x.id) + [WorldState.HIDDEN]:
		for v in WorldData.venues_in(r):
			if ArtLibrary.backdrop(v.id) == null:
				out.append("art: %s backdrop" % v.display_name)
		for p in AiProfile.for_region(r) if r != "finals" else []:
			if People.body(p.id) == null or ArtLibrary.portrait(p.id) == null:
				out.append("art: " + p.display_name)
	if AiProfile.for_region(WorldState.HIDDEN).size() != 5 or PartCatalog.black().size() != 8 or CarCatalog.get_model("nocturne") == null:
		out.append("the Undermarket is incomplete")
	for style in Livery.OPTIONS.wheel_style:
		if WheelArt._rim(style) == null:
			out.append("art: %s wheel" % style)
	return out


## {"key", "port"} or {"error"}.
static func server_options(args: Array, env_key: String) -> Dictionary:
	var key := env_key
	var port := NetProtocol.DEFAULT_PORT
	for i in args.size():
		if args[i] == "--key":
			key = str(args[i + 1]) if i + 1 < args.size() else ""
		elif args[i] == "--port" and i + 1 < args.size():
			port = str(args[i + 1]).to_int()
	if key == "" or port <= 0 or port > 65535:
		return {"error": "usage: --server --key <group key> [--port %d]   (or set RG_KEY)" % NetProtocol.DEFAULT_PORT}
	return {"key": key, "port": port}
