class_name NetServer
extends RefCounted
## The friends server's sockets: accepts WebSocket connections on one TCP port, feeds decoded
## messages to the Lobby and sends its outbox. Call poll() often (every frame).

## Bytes a client may send in one go before the connection is dropped.
const INBOUND_BUFFER := 1 << 16
## Refused peers are closed this long after their error message, so it reaches them first.
const REFUSE_CLOSE_DELAY_MS := 250
## A connection that hasn't finished the WebSocket handshake in this time is dropped.
const HANDSHAKE_TIMEOUT_S := 5.0
## Silent connections (a pulled cable) are found this often, so the player can come back under their name.
const HEARTBEAT_S := 5.0

## Connections at once, and from one address (not counted for this machine itself, where a tunnel ends).
const MAX_PEERS := 64
const MAX_PER_ADDRESS := 16
## Whoever hasn't said who they are by now is dropped.
const HELLO_TIMEOUT_S := 8.0
## A closed connection that doesn't answer is cut after this long.
const CLOSING_TIMEOUT_MS := 2000
## Messages a second one player may send (racing takes about 20), and how many of those that make work for everybody.
const RATE := 90.0
const COSTLY_RATE := 3.0
const COSTLY_BURST := 12.0
## The same in bytes. A car at stake or a run for the ladder is 15 to 30 KB, racing 3 KB a second.
const BYTES_RATE := 65536.0
const BYTES_BURST := 262144.0
## Nobody needs more than this to say who they are.
const HELLO_BYTES := 4096
## So long without a poll and the others may have taken the server for dead.
const STALL_MS := 2000
const LADDER_EVERY_S := 15.0
const COSTLY: PackedStringArray = ["set_car", "create_room", "join_room", "leave_room", "start_room", "accept_stake", "post_run", "get_ghost", "stake_status", "stake_held", "stake_settled",
	"get_day", "post_day", "get_day_ghost"]

var lobby: Lobby
var _room_left := {}  ## id -> [messages, costly messages, bytes] they may still send
var _address := {}  ## id -> where they connect from
var _closing_ms := {}  ## id -> since when
var _tcp := TCPServer.new()
var _peers := {}  ## id -> WebSocketPeer
var _opened_ms := {}  ## id -> when the TCP connection came in
var _close_at_ms := {}  ## id -> when to close a refused peer (after its error went out)
var _next_id := 1
var _polled_ms := -1


func _init(p_lobby: Lobby) -> void:
	lobby = p_lobby
	lobby.threaded = true
	lobby.hall.save_every_s = LADDER_EVERY_S


func listen(port: int, bind := "*") -> Error:
	return _tcp.listen(port, bind)


func stop() -> void:
	lobby.stop()
	for ws in _peers.values():
		ws.close()
	_peers.clear()
	_opened_ms.clear()
	_close_at_ms.clear()
	_tcp.stop()


func peer_count() -> int:
	return _peers.size()


func poll(dt: float) -> void:
	if _polled_ms >= 0 and Time.get_ticks_msec() - _polled_ms > STALL_MS:
		lobby.stalled()
	while _tcp.is_connection_available():
		var tcp := _tcp.take_connection()
		var from := tcp.get_connected_host()
		if not may_connect(from):
			tcp.disconnect_from_host()
			continue
		var ws := WebSocketPeer.new()
		ws.inbound_buffer_size = INBOUND_BUFFER
		ws.outbound_buffer_size = INBOUND_BUFFER * 4
		ws.heartbeat_interval = HEARTBEAT_S
		if ws.accept_stream(tcp) == OK:
			_peers[_next_id] = ws
			_opened_ms[_next_id] = Time.get_ticks_msec()
			_address[_next_id] = from
			_next_id += 1
	for id in _peers.keys():
		var ws: WebSocketPeer = _peers[id]
		ws.poll()
		if _close_at_ms.has(id) and Time.get_ticks_msec() >= _close_at_ms[id]:
			_close_at_ms.erase(id)
			ws.close(1000, "refused")
		var state := ws.get_ready_state()
		if state == WebSocketPeer.STATE_OPEN:
			while ws.get_available_packet_count() > 0:
				var packet := ws.get_packet()
				if _close_at_ms.has(id) or lobby.kick.has(id):
					continue
				# Counted before anybody looks at it: rubbish is work too.
				if not spend(id, packet.size()) or (packet.size() > HELLO_BYTES and not lobby.players.has(id)):
					lobby.send(id, {"t": "error", "msg": "Too many messages"})
					lobby.kick.append(id)
					break
				var msg := NetProtocol.decode(packet.get_string_from_utf8()) if ws.was_string_packet() else {}
				if not msg.is_empty() and may(id, msg):
					lobby.handle(id, msg)
			if not lobby.players.has(id) and not _close_at_ms.has(id) and Time.get_ticks_msec() - _opened_ms[id] > HELLO_TIMEOUT_S * 1000.0:
				ws.close()
		elif state == WebSocketPeer.STATE_CLOSING:
			if not _closing_ms.has(id):
				_closing_ms[id] = Time.get_ticks_msec()
			elif Time.get_ticks_msec() - _closing_ms[id] > CLOSING_TIMEOUT_MS:
				ws.close(-1)
		elif state == WebSocketPeer.STATE_CONNECTING:
			if Time.get_ticks_msec() - _opened_ms[id] > HANDSHAKE_TIMEOUT_S * 1000.0:
				ws.close()
		elif state == WebSocketPeer.STATE_CLOSED:
			_peers.erase(id)
			_opened_ms.erase(id)
			_close_at_ms.erase(id)
			_room_left.erase(id)
			_address.erase(id)
			_closing_ms.erase(id)
			lobby.peer_left(id)
	_refill(dt)
	lobby.tick(dt)
	_flush()
	_polled_ms = Time.get_ticks_msec()


func may_connect(from: String) -> bool:
	if _peers.size() >= MAX_PEERS:
		return false
	return from in ["127.0.0.1", "::1", "0:0:0:0:0:0:0:1"] or _address.values().count(from) < MAX_PER_ADDRESS


func _left(id: int) -> Array:
	return _room_left.get_or_add(id, [RATE * 2.0, COSTLY_BURST, BYTES_BURST])


## One more packet, whatever is in it. False: this is a flood.
func spend(id: int, bytes: int) -> bool:
	var left := _left(id)
	left[0] -= 1.0
	left[2] -= bytes
	return left[0] >= 0.0 and left[2] >= 0.0


## False: too many of the kind that makes work for everybody. It is passed over.
func may(id: int, msg: Dictionary) -> bool:
	if not COSTLY.has(msg.get("t")):
		return true
	var left := _left(id)
	if left[1] < 1.0:
		return false
	left[1] -= 1.0
	return true


func _refill(dt: float) -> void:
	for left in _room_left.values():
		left[0] = minf(RATE * 2.0, left[0] + RATE * dt)
		left[1] = minf(COSTLY_BURST, left[1] + COSTLY_RATE * dt)
		left[2] = minf(BYTES_BURST, left[2] + BYTES_RATE * dt)


func _flush() -> void:
	for o in lobby.outbox:
		var ws: WebSocketPeer = _peers.get(o.to)
		if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			ws.send_text(NetProtocol.encode(o.msg))
	lobby.outbox.clear()
	for id in lobby.kick:
		var ws: WebSocketPeer = _peers.get(id)
		if ws != null and not _close_at_ms.has(id):
			_close_at_ms[id] = Time.get_ticks_msec() + REFUSE_CLOSE_DELAY_MS
	lobby.kick.clear()
