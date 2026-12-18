extends GutHookScript
## Before the suite: no random mornings, races at any hour and place, no race-night surprises and no breakdowns, as many tests count every dollar and hundredth.
## Their own tests switch them on.


func run() -> void:
	# Never in the player's own folder: tests write, spoil and delete saves.
	if not "redline_garage_tests" in OS.get_user_data_dir():
		printerr("SCRIPT ERROR: tests must run through tools/run_tests.ps1 (this would touch %s)" % OS.get_user_data_dir())
		OS.kill(OS.get_process_id())
		return
	DayEvents.enabled = false
	RaceSurprise.chance = 0.0
	Mishap.enabled = false
	Challenges.enabled = false
	Career.any_hour = true  # the older tests race by day, anywhere
	WorldState.all_open = true
	Career.free_trips = true
	Settings.hints = false
	Lanes.enabled = false
	ClassNights.enabled = false
	Steps.enabled = false
