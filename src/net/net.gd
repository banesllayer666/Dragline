extends Node
## Autoload "Net": the connection to a friends server, kept while scenes change. Can also host a
## server inside the game. Lobby lists are kept here; race messages are queued for the race scene.

enum State { OFFLINE, CONNECTING, ONLINE }

const DEFAULT_SETTINGS_PATH := "user://net.json"
const RACE_MESSAGES: PackedStringArray = ["race", "tree", "state", "results"]
const MAX_QUEUE := 4000
const HALL_PATH := "user://hall.json"
const DEDICATED_HALL_PATH := "user://hall_server.json"
const OWN_BEST_PATH := "user://ghosts.json"

var state := State.OFFLINE
var my_id := 0
var players: Array = []
var rooms: Array = []
var last_error := ""
var settings := {}
var settings_path := DEFAULT_SETTINGS_PATH
## The latest "race" message until the race scene takes it.
var pending_race := {}
## The server's ladder: class -> rows {"name", "et", "mph", "car"}.
var ladder := {}
## A ghost that was asked for, until the garage takes it.
var ghost := {}
## The server's board of today's run (DayBoard.message), {} until it answers, and the ghost it sent of the one just ahead of you.
var day_board := {}
var day_ghost := {}
## Goes up when one of them comes in, for the screens.
var day_news := 0
var _day_sent := {}  ## day -> the best time this server was told
## How the last stake against a friend ended, for the screens.
var stake_note := ""
## What this game agreed to race for (Session.stake_ticket), until the server starts it.
var accepted := {}
## Which server this is (its Hall's id).
var server_id := ""
const ASK_EVERY_S := 5.0
var _ask_in := ASK_EVERY_S
## Your own best run per class, kept on this PC (works offline).
var own_best := Hall.new()
## Test seam: when valid, outgoing messages go here instead of the socket.
var transport: Callable

var client: NetClient = null
var server: NetServer = null
var _hello := {}
var _hello_sent := false
var _queue: Array[Dictionary] = []


func _ready() -> void:
	load_settings()
	own_best = Hall.new(OWN_BEST_PATH)


func _process(delta: float) -> void:
	poll(delta)
	_ask_in -= delta
	if _ask_in <= 0.0:
		_ask_in = ASK_EVERY_S
		ask_about_stake()


static func default_settings() -> Dictionary:
	if Web.on():  # the page's server knows its players: no key to type
		return {"address": Web.friends_address(), "name": Web.player().get("name", ""), "key": Web.player().get("token", "")}
	return {"address": "127.0.0.1:%d" % NetProtocol.DEFAULT_PORT, "name": "", "key": ""}


## "host", "host:port" or a ws:// URL → a ws:// URL (default port 7777).
static func url_for(address: String) -> String:
	var a := address.strip_edges()
	if a.begins_with("ws://") or a.begins_with("wss://"):
		return a
	if not a.contains(":"):
		a += ":%d" % NetProtocol.DEFAULT_PORT
	return "ws://" + a


func is_hosting() -> bool:
	return server != null


## Connects to a server (stops hosting one here).
func connect_to_server(address: String, name: String, key: String) -> void:
	_stop_server()
	connect_client(address, name, key)


## Hosts a server in this game on `port` and joins it.
func host(port: int, name: String, key: String) -> Error:
	disconnect_from_server()
	server = NetServer.new(Lobby.new(key, Hall.new(HALL_PATH)))
	var err := server.listen(port)
	if err != OK:
		server = null
		last_error = "Can't host on port %d" % port
		return err
	connect_client("127.0.0.1:%d" % port, name, key)
	return OK


## Runs the friends server without playing (baneserver).
func run_dedicated(key: String, port: int) -> Error:
	disconnect_from_server()
	server = NetServer.new(Lobby.new(key, Hall.new(DEDICATED_HALL_PATH)))
	var err := server.listen(port)
	if err != OK:
		server = null
	return err


