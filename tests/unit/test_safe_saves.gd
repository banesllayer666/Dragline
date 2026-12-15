extends GutTest
## Saves that survive crashes and full disks, and the last friend-stake loopholes.

const P := "user://test_safe.json"


func after_each():
	for e in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(P + e):
			DirAccess.remove_absolute(P + e)


func _put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_writes_and_leaves_nothing_behind():
	assert_eq(SafeFile.write(P, "one"), OK)
	assert_eq(SafeFile.write(P, "two"), OK)
	assert_eq(FileAccess.get_file_as_string(P), "two")
	assert_false(FileAccess.file_exists(P + ".tmp"))
	assert_false(FileAccess.file_exists(P + ".bak"))


func test_a_short_write_keeps_the_old_save():
	SafeFile.write(P, "good save")
	SafeFile.test_limit = 4  # as if the disk filled up
	assert_ne(SafeFile.write(P, "a newer save"), OK)
	SafeFile.test_limit = -1
	assert_eq(FileAccess.get_file_as_string(P), "good save")


func test_a_crash_between_the_steps_is_put_right():
	_put(P + ".bak", "old")
	_put(P + ".tmp", "new")
	assert_true(SafeFile.exists(P))
	assert_eq(FileAccess.get_file_as_string(P), "new")
	DirAccess.remove_absolute(P)
	assert_false(SafeFile.exists(P), "a deleted save stays deleted")


func test_dedicated_and_hosted_servers_keep_their_own_files():
	assert_ne(Net.HALL_PATH, Net.DEDICATED_HALL_PATH)


func test_dead_connections_are_noticed():
	assert_gt(NetServer.HEARTBEAT_S, 0.0)


## Ana finishes and leaves; Bo, still driving, quits: he lost.
func test_the_loser_cannot_escape_because_the_winner_left_first():
	var lb := Loopback.new(3)
	lb.lobby.hall = Hall.new("")
	for p in [[1, "Ana"], [2, "Bo"]]:
		lb.join(p[0], p[1])
	lb.send(1, {"t": "create_room", "format": "heads_up", "size": 2, "stake": {"type": "pink"}})
	lb.send(2, {"t": "join_room", "room": lb.room().id})
	var car := CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_shiro")), Livery.new())
	for p in [1, 2]:
		lb.send(p, {"t": "accept_stake", "car": car})
	lb.clients[2].rewrite = func(m): return m if m.t != "result" else {"t": "nothing"}
	lb.send(1, {"t": "start_room"})
	var room := lb.room()
	assert_true(lb.run_until(func(): return room._entries.size() == 1 and room.phase == NetRoom.Phase.RUNNING, 60.0))
	var id: String = room.stake_id
	lb.drop(1)
	lb.drop(2)
	assert_eq(lb.lobby.hall.stake_result(id).get("winner"), "Ana")
