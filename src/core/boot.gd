extends Node
## Autoload "Boot": command-line modes of the game (after `--`):
##   --selftest                          checks the game's content is all there, then quits
##   --server --key <key> [--port 7777]  runs the friends server (key also from RG_KEY)

const CARS := 35
const PARTS := 142
const DRIVERS := 32
const VENUES := 21


## The session before this one ended in a crash (see FlightLog); the title says so.
var crashed := false


func _ready() -> void:
	Settings.load_from()
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() != "headless" and args.is_empty():
		crashed = FlightLog.start(FlightLog.LIVE, FlightLog.REPORT, FlightLog.previous_engine_log())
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
		print("Redline Garage friends server %s listening on port %d" % [NetProtocol.VERSION, o.port])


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
	for r in WorldData.regions():
		for v in WorldData.venues_in(r.id):
			if ArtLibrary.backdrop(v.id) == null:
				out.append("art: %s backdrop" % v.display_name)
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
