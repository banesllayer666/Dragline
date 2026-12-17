class_name Web
extends RefCounted
## The game in a browser: what is different there. The page that shows it is web/shell.html; who plays and where their
## career is kept is web/player.js, which this talks to.

## Where the page's own server passes races on to the friends server.
const FRIENDS_PATH := "/redline/net"

static var _player := {}


static func on() -> bool:
	return OS.has_feature("web")


## The friends server behind the page the game runs on. ("https:", "my.server:8443") -> "wss://my.server:8443/redline/net"
static func friends_url(protocol: String, host: String) -> String:
	return ("wss://" if protocol == "https:" else "ws://") + host + FRIENDS_PATH if host != "" else ""


static func friends_address() -> String:
	if not on():
		return ""
	return friends_url(str(JavaScriptBridge.eval("window.location.protocol", true)), str(JavaScriptBridge.eval("window.location.host", true)))


## Who plays: {"name", "code", "token"}, or {} (no browser, or somebody without a name).
static func player() -> Dictionary:
	return _player


static func read_player(d) -> Dictionary:
	return d if d is Dictionary and ["name", "code", "token"].all(func(k): return d.get(k) is String) else {}


## Before the first screen: puts the career the page chose where the game looks for it.
static func start() -> void:
	var d = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify(window.redline || {})", true)))
	if not (d is Dictionary):
		return
	_player = read_player(d.get("player"))
	settle_career(str(d.get("take", "keep")), d.get("save"))
	if d.get("push") == true and SafeFile.exists(Session.CAREER_SAVE):
		career_saved(FileAccess.get_file_as_string(Session.CAREER_SAVE))


## "cloud": the server's career replaces the one here; "fresh": the one here is somebody else's. Either way it is set aside.
static func settle_career(take: String, save, path := Session.CAREER_SAVE) -> void:
	if not take in ["cloud", "fresh"]:
		return
	var json := JSON.new()
	if take == "cloud" and not (save is String and json.parse(save) == OK and json.data is Dictionary):
		return
	if SafeFile.exists(path):
		DirAccess.copy_absolute(path, path + ".before")
		DirAccess.remove_absolute(path)
	if take == "cloud":
		SafeFile.write(path, Preview.taken_over(save) if Preview.on() else save)


## A career was saved here: the page sends it on.
static func career_saved(text: String) -> void:
	if on() and not _player.is_empty() and not Preview.on():
		var page = JavaScriptBridge.get_interface("redline")
		if page != null:
			page.saved(text)


## Back to the page's first question, for another player.
static func change_player() -> void:
	if on():
		JavaScriptBridge.eval("window.redline ? window.redline.change() : location.reload()", true)
