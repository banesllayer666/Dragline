extends GutTest
## Command-line modes of the built game: the self-test and the dedicated friends server.


func test_the_self_test_finds_all_content():
	assert_eq(Boot.self_test(), [] as Array[String])


func test_the_self_test_notices_missing_content():
	ArtLibrary.override_dir = "user://nothing_here"
	ArtLibrary.clear_cache()
	assert_false(Boot.self_test().is_empty())
	ArtLibrary.override_dir = ""
	ArtLibrary.clear_cache()


func test_server_options():
	assert_eq(Boot.server_options(["--server", "--key", "k", "--port", "7001"], ""), {"key": "k", "port": 7001})
	assert_eq(Boot.server_options(["--server"], "from-env"), {"key": "from-env", "port": NetProtocol.DEFAULT_PORT})
	assert_true(Boot.server_options(["--server"], "").has("error"))
	assert_true(Boot.server_options(["--server", "--key", "k", "--port", "99999999"], "").has("error"))
	assert_true(Boot.server_options(["--server", "--key"], "").has("error"))


func test_a_dedicated_server_takes_players():
	assert_eq(Net.run_dedicated("k", 17843), OK)
	var cl := NetClient.new()
	assert_eq(cl.connect_to("ws://127.0.0.1:17843"), OK)
	var got := []
	var sent := false
	for i in 300:
		await wait_process_frames(1)
		if cl.is_open() and not sent:
			cl.send({"t": "hello", "name": "Ana", "key": "k", "version": NetProtocol.VERSION})
			sent = true
		got.append_array(cl.poll())
		if not got.is_empty():
			break
	assert_true(got.any(func(m): return m.t == "welcome"), str(got))
	cl.close()
	Net.disconnect_from_server()


func test_title_shows_the_version():
	var t: Node = add_child_autofree(load("res://src/menu/title.tscn").instantiate())
	var texts: Array = t.find_children("*", "Label", true, false).map(func(l): return l.text)
	assert_true(texts.any(func(x): return x.contains(ProjectSettings.get_setting("application/config/version"))), str(texts))


func test_a_browser_finds_the_friends_server_behind_its_page():
	assert_eq(Web.friends_url("https:", "my.server"), "wss://my.server/redline/net")
	assert_eq(Web.friends_url("http:", "192.168.1.10:8080"), "ws://192.168.1.10:8080/redline/net")
	assert_eq(Net.url_for("wss://my.server/redline/net"), "wss://my.server/redline/net")
	assert_false(Web.on(), "not in a test")


func test_a_browser_puts_the_right_career_in_place():
	var path := "user://web_career.json"
	SafeFile.write(path, "{\"a\": 1}")
	Web.settle_career("keep", "{\"b\": 2}", path)
	assert_eq(FileAccess.get_file_as_string(path), "{\"a\": 1}")
	Web.settle_career("cloud", "not a career", path)
	assert_eq(FileAccess.get_file_as_string(path), "{\"a\": 1}", "a broken answer changes nothing")
	Web.settle_career("cloud", "{\"b\": 2}", path)
	assert_eq(FileAccess.get_file_as_string(path), "{\"b\": 2}")
	assert_eq(FileAccess.get_file_as_string(path + ".before"), "{\"a\": 1}", "the old one is set aside")
	Web.settle_career("fresh", null, path)
	assert_false(SafeFile.exists(path))
	DirAccess.remove_absolute(path + ".before")
	assert_eq(Web.read_player({"name": "Ana", "code": "x", "token": "y"}).name, "Ana")
	assert_eq(Web.read_player({"name": "Ana"}), {})
	assert_eq(Web.read_player(null), {})
