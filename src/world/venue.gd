class_name Venue
extends Resource
## A place to race: a legal (prepped, never raided) strip or an illegal street spot.

@export var id: String = ""
@export var display_name: String = ""
@export var region: String = ""
@export var legal: bool = true
## 1/8 (201.168 m) or 1/4 mile (402.336 m).
@export var finish_m: float = 402.336
@export var order: int = 0
