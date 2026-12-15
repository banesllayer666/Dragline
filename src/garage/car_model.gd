class_name CarModel
extends Resource
## A buyable car: its factory spec, engine family and the parts it leaves the factory with.

@export var id: String = ""
@export var display_name: String = ""
## Kind of car, for lists: "Classic", "Muscle", "Hot hatch", "Sports", "Modern", "Truck", "Track", "Supercar", "Hypercar".
@export var category: String = ""
## What a new-looking one is worth (the base of every car price).
@export var price: int = 0
@export var engine_family: String = ""
@export var base_spec: CarSpec
## slot -> part id. Optional slots (power_adder, nos, wheelie_bars) may be absent.
@export var stock_parts: Dictionary = {}
@export var stock_tune: Tune
