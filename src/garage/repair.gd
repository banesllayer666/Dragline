class_name Repair
extends RefCounted
## Repairing a worn part instead of buying it again: what it costs and how long it takes.
## The price grows with the wear (a little wear is cheap, a worn-out part dear) and with what the part is worth, so an engine
## costs more to put right than a shock absorber. It is always well under the price of a new one, and it takes workshop
## hours that grow with the wear and the work in the part: a worn-out car takes days, not an afternoon.
## Static, so anything with a part and its wear can use it (the car on the lift, a part on the shelf, a junkyard find).

## What a factory part costs next to the others (× Career.stock_part_cost): a new block is dearer than new shocks.
## The twelve factory slots of a car average 1.0, so a car's worth of factory parts costs what it always did.
const SLOT_WEIGHT := {"short_block": 2.4, "heads": 1.5, "gearbox": 1.4, "cams": 1.0, "clutch": 0.9, "differential": 0.9, "tyres": 1.0,
	"fuel_system": 0.7, "intake": 0.6, "ignition": 0.5, "suspension_front": 0.55, "suspension_rear": 0.55,
	"power_adder": 1.6, "frame": 1.5, "body": 1.2, "nos": 0.8, "wheels": 0.8, "electronics": 0.8, "driveshaft": 0.7,
	"exhaust": 0.6, "cooling": 0.6, "wheelie_bars": 0.6}
## Hours of work in a part that lists none (factory parts): taking it out, doing it and putting it back, with the tools.
const SLOT_HOURS := {"short_block": 8.0, "heads": 5.0, "gearbox": 5.0, "cams": 4.0, "clutch": 3.0, "differential": 3.0, "tyres": 0.5,
	"fuel_system": 2.0, "intake": 1.5, "ignition": 1.0, "suspension_front": 2.0, "suspension_rear": 2.5,
	"power_adder": 5.0, "frame": 8.0, "body": 4.0, "nos": 2.0, "wheels": 0.5, "electronics": 2.0, "driveshaft": 1.5,
	"exhaust": 1.5, "cooling": 2.0, "wheelie_bars": 1.5}
## Price as a share of a new part (Career.renew_cost), by wear w (0..1): SHARE_BASE + SHARE_LINEAR·w + SHARE_SQUARE·w².
## 10 % worn: 5 %; half worn: 22 %; 90 %: 51 %; worn out: 60 % of new.
const SHARE_BASE := 0.03
const SHARE_LINEAR := 0.17
const SHARE_SQUARE := 0.40
## Hours as a share of the part's hours: HOURS_BASE + (1 - HOURS_BASE)·w. Opening it up takes time however little is wrong.
const HOURS_BASE := 0.2
## A repaired part keeps this share of its wear: it is never quite new.
const LEFT := 0.1
## A repair never costs more than this share of a new one (it only gets near when a dealer would pay a lot for the difference).
const CAP := 0.95
## Below this much wear there is nothing to repair.
const MIN_WEAR := 5.0
## "Repair all" takes the parts over this much wear (not the ones just repaired, which keep up to 10 %).
const ALL_FROM := 10.0
## Tyres are only ever bought new.
const NOT_REPAIRED: PackedStringArray = ["tyres"]


static func weight(slot: String) -> float:
	return float(SLOT_WEIGHT.get(slot, 1.0))


## Hours of work in the part with its tool: as listed, or by its slot for a factory part.
static func labour_hours(p: Part) -> float:
	return p.install_hours if p.install_hours > 0.0 else float(SLOT_HOURS.get(p.slot, 0.5))


static func can_repair(p: Part) -> bool:
	return p != null and not NOT_REPAIRED.has(p.slot)


## Worth repairing at this wear.
static func worn(p: Part, wear: float) -> bool:
	return can_repair(p) and wear >= MIN_WEAR


