class_name CarModel
extends Resource
## A buyable car: its factory spec, engine family and the parts it leaves the factory with.

@export var id: String = ""
@export var display_name: String = ""
## Kind of car, for lists: "Classic", "Muscle", "Hot hatch", "Sports", "Modern", "Truck", "Track", "Supercar", "Hypercar".
@export var category: String = ""
## What a new-looking one is worth (the base of every car price).
@export var price: int = 0
## In no shop and no list: it has to be won (Under).
@export var secret: bool = false
## "vortek_v8", "kanzai_i6", "euro_six" or "exotic_v12": engine parts fit one family.
@export var engine_family: String = ""
## Rear suspension: "live_axle" (classics, muscle, trucks) or "independent".
@export var chassis: String = "live_axle"
@export var base_spec: CarSpec
## How long it lasts: 1 is average, 2 wears half as fast and breaks half as often.
@export var durability: float = 1.0
## Grip of its wheels with any tyre, against the average car's (wide ones more than 1).
@export var tyre_width: float = 1.0
## How much higher (or lower) than the usual 7,000 its factory engine revs.
@export var rev_add: float = 0.0
## Where this engine makes its best power, away from the usual mixture and ignition: found on the dyno.
@export var afr_bias: float = 0.0
@export var adv_bias: float = 0.0
## slot -> part id. Optional slots (power_adder, nos, wheelie_bars) may be absent.
@export var stock_parts: Dictionary = {}
@export var stock_tune: Tune

const FAMILY_NAMES := {"vortek_v8": "Vortek engine", "kanzai_i6": "Kanzai engine", "euro_six": "European engine", "exotic_v12": "exotic engine", "electric": "electric motor"}
const DRIVES := ["Rear-wheel drive", "Front-wheel drive", "All-wheel drive"]
## What an electric car hasn't got.
const NOT_ELECTRIC: PackedStringArray = ["gearbox", "fuel_system", "ignition", "power_adder", "nos", "exhaust", "cooling", "electronics"]


func is_electric() -> bool:
	return engine_family == "electric"


static func family_name(id: String) -> String:
	return FAMILY_NAMES.get(id, id)
