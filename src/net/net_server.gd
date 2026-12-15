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

var lobby: Lobby
var _tcp := TCPServer.new()
var _peers := {}  ## id -> WebSocketPeer
var _opened_ms := {}  ## id -> when the TCP connection came in
var _close_at_ms := {}  ## id -> when to close a refused peer (after its error went out)
var _next_id := 1


func _init(p_lobby: Lobby) -> void:
	lobby = p_lobby
	lobby.threaded = true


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
	while _tcp.is_connection_available():
		var ws := WebSocketPeer.new()
		ws.inbound_buffer_size = INBOUND_BUFFER
		ws.heartbeat_interval = HEARTBEAT_S
		if ws.accept_stream(_tcp.take_connection()) == OK:
			_peers[_next_id] = ws
			_opened_ms[_next_id] = Time.get_ticks_msec()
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
				if not ws.was_string_packet():
					continue
				var msg := NetProtocol.decode(packet.get_string_from_utf8())
				if not msg.is_empty():
					lobby.handle(id, msg)
		elif state == WebSocketPeer.STATE_CONNECTING:
			if Time.get_ticks_msec() - _opened_ms[id] > HANDSHAKE_TIMEOUT_S * 1000.0:
				ws.close()
		elif state == WebSocketPeer.STATE_CLOSED:
			_peers.erase(id)
			_opened_ms.erase(id)
			_close_at_ms.erase(id)
			lobby.peer_left(id)
	lobby.tick(dt)
	_flush()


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