## Connects the client only (a hosted server keeps running).
func connect_client(address: String, name: String, key: String) -> void:
	_close_client()
	settings = {"address": address, "name": name, "key": key}
	save_settings()
	last_error = ""
	client = NetClient.new()
	if client.connect_to(url_for(address)) != OK:
		client = null
		last_error = "Can't connect to %s" % address
		return
	_hello = {"t": "hello", "name": name, "key": key, "version": NetProtocol.version()}
	_hello_sent = false
	state = State.CONNECTING


func disconnect_from_server() -> void:
	_close_client()
	_stop_server()


func poll(dt := 0.016) -> void:
	if server != null:
		server.poll(dt)
	if client == null:
		return
	if not _hello_sent and client.is_open():
		client.send(_hello)
		_hello_sent = true
	for m in client.poll():
		receive(m)
	if client != null and client.closed:
		if last_error == "":
			last_error = "Disconnected from the server" if state == State.ONLINE else "Can't reach the server"
		_close_client()


func send(msg: Dictionary) -> void:
	if transport.is_valid():
		transport.call(msg)
	elif client != null and client.is_open():
		client.send(msg)


func send_car() -> void:
	if Session.is_today():
		return  # that car isn't yours
	if Session.build != null and Session.build.apart:
		return  # in pieces: friends keep racing the car as it was until the work is done
	send({"t": "set_car", "car": NetProtocol.spec_to_dict(Session.race_spec()), "look": Session.livery.to_dict(), "fit": WheelArt.fit_of(Session.build), "risk": Mishap.mine()})


## A quarter-mile you just drove: kept if it's your best, and offered to the friends ladder when online.
func post_run(run: DragRun) -> void:
	var g := Ghost.from_run(run, Session.livery, WheelArt.fit_of(Session.build))
	if g.is_empty():
		return
	own_best.submit("You", g)
	if state == State.ONLINE:
		send({"t": "post_run", "run": g})


## A race for a stake whose end we missed: ask the server how it went.
func ask_about_stake() -> void:
	if state == State.ONLINE and _is_stake_server():
		send({"t": "stake_status", "id": Session.career.friend_stake.id})


## Whether this is the server that knows how our open stake ended.
func _is_stake_server() -> bool:
	var c := Session.career
	return c != null and not c.friend_stake.is_empty() and c.friend_stake.server == server_id


func receive(msg: Dictionary) -> void:
	match msg.get("t"):
		"welcome":
			my_id = int(msg.get("id", 0))
			server_id = str(msg.get("server", ""))
			state = State.ONLINE
			last_error = ""
			send_car()
			ask_about_stake()
		"lobby":
			if msg.get("players") is Array and msg.get("rooms") is Array:
				players = msg.players.filter(func(p): return p is Dictionary and NetProtocol.is_number(p.get("id")) and p.get("name") is String)
				rooms = msg.rooms.filter(func(r): return r is Dictionary and NetProtocol.is_number(r.get("id")) and NetProtocol.is_number(r.get("host")) \
					and NetProtocol.is_number(r.get("size")) and r.get("members") is Array and r.members.all(NetProtocol.is_number) and r.get("started") is bool)
		"stake_on":
			var why := Session.begin_friend_stake(msg, accepted)
			accepted = {}
			stake_note = why
			send({"t": "stake_held", "id": msg.get("id"), "ok": why == ""})
		"stake_result":
			var note := Session.settle_friend_stake(msg) if _is_stake_server() else ""
			if note != "":
				stake_note = note
				send_car()  # it may be another car now
			if Session.career != null and str(Session.career.friend_stake.get("id")) != str(msg.get("id")):
				send({"t": "stake_settled", "id": msg.get("id")})  # the server needn't keep it for us
		"ladder":
			if msg.get("classes") is Dictionary:
				ladder = msg.classes
		"ghost":
			ghost = Ghost.clean(msg.get("run"))
		"day_board":
			_take_day_board(msg)
		"day_ghost":
			if NetProtocol.is_number(msg.get("day")) and int(msg.day) in [TodaysRun.today(), TodaysRun.today() - 1]:
				day_ghost = {"day": int(msg.day), "run": TodaysRun.whole(msg.get("run"), int(msg.day))}
				day_news += 1
		"error":
			last_error = str(msg.get("msg", "Error"))
		var t:
			if RACE_MESSAGES.has(t):
				if t == "race":
					if not (msg.get("lanes") is Array) or msg.lanes.size() < 1 or msg.lanes.size() > RaceEvent.MAX_ENTRANTS:
						return
					stake_note = ""
					pending_race = msg
					_queue = [msg]  # everything older belongs to a race that is over
				elif _queue.size() < MAX_QUEUE:
					_queue.append(msg)


