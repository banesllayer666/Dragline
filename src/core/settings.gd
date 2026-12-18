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
## Loudness, 0..10: everything, and the engines, effects and surroundings within it.
static var volume := 7
static var volume_engines := 8
static var volume_effects := 8
static var volume_ambience := 6
## "en", "pt_PT", or "" for the computer's own.
static var language := ""
## Short hints the first time you come somewhere, and those already shown.
static var hints := true
static var hints_seen: Array[String] = []
## A new career has everything from day 1 instead of step by step (Steps).
static var show_all := false
## What can go wrong on a run (Mishap): 0 = nothing, 1 = rare, 2 = realistic. Hardcore careers are always realistic.
static var breakdowns := 2

## The transbrake: hold it down (false), or one press to hold and one to let go.
static var brake_once := false
## Rivals are a little later off the line for a player who is slow at the lights or losing (RivalMemory). Never on Hardcore.
static var rival_help := true

const VOLUMES: PackedStringArray = ["volume", "volume_engines", "volume_effects", "volume_ambience"]


static func save(path := PATH) -> Error:
	return SafeFile.write(path, JSON.stringify({"keys": KeyBinds.to_dict(), "shake": shake, "calm": calm, "fullscreen": fullscreen, "driver_view": driver_view,
		"volume": volume, "volume_engines": volume_engines, "volume_effects": volume_effects, "volume_ambience": volume_ambience, "language": language,
		"hints": hints, "hints_seen": hints_seen, "show_all": show_all, "breakdowns": breakdowns, "brake_once": brake_once, "rival_help": rival_help}, "  "))


## Missing or damaged = defaults.
static func load_from(path := PATH) -> void:
	shake = true
	calm = false
	fullscreen = true
	brake_once = false
	rival_help = true
	if not SafeFile.exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary):
		return
	shake = json.data.shake if json.data.get("shake") is bool else true
	calm = json.data.get("calm") is bool and json.data.calm
	fullscreen = json.data.fullscreen if json.data.get("fullscreen") is bool else true
	driver_view = json.data.get("driver_view") is bool and json.data.driver_view
	for v in VOLUMES:
		var n = json.data.get(v)
		if n is float or n is int:
			_set_volume(v, int(n))
	language = json.data.language if json.data.get("language") in ["en", "pt_PT"] else ""
	hints = not (json.data.get("hints") is bool) or json.data.hints
	show_all = json.data.get("show_all") is bool and json.data.show_all
	var b = json.data.get("breakdowns")
	breakdowns = clampi(int(b), 0, 2) if b is float or b is int else 2
	brake_once = json.data.get("brake_once") is bool and json.data.brake_once
	rival_help = not (json.data.get("rival_help") is bool) or json.data.rival_help
	hints_seen.clear()
	if json.data.get("hints_seen") is Array:
		for h in json.data.hints_seen:
			if h is String and hints_seen.size() < 100:
				hints_seen.append(h)
	KeyBinds.from_dict(json.data.get("keys"))


static func _set_volume(id: String, to: int) -> void:
	to = clampi(to, 0, 10)
	match id:
		"volume":
			volume = to
		"volume_engines":
			volume_engines = to
		"volume_effects":
			volume_effects = to
		"volume_ambience":
			volume_ambience = to


## A volume by its name.
static func get_volume(id: String) -> int:
	return {"volume": volume, "volume_engines": volume_engines, "volume_effects": volume_effects, "volume_ambience": volume_ambience}.get(id, 0)
