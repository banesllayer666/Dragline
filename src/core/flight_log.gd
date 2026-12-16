class_name FlightLog
extends RefCounted
## A crash leaves no message in a release build, so the game writes down what the player does as it happens. The file
## goes when the game closes normally; if it is still there at the next start, the last session crashed and it becomes
## a report the player can send.

const LIVE := "user://session_log.txt"
const REPORT := "user://crash_report.txt"
const KEEP := 40

static var on := false
static var _lines: Array[String] = []
static var _path := LIVE


## Starts a session. Returns true when the one before it crashed (its report is at `report`).
static func start(path := LIVE, report := REPORT, engine_log := "") -> bool:
	_path = path
	_lines.clear()
	var crashed := FileAccess.file_exists(path)
	if crashed:
		var text := FileAccess.get_file_as_string(path)
		var tail := ""
		if engine_log != "" and FileAccess.file_exists(engine_log):
			tail = "\n--- end of the engine log ---\n" + FileAccess.get_file_as_string(engine_log).right(4000)
			var home := OS.get_environment("USERPROFILE").replace("\\", "/")
			if home != "":
				tail = tail.replace(home, "~").replace(home.replace("/", "\\"), "~")  # the player's name isn't our business
		var f := FileAccess.open(report, FileAccess.WRITE)
		if f != null:
			f.store_string(text + tail)
	on = true
	_lines.append("Redline Garage %s, %s, %s, %s (%s)" % [ProjectSettings.get_setting("application/config/version"), OS.get_name(),
		Time.get_datetime_string_from_system(), RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name()])
	_write()
	return crashed


## What the player just did. Nothing when no session is being recorded (tests, servers).
static func mark(what: String) -> void:
	if not on:
		return
	_lines.append("%.1f s  %s" % [Time.get_ticks_msec() / 1000.0, what])
	if _lines.size() > KEEP:
		_lines.remove_at(1)  # the first line says which game and computer
	_write()


## The game is closing as it should.
static func stop() -> void:
	if on:
		on = false
		DirAccess.remove_absolute(_path)


static func _write() -> void:
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_lines))


## The log of the session before this one: the newest rotated file (Godot renames it at the start).
static func previous_engine_log(dir := "user://logs") -> String:
	var best := ""
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		if f.begins_with("godot2") and f > best:
			best = f
	return dir.path_join(best) if best != "" else ""