## What a new one costs (what "replace" charges), the measure a repair is priced against.
## `m`: the car it goes on (factory parts cost by the car); null for a part on its own.
static func new_price(p: Part, line, m: CarModel = null) -> int:
	return Career.renew_cost(p, line, m)


## The share of a new part's price a repair from this wear costs (0 when there is nothing to repair).
static func share(wear: float) -> float:
	if wear < MIN_WEAR:
		return 0.0
	var w := clampf(wear, 0.0, 100.0) / 100.0
	return SHARE_BASE + SHARE_LINEAR * w + SHARE_SQUARE * w * w


## What repairing the part costs, $ (0 when there is nothing to repair or it can't be repaired): the share of a new
## one by the wear, but never less than what a dealer pays more for it repaired (Career.sell_value), or a junk part
## repaired and sold would be money for nothing. Always under a new one (CAP).
static func price(p: Part, line, wear: float, m: CarModel = null) -> int:
	if not worn(p, wear):
		return 0
	var new := new_price(p, line, m)
	var cost := new * share(wear)
	if p.price > 0:
		cost = maxf(cost, resale_gain(p, line, wear))
	return maxi(1, ceili(minf(cost, new * CAP)))


## What a dealer pays more for the part once it is repaired (factory parts are scrap either way).
static func resale_gain(p: Part, line, wear: float) -> float:
	if p.price <= 0:
		return 0.0
	return PartLine.price(p, line) * Career.SELL_RATE * (clampf(wear, 0.0, 100.0) - after(wear)) / 100.0


## Workshop hours for the repair, to the half hour. Without the part's tool (career `c` doesn't have it) it takes
## NO_TOOL_FACTOR as long, like fitting. `c` null: with the tools.
static func hours(p: Part, wear: float, c: Career = null) -> float:
	if not worn(p, wear):
		return 0.0
	var w := clampf(wear, 0.0, 100.0) / 100.0
	var h := labour_hours(p) * (HOURS_BASE + (1.0 - HOURS_BASE) * w)
	if c != null and p.required_tool != "" and not c.has_tool(p.required_tool):
		h *= Career.NO_TOOL_FACTOR
	return maxf(0.5, snappedf(h, 0.5))


## The wear a part has after the repair.
static func after(wear: float) -> float:
	return snappedf(clampf(wear, 0.0, 100.0) * LEFT, 0.1)


## The parts of a build worn over ALL_FROM that can be repaired, worst first.
static func slots_to_repair(b: CarBuild) -> Array[String]:
	var out: Array[String] = []
	for slot in b.parts:
		if can_repair(b.parts[slot]) and float(b.wear.get(slot, 0.0)) > ALL_FROM:
			out.append(slot)
	out.sort_custom(func(x, y): return float(b.wear[x]) > float(b.wear[y]))
	return out


## Repairs one part of a build (wear only: a fault that needs a new part stays).
static func apply(b: CarBuild, slot: String) -> void:
	if b.parts.has(slot):
		b.wear[slot] = after(float(b.wear.get(slot, 0.0)))


## What a careful mechanic makes of the car: every repair that raises the dealer's price by more than it costs is done
## (on a twin; `b` is not touched). {"money": repairs $, "hours": h, "slots": [...], "sell": dealer price afterwards}.
## A car that can be had for less than sell - money would be money for nothing (DayEvents prices the barn find by it).
static func restore(b: CarBuild) -> Dictionary:
	var t := CarSave.twin(b)
	var out := {"money": 0, "hours": 0.0, "slots": [], "sell": 0}
	for slot in slots_to_repair(t):
		var p: Part = t.parts[slot]
		var wear := float(t.wear[slot])
		var cost := price(p, t.line_of(slot), wear, t.model)
		var before := Career.car_sell_price(t)
		apply(t, slot)
		if Career.car_sell_price(t) - before <= cost:
			t.wear[slot] = wear
			continue
		out.money += cost
		out.hours += hours(p, wear)
		out.slots.append(slot)
	out.sell = Career.car_sell_price(t)
	return out
