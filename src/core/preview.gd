class_name Preview
extends RefCounted
## A build that is only there to try the next version (tools/build.ps1 -Preview). It keeps its saves in a folder of its own, and
## nothing it does may reach the stable game's: not the career on the server, not the friends' races.

const SETTING := "application/config/preview"


static func on() -> bool:
	return ProjectSettings.get_setting(SETTING, false) == true
