extends GutHookScript
## Before the suite: no random mornings and no race-night surprises, as many tests count every dollar and hundredth.
## Their own tests switch them on.


func run() -> void:
	DayEvents.enabled = false
	RaceSurprise.chance = 0.0
	Challenges.enabled = false
