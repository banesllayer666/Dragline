extends GutTest
## A preview of the next version (tools/build.ps1 -Preview): told apart from the stable game everywhere, and it starts from a copy.

const FROM := "user://stable_game"
const TO := "user://preview_game"


func before_each():
	for d in [FROM, TO]:
		DirAccess.make_dir_recursive_absolute(d)
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(f))


func after_each():
	ProjectSettings.set_setting(Preview.SETTING, null)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_the_game_is_no_preview():
	assert_false(Preview.on(), "project.godot was left as it should be")
	assert_eq(NetProtocol.version(), NetProtocol.VERSION)


func test_a_preview_and_a_stable_server_refuse_each_other():
	for here in [false, true]:
		ProjectSettings.set_setting(Preview.SETTING, here)
		var lobby := Lobby.new("k")
		lobby.handle(1, {"t": "hello", "name": "Ana", "key": "k", "version": NetProtocol.version(not here)})
		assert_true(lobby.players.is_empty())
		lobby.handle(2, {"t": "hello", "name": "Bo", "key": "k", "version": NetProtocol.version(here)})
		assert_true(lobby.players.has(2))


func test_the_title_says_so():
	ProjectSettings.set_setting(Preview.SETTING, true)
	var t: Control = add_child_autofree(load("res://src/menu/title.tscn").instantiate())
	assert_true(t.find_children("*", "Label", true, false).any(func(l): return l.text.begins_with("Preview of version ")))


func test_the_career_is_copied_once_and_the_stable_one_only_read():
	var text := JSON.stringify({"version": 4, "career": {"money": 100, "friend_stake": {}}})
	_write(FROM.path_join("career.json"), text)
	Preview.bring_career(FROM, TO)
	assert_eq(FileAccess.get_file_as_string(TO.path_join("career.json")), text)
	_write(TO.path_join("career.json"), "{\"tried\": 1}")
	_write(FROM.path_join("career.json"), text + " ")
	Preview.bring_career(FROM, TO)
	assert_eq(FileAccess.get_file_as_string(TO.path_join("career.json")), "{\"tried\": 1}")
	assert_eq(FileAccess.get_file_as_string(FROM.path_join("career.json")), text + " ")
	assert_eq(Array(DirAccess.get_files_at(FROM)), ["career.json"])


func test_nobody_played_here_before():
	Preview.bring_career(FROM, TO)
	assert_false(FileAccess.file_exists(TO.path_join("career.json")))


func test_an_open_stake_stays_with_the_stable_game():
	Session.start_career("normal", 3)
	Session.career.money = 5000
	assert_eq(Session.begin_friend_stake({"id": "s1", "type": "bet", "amount": 500, "you": "Ana", "against": "Bo"}, Session.stake_ticket({"type": "bet", "amount": 500, "odds": 1.0})), "")
	var was := FileAccess.get_file_as_string(Session.CAREER_SAVE)
	var text := Preview.taken_over(was)
	assert_ne(text, was)
	_write(Session.CAREER_SAVE, text)
	assert_true(Session.load_career())
	assert_true(Session.career.friend_stake.is_empty())
	assert_eq(Session.career.money, 5000)
	assert_eq(Preview.taken_over("no save"), "no save")
	DirAccess.remove_absolute(Session.CAREER_SAVE)
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
