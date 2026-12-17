extends SceneTree
## Headless friends server:
##   godot --headless --path . -s res://src/net/server_main.gd -- --key <group key> [--port 7777]

var server: NetServer


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var port := NetProtocol.DEFAULT_PORT
	var key := OS.get_environment("RG_KEY")
	var i := 0
	while i < args.size():
		if args[i] == "--port" and i + 1 < args.size():
			port = int(args[i + 1])
			i += 1
		elif args[i] == "--key" and i + 1 < args.size():
			key = args[i + 1]
			i += 1
		i += 1
	if key == "" or port <= 0 or port > 65535:
		print("usage: godot --headless --path . -s res://src/net/server_main.gd -- --key <group key> [--port 7777]")
		quit(2)
		return
	Engine.max_fps = 120
	server = NetServer.new(Lobby.new(key, Hall.new("user://hall_server.json")))
	var err := server.listen(port)
	if err != OK:
		printerr("Can't listen on port %d (error %d)" % [port, err])
		quit(1)
		return
	print("Redline Garage friends server %s listening on port %d" % [NetProtocol.version(), port])


func _process(delta: float) -> bool:
	if server != null:
		server.poll(delta)
	return false
