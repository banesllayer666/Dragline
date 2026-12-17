class_name Fault
extends Resource
## Something wrong with a part: what it does to the car (effects), which garage test finds it
## and what that test reports (clue).

const EFFECT_KEYS: PackedStringArray = ["power_mult", "grip_mult", "efficiency_add", "clutch_lock_mult",
	"boost_mult", "misfire_frac", "cutout", "break_part", "nos_fail", "shift_mult", "one_cylinder"]

@export var id: String = ""
@export var display_name: String = ""
## "mechanical" | "electrical" | "tyres"
@export var category: String = ""
@export var slot: String = ""
## Garage test that finds it: "inspect" | "compression" | "multimeter" | "scan"
@export var test: String = ""
@export var effects: Dictionary = {}
## What the test reports once it's found.
@export var clue: String = ""
## Never comes by itself, only from what the driver does to the car (a piston from knocking, see Knock).
@export var earned: bool = false
