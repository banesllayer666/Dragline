class_name CarModel
extends Resource
## A buyable car: its factory spec, engine family and the parts it leaves the factory with.

@export var id: String = ""
@export var display_name: String = ""
## Kind of car, for lists: "Classic", "Muscle", "Hot hatch", "Sports", "Modern", "Truck", "Track", "Supercar", "Hypercar".
@export var category: String = ""
## What a new-looking one is worth (the base of every car price).
@export var price: int = 0
## "vortek_v8", "kanzai_i6", "euro_six" or "exotic_v12": engine parts fit one family.
@export var engine_family: String = ""
## Rear suspension: "live_axle" (classics, muscle, trucks) or "independent".
@export var chassis: String = "live_axle"
@export var base_spec: CarSpec
## slot -> part id. Optional slots (power_adder, nos, wheelie_bars) may be absent.
@export var stock_parts: Dictionary = {}
@export var stock_tune: Tune

const FAMILY_NAMES := {"vortek_v8": "Vortek V8", "kanzai_i6": "Kanzai straight-six", "euro_six": "European six", "exotic_v12": "exotic V12"}


static func family_name(id: String) -> String:
	return FAMILY_NAMES.get(id, id)
