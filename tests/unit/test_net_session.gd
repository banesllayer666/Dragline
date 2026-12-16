extends GutTest

const SETTINGS := "user://test_net.json"

var sent: Array[Dictionary] = []


func before_each():
	Net.disconnect_from_server()
	sent.clear()
	Net.transport = func(m): sent.append(m)
	Net.settings_path = SETTINGS


func after_each():
	Net.disconnect_from_server()
	Net.transport = Callable()
	Net.settings_path = Net.DEFAULT_SETTINGS_PATH
	if FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(SETTINGS)


func _lobby_msg() -> Dictionary:
	return {"t": "lobby", "players": [{"id": 3.0, "name": "Ana", "room": 1.0}, {"id": 4.0, "name": "Bo", "room": 0.0}],
		"rooms": [{"id": 1.0, "host": 3.0, "format": "wide", "size": 4.0, "members": [3.0], "started": false}]}


func test_welcome_sets_id_and_sends_car():
	Net.receive({"t": "welcome", "id": 3.0})
	assert_eq(Net.my_id, 3)
	assert_eq(Net.state, Net.State.ONLINE)
	assert_eq(sent.size(), 1)
	assert_eq(sent[0].t, "set_car")
	assert_not_null(NetProtocol.spec_from_dict(sent[0].car))


func test_lobby_updates_lists_and_my_room():
	Net.receive({"t": "welcome", "id": 3.0})
	Net.receive(_lobby_msg())
	assert_eq(Net.players.size(), 2)
	assert_eq(Net.rooms.size(), 1)
	assert_eq(int(Net.my_room().id), 1)
	Net.receive({"t": "welcome", "id": 4.0})
	assert_true(Net.my_room().is_empty())


func test_race_messages_queued():
	Net.receive({"t": "race", "race_id": 1.0, "lanes": [{}]})
	Net.receive({"t": "tree", "race_id": 1.0, "delay_s": 0.7, "out": []})
	Net.receive({"t": "lobby", "players": [], "rooms": []})
	assert_eq(Net.pending_race.race_id, 1.0)
	var q := Net.take_race_messages()
	assert_eq(q.size(), 2)
	assert_eq(q[1].t, "tree")
	assert_eq(Net.take_race_messages().size(), 0)


func test_error_kept():
	Net.receive({"t": "error", "msg": "Room is full"})
	assert_eq(Net.last_error, "Room is full")


func test_settings_roundtrip_and_bad_file():
	Net.settings = {"address": "10.0.0.5:7000", "name": "Ana", "key": "k"}
	Net.save_settings()
	Net.settings = {}
	Net.load_settings()
	assert_eq(Net.settings.address, "10.0.0.5:7000")
	assert_eq(Net.settings.name, "Ana")
	var f := FileAccess.open(SETTINGS, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	Net.load_settings()
	assert_eq(Net.settings.address, "127.0.0.1:%d" % NetProtocol.DEFAULT_PORT)


func test_url_from_address():
	assert_eq(Net.url_for("1.2.3.4"), "ws://1.2.3.4:7777")
	assert_eq(Net.url_for(" baneserver:8000 "), "ws://baneserver:8000")
	assert_eq(Net.url_for("ws://x:1"), "ws://x:1")


func test_host_and_connect_locally():
	Net.transport = Callable()
	var port := 46000 + randi() % 900
	assert_eq(Net.host(port, "Ana", "k"), OK)
	assert_true(Net.is_hosting())
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 3000 and not (Net.state == Net.State.ONLINE and Net.players.size() == 1):
		Net.poll(0.01)
		OS.delay_msec(2)
	assert_eq(Net.state, Net.State.ONLINE)
	assert_eq(Net.players.size(), 1)
	assert_eq(Net.players[0].name, "Ana")
	Net.disconnect_from_server()
	assert_eq(Net.state, Net.State.OFFLINE)
	assert_false(Net.is_hosting())


func test_wrong_key_reports_error_and_goes_offline():
	Net.transport = Callable()
	var port := 46000 + randi() % 900
	assert_eq(Net.host(port, "Ana", "right"), OK)
	Net.connect_client("127.0.0.1:%d" % port, "Bo", "wrong")
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 3000 and Net.state != Net.State.OFFLINE:
		Net.poll(0.01)
		OS.delay_msec(2)
	assert_eq(Net.state, Net.State.OFFLINE)
	assert_eq(Net.last_error, "Wrong group key")