# --- today's run -------------------------------------------------------------------

## Asks for the board of that date and for the ghost just ahead of your best time. A server that doesn't know them says nothing.
func ask_day(day: int) -> void:
	if state == State.ONLINE:
		send({"t": "get_day", "day": day})
		send({"t": "get_day_ghost", "day": day, "et": TodayBook.mine().best_et(day)})


## Tells the server your best run of that date, unless it knows.
func post_day(day: int) -> void:
	var g := TodayBook.mine().best(day)
	if state != State.ONLINE or g.is_empty() or _day_sent.get(day, 0.0) == float(g.et):
		return
	_day_sent[day] = float(g.et)
	send({"t": "post_day", "day": day, "run": g})


## The board of that date, {} when there is only yours.
func board_of(day: int) -> Dictionary:
	return day_board if state == State.ONLINE and day_board.get("day") == day else {}


func _take_day_board(msg: Dictionary) -> void:
	if not ["day", "of", "place", "et"].all(func(k): return NetProtocol.is_number(msg.get(k))) or not (msg.get("rows") is Array) or not (msg.get("before") is Array):
		return
	var fits := func(r, speed: bool): return r is Dictionary and r.get("name") is String and NetProtocol.is_number(r.get("et")) and (not speed or NetProtocol.is_number(r.get("mph")))
	day_board = {"day": int(msg.day), "of": int(msg.of), "place": int(msg.place), "et": float(msg.et),
		"rows": msg.rows.filter(fits.bind(true)).slice(0, DayBoard.TOP).map(func(r): return {"name": r.name.left(Lobby.MAX_NAME), "et": float(r.et), "mph": float(r.mph)}),
		"before": msg.before.filter(func(r): return fits.call(r, false) and NetProtocol.is_number(r.get("day"))).slice(0, TodaysRun.KEEP_DAYS).map(func(r): return {"day": int(r.day), "name": r.name.left(Lobby.MAX_NAME), "et": float(r.et)})}
	day_news += 1
	var mine := TodayBook.mine().best_et(day_board.day)
	if mine > 0.0 and (day_board.place == 0 or mine < day_board.et - 0.0005):
		post_day(day_board.day)  # driven without a connection


func take_race_messages() -> Array[Dictionary]:
	var q := _queue
	_queue = []
	return q


## The room this player is in (from the last lobby message), or {}.
func my_room() -> Dictionary:
	for r in rooms:
		for m in r.get("members", []):
			if int(m) == my_id:
				return r
	return {}


func player_name(id: int) -> String:
	for p in players:
		if int(p.id) == id:
			return p.name
	return "?"


func save_settings() -> void:
	var f := FileAccess.open(settings_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings))


func load_settings() -> void:
	settings = default_settings()
	if not FileAccess.file_exists(settings_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(settings_path)) != OK or not (json.data is Dictionary):
		return
	for k in settings:
		if json.data.get(k) is String and not Web.on():  # a page only reaches its own server, as its own player
			settings[k] = json.data[k]


func _close_client() -> void:
	if client != null:
		client.close()
	client = null
	state = State.OFFLINE
	my_id = 0
	players = []
	rooms = []
	pending_race = {}
	_queue = []
	ladder = {}
	ghost = {}
	day_board = {}
	day_ghost = {}
	_day_sent = {}
	accepted = {}
	server_id = ""
	_hello_sent = false


func _stop_server() -> void:
	if server != null:
		server.stop()
	server = null
