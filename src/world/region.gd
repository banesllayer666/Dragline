class_name Region
extends Resource
## A region of the world: its weather profile, venues and (via AiProfile.region) its drivers.

@export var id: String = ""
@export var number: int = 1
@export var display_name: String = ""
@export var feel: String = ""
@export var air_min_c: float = 10.0
@export var air_max_c: float = 30.0
@export var humidity_min: float = 30.0
@export var humidity_max: float = 80.0
@export var altitude_m: float = 0.0
@export var rain_chance: float = 0.15
## Not on any map: found, not travelled to.
@export var hidden: bool = false
