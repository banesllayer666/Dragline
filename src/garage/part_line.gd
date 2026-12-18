class_name PartLine
extends RefCounted
## The lines (brands) every catalogue part is made in. A line changes what a part costs, how well it
## performs and how long it lasts; "standard" is the part exactly as the catalogue describes it.

const STANDARD := "standard"
const ORDER: PackedStringArray = ["rusk", "standard", "endura", "apex", "kessler"]
## price: × the part's price. perf: added performance. wear / fault: × wear per run / fault chance.
const LINES := {
	"rusk": {"name": "Rusk", "price": 0.65, "perf": -0.02, "wear": 1.5, "fault": 1.5, "blurb": "cheap, slower, wears fast"},
	"standard": {"name": "Standard", "price": 1.0, "perf": 0.0, "wear": 1.0, "fault": 1.0, "blurb": "as listed"},
	"endura": {"name": "Endura", "price": 1.35, "perf": 0.0, "wear": 0.6, "fault": 0.5, "blurb": "reliable"},
	"apex": {"name": "Apex", "price": 1.5, "perf": 0.02, "wear": 1.25, "fault": 1.25, "blurb": "faster, wears faster"},
	"kessler": {"name": "Kessler Pro", "price": 2.2, "perf": 0.02, "wear": 0.6, "fault": 0.5, "blurb": "faster and reliable"},
}


## Made by one maker only: a brand would change nothing there. Parts bought before keep their names.
const ONE_MAKER: PackedStringArray = ["body", "exhaust", "cooling", "driveshaft", "wheels", "electronics"]


## The line a part of that slot can be bought in: the one asked for, or standard where there is only one maker.
static func for_slot(slot: String, id) -> String:
	return STANDARD if ONE_MAKER.has(slot) or not valid(id) else id


static func valid(id) -> bool:
	return id is String and LINES.has(id)


## Unknown lines (old saves, other versions) are standard.
static func get_line(id) -> Dictionary:
	return LINES[id] if valid(id) else LINES[STANDARD]


## `base` money in this line, to the nearest $5 (at least $5 unless it is free).
static func scale_price(base: int, id) -> int:
	return maxi(5, roundi(base * float(get_line(id).price) / 5.0) * 5) if base > 0 else 0


static func price(part: Part, id) -> int:
	return scale_price(part.price, id)


## "Apex Race grind"; standard parts keep their plain name.
static func part_name(part: Part, id) -> String:
	return part.display_name if not valid(id) or id == STANDARD else "%s %s" % [LINES[id].name, part.display_name]
