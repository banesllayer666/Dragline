class_name NetClient
extends RefCounted
## A connection to a friends server. Call poll() every frame; it returns the messages received.

const INBOUND_BUFFER := 1 << 18

var closed := false
var _ws := WebSocketPeer.new()


func connect_to(url: String) -> Error:
	_ws.inbound_buffer_size = INBOUND_BUFFER
	var err := _ws.connect_to_url(url)
	closed = err != OK
	return err


func is_open() -> bool:
	return _ws.get_ready_state() == WebSocketPeer.STATE_OPEN


func poll() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if closed:
		return out
	_ws.poll()
	# Read whatever arrived, also while closing: an "error" comes just before the server closes.
	while _ws.get_available_packet_count() > 0:
		var packet := _ws.get_packet()
		if _ws.was_string_packet():
			var msg := NetProtocol.decode(packet.get_string_from_utf8())
			if not msg.is_empty():
				out.append(msg)
	if _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		closed = true
	return out


func send(msg: Dictionary) -> void:
	send_text(NetProtocol.encode(msg))


func send_text(text: String) -> void:
	if is_open():
		_ws.send_text(text)


func close() -> void:
	_ws.close()
