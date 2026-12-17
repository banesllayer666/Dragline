extends GutHookScript
## Before the suite: no random mornings, races at any hour and place, and no race-night surprises, as many tests count every dollar and hundredth.
## Their own tests switch them on.


func run() -> void:
	DayEvents.enabled = false
	RaceSurprise.chance = 0.0
	Challenges.enabled = false
	Career.any_hour = true  # the older tests race by day, anywhere
	WorldState.all_open = true
	Career.free_trips = true
	Settings.hints = false
