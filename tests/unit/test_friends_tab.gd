extends GutTest

const GARAGE := "res://src/garage/garage.tscn"
const RACE := "res://src/race/race.tscn"
const SAVE := "user://test_friends_build.json"
const SETTINGS := "user://test_friends_net.json"

var garage: Node
var changed_to: Array[String] = []
var sent: Array[Dictionary] = []


func before_each():
	Session.save_path = SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.event = null
	Net.disconnect_from_server()
	Net.settings_path = SETTINGS
	Net.settings = Net.default_settings()
	sent.clear()
	changed_to.clear()
	Net.transport = func(m): sent.append(m)


func after_each():
	Net.disconnect_from_server()
	Net.transport = Callable()
	Net.settings_path = Net.DEFAULT_SETTINGS_PATH
	Session.save_path = Session.DEFAULT_SAVE
	for f in [SAVE, SETTINGS]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _open() -> Node:
	garage = add_child_autofree(load(GARAGE).instantiate())
	garage.scene_changer = func(path: String): changed_to.append(path)
	garage.select_tab("friends")
	return garage


func _types() -> Array:
	return sent.map(func(m): return m.t)


func _online_with_lobby() -> void:
	Net.receive({"t": "welcome", "id": 3.0})
	Net.receive({"t": "lobby",
		"players": [{"id": 3.0, "name": "Ana", "room": 0.0}, {"id": 4.0, "name": "Bo", "room": 7.0}],
		"rooms": [{"id": 7.0, "host": 4.0, "format": "bracket", "size": 4.0, "members": [4.0], "started": false}]})


func test_friends_tab_exists():
	_open()
	assert_true(garage.TABS.has("friends"))
	assert_eq(garage.tab, "friends")


func test_fields_prefilled_from_settings():
	Net.settings = {"address": "10.1.1.1:7000", "name": "Ana", "key": "k"}
	_open()
	assert_eq(garage.friends_fields(), {"address": "10.1.1.1:7000", "name": "Ana", "key": "k"})


func test_create_room_sends_car_then_room():
	_open()
	garage.create_room("bracket", 4)
	assert_eq(_types(), ["set_car", "create_room"])
	assert_eq(sent[1].format, "bracket")
	assert_eq(sent[1].size, 4)


func test_join_leave_start_send():
	_open()
	garage.join_room(7)
	garage.leave_room()
	garage.start_room()
	assert_eq(_types(), ["set_car", "join_room", "leave_room", "set_car", "start_room"])
	assert_eq(sent[1].room, 7)


func test_lines_show_players_and_rooms():
	_open()
	_online_with_lobby()
	var text := "\n".join(garage.friends_lines())
	assert_true(text.contains("Online as Ana"), text)
	assert_true(text.contains("Bo"), text)
	assert_true(text.contains("Bracket"), text)
	assert_true(text.contains("1/4"), text)
	assert_true(text.contains("Room #7"), text)


func test_join_buttons_for_other_rooms():
	_open()
	_online_with_lobby()
	await wait_process_frames(2)
	assert_true(garage.join_buttons.has(7))
	garage.join_buttons[7].pressed.emit()
	assert_eq(_types(), ["set_car", "set_car", "join_room"])


func test_error_shown():
	_open()
	Net.receive({"t": "error", "msg": "Room is full"})
	assert_true("\n".join(garage.friends_lines()).contains("Room is full"))


func test_race_message_switches_to_race_scene():
	_open()
	Net.receive({"t": "race", "race_id": 1.0, "label": "Heads-up", "seed": 1.0, "lanes": [{}]})
	await wait_process_frames(2)
	assert_eq(changed_to, [RACE] as Array[String])
	assert_null(Session.event)


func test_settings_saved_on_connect():
	_open()
	garage.friends_connect("127.0.0.1:1", "Ana", "k")
	assert_true(FileAccess.file_exists(SETTINGS))
	assert_eq(Net.settings.name, "Ana")
