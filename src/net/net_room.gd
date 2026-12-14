class_name NetRoom
extends RefCounted
## One room on the friends server: its members and, once started, its event (heads-up, bracket
## or 8-wide), run one race at a time.

var lobby: Lobby
var id := 0
var host := 0
var format := "wide"
var size := 2
var members: Array[int] = []
var started := false


func _init(p_lobby: Lobby, p_id: int, p_host: int, p_format: String, p_size: int) -> void:
	lobby = p_lobby
	id = p_id
	host = p_host
	format = p_format
	size = p_size
	members.append(p_host)


func remove_member(peer: int) -> void:
	members.erase(peer)
	if host == peer and not members.is_empty():
		host = members[0]


func start() -> void:
	started = true


func handle(_peer: int, _msg: Dictionary) -> void:
	pass


func tick(_dt: float) -> void:
	pass
