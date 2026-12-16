class_name Settings
extends RefCounted
## The player's own settings, apart from the saves: controls and screen shake.

const PATH := "user://settings.json"

## Camera kicks in races.
static var shake := true
## No flicker, speed streaks or confetti.
static var calm := false
## Races are seen from the driver's seat (the V key changes it).
static var driver_view := false
## Fill the monitor, or a window sized to it (ScreenFit).
static var fullscreen := true


static func save(path := PATH) -> Error:
	return SafeFile.write(path, JSON.stringify({"keys": KeyBinds.to_dict(), "shake": shake, "calm": calm, "fullscreen": fullscreen, "driver_view": driver_view}, "  "))


## Missing or damaged = defaults.
static func load_from(path := PATH) -> void:
	shake = true
	calm = false
	fullscreen = true
	if not SafeFile.exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary):
		return
	shake = json.data.shake if json.data.get("shake") is bool else true
	calm = json.data.get("calm") is bool and json.data.calm
	fullscreen = json.data.fullscreen if json.data.get("fullscreen") is bool else true
	driver_view = json.data.get("driver_view") is bool and json.data.driver_view
	KeyBinds.from_dict(json.data.get("keys"))
