class_name Loopback
extends RefCounted
## A Lobby and fake clients in one process, no sockets: each tick delivers the server's messages,
## steps every client's NetRace with a NetBot, sends the clients' messages back, ticks the server.

const DT := 1.0 / 120.0

var lobby: Lobby
var time_s := 0.0
## peer -> {"bot", "race" (NetRace|null), "races", "results", "connected", "auto_next", "rewrite"}
var clients := {}


func _init(seed := 1) -> void:
	lobby = Lobby.new("key")
	lobby.rng.seed = seed


func join(peer: int, name: String, spec: CarSpec = null) -> void:
	clients[peer] = {"bot": NetBot.new(), "race": null, "races": 0, "results": [], "connected": true,
		"auto_next": true, "rewrite": Callable(), "inbox": []}
	lobby.handle(peer, {"t": "hello", "name": name, "key": "key", "version": NetProtocol.version()})
	if spec != null:
		lobby.handle(peer, {"t": "set_car", "car": NetProtocol.spec_to_dict(spec)})


## A player's message. Like the game, agreeing to a stake says which car of the other one they were looking at.
func send(peer: int, msg: Dictionary) -> void:
	if msg.get("t") in ["accept_stake", "start_room"] and not msg.has("seen") and lobby.room_of(peer) != null:
		var shown := lobby.room_of(peer).offers_shown()
		shown.erase(str(peer))
		if not shown.is_empty():
			msg = msg.duplicate()
			msg["seen"] = shown.values()[0]
	lobby.handle(peer, msg)


func drop(peer: int) -> void:
	clients[peer].connected = false
	lobby.peer_left(peer)


func room() -> NetRoom:
	return lobby.rooms.values()[0] if not lobby.rooms.is_empty() else null


func tick() -> void:
	var out := lobby.outbox
	lobby.outbox = []
	for o in out:
		var c = clients.get(o.to)
		if c != null and c.connected:
			var msg := _wire(o.msg)
			c.inbox.append(msg)
			_deliver(o.to, c, msg)
	for peer in clients:
		var c: Dictionary = clients[peer]
		if not c.connected or c.race == null:
			continue
		var nr: NetRace = c.race
		var run := nr.my_run()
		nr.step(c.bot.input_for(run) if run != null else RunInput.make(0.0, false), DT)
		for m in nr.take_outgoing():
			if c.rewrite.is_valid():
				m = c.rewrite.call(m)
			lobby.handle(peer, _wire(m))
	lobby.tick(DT)
	time_s += DT


## Ticks until `cond` is true or `max_s` of game time passed; returns whether `cond` came true.
func run_until(cond: Callable, max_s: float) -> bool:
	var end := time_s + max_s
	while time_s < end:
		if cond.call():
			return true
		tick()
	return cond.call()


func last_results(peer: int) -> Dictionary:
	var r: Array = clients[peer].results
	return r[-1] if not r.is_empty() else {}


func is_done(peer: int) -> bool:
	return last_results(peer).get("status", "") == "done"


## Through JSON and back, as on a real connection (ints become floats).
static func _wire(msg: Dictionary) -> Dictionary:
	return NetProtocol.decode(NetProtocol.encode(msg))


func _deliver(peer: int, c: Dictionary, msg: Dictionary) -> void:
	match msg.t:
		"race":
			c.race = NetRace.new(msg, peer)
			c.races += 1
		"tree":
			if c.race != null and c.race.race_id == msg.race_id:
				c.race.on_tree(msg.delay_s, msg.out, float(msg.get("wait_s", 0.0)))
		"state":
			if c.race != null and c.race.race_id == msg.race_id:
				c.race.on_state(msg.lane, msg.s)
		"stake_on":
			if c.get("holds", true):
				lobby.handle(peer, {"t": "stake_held", "id": msg.id, "ok": true})
		"results":
			c.results.append(msg)
			if c.auto_next and msg.status != "done":
				lobby.handle(peer, {"t": "next"})
