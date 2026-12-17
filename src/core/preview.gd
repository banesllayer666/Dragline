class_name Preview
extends RefCounted
## A build that is only there to try the next version (tools/build.ps1 -Preview). It keeps its saves in a folder of its own, and
## nothing it does may reach the stable game's: not the career on the server, not the friends' races.

const SETTING := "application/config/preview"


static func on() -> bool:
	return ProjectSettings.get_setting(SETTING, false) == true


## A save as a preview takes it over from the stable game. A stake that is still open there is decided there: here the money is back
## and the car is free.
static func taken_over(text: String) -> String:
	var json := JSON.new()
	if json.parse(text) != OK:
		return text
	var d = json.data
	if not (d is Dictionary) or not (d.get("career") is Dictionary) or not (d.career.get("friend_stake") is Dictionary) or d.career.friend_stake.is_empty():
		return text
	if NetProtocol.is_number(d.career.friend_stake.get("amount")) and NetProtocol.is_number(d.career.get("money")):
		d.career.money += d.career.friend_stake.amount
	d.career.friend_stake = {}
	return JSON.stringify(d, "  ")


## The first start on a computer: begins with a copy of the stable game's career, once. That folder is only read.
static func bring_career(from := OS.get_data_dir().path_join("Godot/app_userdata/Redline Garage"), to := "user://") -> void:
	var once := to.path_join("career_taken_over")
	if FileAccess.file_exists(once):
		return
	FileAccess.open(once, FileAccess.WRITE)
	var file := Session.CAREER_SAVE.get_file()
	if FileAccess.file_exists(from.path_join(file)) and not SafeFile.exists(to.path_join(file)):
		SafeFile.write(to.path_join(file), taken_over(FileAccess.get_file_as_string(from.path_join(file))))
