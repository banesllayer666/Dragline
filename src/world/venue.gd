class_name Venue
extends Resource
## A place to race: a legal (prepped, never raided) strip or an illegal street spot.

@export var id: String = ""
@export var display_name: String = ""
@export var region: String = ""
@export var legal: bool = true
## 1/8 (201.168 m), 1/4 (402.336 m) or 1/2 mile (804.672 m).
@export var finish_m: float = 402.336
@export var order: int = 0
## Underground: always dry, always the same cool air.
@export var roofed: bool = false
## Somebody drops a flag: there is no starting tree.
@export var flag_start: bool = false


## "1/4 mile"
func distance_text() -> String:
	return "%s mile" % ("1/8" if finish_m < Timeslip.QUARTER_M else ("1/4" if finish_m < Timeslip.HALF_M else "1/2"))
