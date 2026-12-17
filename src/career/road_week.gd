class_name RoadWeek
extends RefCounted
## Road Week: five days, five strips, one car. Every day a drive, then passes against the clock, then a night with only what is in
## the boot. The average of the five best times decides. All of it lives in `Career.road`, saved with the career; nothing here runs
## before somebody signs up.
##
## While you are away the career's own days go by (rent and the bank are due on Sundays as ever), but nobody who waits for you counts
## them: see `_wait()`. The week rolls its own dice, so a career plays out the same with or without it, and loading a save doesn't
## change what the road brings.

const DAYS := 5
## From the start of one to the start of the next.
const EVERY := 28
const FIRST_REGION := 2

## The day: you leave at eight, the strip is open from noon to five, and at midnight it is bedtime.
const DAY_HOURS := 16.0
const OPENS := 12.0
const CLOSES := 17.0
const BED := 24.0
const PASS_H := 1.0
## Turning the engine's settings up or down.
const RETUNE_H := 0.5
const KMH := 75.0
const CHARGE_H := 0.5

## Ways to drive there: × the hours, × what the road does to the car, × the chance of trouble, and the chance of a fine.
const PACES := {
	"easy": {"name": "Take it easy", "hours": 1.18, "wear": 0.75, "risk": 0.65, "fine": 0.0},
	"steady": {"name": "Go with the traffic", "hours": 1.0, "wear": 1.0, "risk": 1.0, "fine": 0.0},
	"hurry": {"name": "Step on it", "hours": 0.82, "wear": 1.4, "risk": 1.5, "fine": 0.16},
}
const FINE := 80

## Wear in % for every 100 km, with average parts in an average car.
const ROAD_WEAR := {"tyres": 1.0, "clutch": 0.25, "gearbox": 0.35, "differential": 0.35, "driveshaft": 0.25, "suspension_front": 0.4, "suspension_rear": 0.4,
	"short_block": 0.3, "heads": 0.25, "cams": 0.25, "ignition": 0.35, "fuel_system": 0.35, "intake": 0.15, "power_adder": 0.45, "cooling": 0.5, "exhaust": 0.3, "wheels": 0.1, "body": 0.05, "electronics": 0.1}
const ENGINE: PackedStringArray = ["short_block", "heads", "cams", "ignition", "fuel_system", "power_adder", "cooling"]
## These wear, but never leave you beside the road.
const QUIET: PackedStringArray = ["body", "exhaust", "wheels"]
## Sticky rubber melts away on the road: more for every 0.1 of grip over a street tyre's.
const STREET_RUBBER := 1.45
const SOFT_PER_TENTH := 0.5
## Every 100 kg in the boot: this much longer on the road, and this much harder on the car.
const LOAD_HOURS := 0.14
const LOAD_WEAR := 0.15
## Trouble on the way: what there always is, how much a part's own chance to fail counts, what a pushed engine and a fault add.
const RISK_BASE := 0.01
const RISK_PART := 0.35
const RISK_PUSHED := 0.004
const RISK_FAULT := 0.05
const RISK_MOST := 0.5
## When trouble comes it ends the part for good this often, and more when it is worn.
const GRAVE := 0.12
const GRAVE_WORN := 0.6
## How often one of the others stands beside the road, and how often somebody stops for you.
const STRANDED := 0.28
const STOPS_FOR_YOU := 0.35

## What fits in the boot in kg, by the kind of car, and how much more without a back seat.
const BOOT := {"Truck": 260.0, "Classic": 150.0, "Muscle": 150.0, "Modern": 140.0, "Hot hatch": 125.0, "Sports": 100.0, "Supercar": 70.0, "Track": 70.0, "Hypercar": 60.0}
const NO_SEATS := 40.0
## What a spare weighs, by its place on the car. Whatever isn't here stays at home.
const PART_KG := {"short_block": 165.0, "heads": 44.0, "cams": 8.0, "intake": 13.0, "fuel_system": 10.0, "ignition": 5.0, "power_adder": 30.0, "nos": 17.0, "gearbox": 62.0, "differential": 38.0, "clutch": 17.0,
	"suspension_front": 28.0, "suspension_rear": 30.0, "wheelie_bars": 13.0, "tyres": 56.0, "exhaust": 26.0, "cooling": 12.0, "driveshaft": 16.0, "wheels": 36.0, "electronics": 2.0}
## Tools and stores: kg, price, and what they are good for.
const KIT := {
	"toolbox": {"name": "Tool box", "kg": 22.0, "price": 0, "what": "Without it every job takes twice as long"},
	"spares": {"name": "Hoses, belts and fuses", "kg": 9.0, "price": 90, "what": "Mend three small faults, beside the road too"},
	"water": {"name": "Water and oil", "kg": 16.0, "price": 30, "what": "Heat does half the harm, and it saves you once when the engine boils"},
	"jack": {"name": "Jack and stands", "kg": 34.0, "price": 0, "what": "As good as a car lift, for work under the car"},
	"meter": {"name": "Test instruments", "kg": 5.0, "price": 0, "what": "Find hidden faults. Without them you can only look and listen"},
	"rope": {"name": "Tow rope", "kg": 4.0, "price": 0, "what": "Pulling somebody out takes half the time"},
}
const USUAL_KIT: PackedStringArray = ["toolbox", "spares", "water"]
const PATCHES := 3
const PATCHABLE: PackedStringArray = ["ignition", "fuel_system", "intake", "cooling", "power_adder", "nos", "electronics", "heads"]
const PATCH_H := 1.0

## Entry, before × region. Petrol, beds and breakfast are in it.
const ENTRY := 300
## First prize by the number of the region, before × class: about one and a half times what five ordinary days bring there. Then
## everybody's share of it, first to last: the fourth has about an ordinary week.
const PRIZES := {1: 3000, 2: 4600, 3: 7500, 4: 12800, 5: 18800, 6: 19000, 7: 22000}
const CLASS_PRIZE := {"Street": 0.8, "Sport": 0.9, "Open": 1.0}
const SHARES: PackedFloat32Array = [1.0, 0.88, 0.79, 0.7, 0.61, 0.52, 0.44, 0.36]
## For every day with a time, when you don't get to the end: a share of the first prize.
const CONSOLATION := 0.05
const REP_DAY := 1
const REP_END := 4
const REP_WIN := 4
const FIELD := 7

## What the quickest and the slowest of the field run on a normal night, in a car that also has to get there; Open by region.
const PACE := {"Street": [11.35, 12.7], "Sport": [10.15, 11.3]}
const PACE_OPEN := {1: [10.5, 11.5], 2: [10.3, 11.2], 3: [9.65, 10.4], 4: [9.15, 9.75], 5: [8.75, 9.3], 6: [8.45, 9.0], 7: [8.4, 8.95]}
## Further on they are better at it, in every class.
const PACE_PER_REGION := 0.06
## Whose car shows what the air and the track of a day do to a time, by class.
const YARDSTICK := {"Street": "sharp", "Sport": "jolene_pratt", "Open": "yuki_nagano"}
## How somebody goes about it: how much quicker, how often a day ends it, and how often it goes wrong and costs time.
const STYLES := {
	"easy": {"name": "wants to get there", "et": 0.07, "out": 0.02, "trouble": 0.10},
	"steady": {"name": "knows what it takes", "et": 0.0, "out": 0.045, "trouble": 0.15},
	"hard": {"name": "all or nothing", "et": -0.07, "out": 0.10, "trouble": 0.2},
}
const THEIR_ENDS: PackedStringArray = ["the gearbox gave up", "the engine let go", "stood beside the road until dark", "ran out of spare parts", "the rear axle broke", "burnt the clutch in traffic", "the head gasket went"]


# --- may you? ------------------------------------------------------------------------------

static func is_on(c: Career) -> bool:
	return c != null and c.road.get("on", false)


## Whether this career has got far enough to hear of it.
static func known(c: Career) -> bool:
	return c != null and c.world.unlocked.size() >= FIRST_REGION


static func _first_region() -> String:
	return WorldData.region(WorldState.ORDER[FIRST_REGION - 1]).display_name


## Why you can't sign up today with this car, or "".
static func refusal(c: Career, b: CarBuild) -> String:
	if c == null:
		return "Career only"
	if c.over:
		return "Career over"
	if is_on(c):
		return "You are on the road already"
	if not known(c) or WorldData.region(c.world.region).number < FIRST_REGION:
		return "It starts from %s or further on. Get there first" % _first_region()
	if c.day < int(c.road.get("next", 0)):
		return "The next one starts on day %d" % int(c.road.next)
	if not c.night.is_empty() or not c.pending_raid.is_empty():
		return "Finish tonight's business first"
	if not c.friend_stake.is_empty():
		return "Your car is at stake against %s" % c.friend_stake.against
	if c.impounded():
		return "Your car is impounded until the end of day %d" % c.world.impound_until
	if c.carry_hours > 0.0:
		return "There is work to finish in the garage first: %.1f h. End the day for a fresh start" % c.carry_hours
	if Mishap.refusal(b) != "":
		return Mishap.refusal(b)
	var no := Under.strip_refusal(b, false)
	if no != "":
		return no
	if c.money < entry(c):
		return "Not enough money: the entry is %s" % Career.fmt_money(entry(c))
	return ""


static func region_mult(region: String) -> float:
	var r := WorldData.region(region)
	return Career.REGION_MULT.get(r.number if r != null else 1, 1.0)


static func entry(c: Career) -> int:
	return roundi(ENTRY * region_mult(c.world.region) / 10.0) * 10


## The class a car runs in: by its power and weight with everything in order, so a worn one can't hide in a lower class.
static func class_of(b: CarBuild) -> String:
	return Ghost.car_class(b.to_spec(false))


static func first_prize(region: String, car_class: String) -> int:
	var r := WorldData.region(region)
	return roundi(int(PRIZES.get(r.number if r != null else 1, PRIZES[1])) * float(CLASS_PRIZE.get(car_class, 1.0)) / 50.0) * 50


static func prize(region: String, car_class: String, place: int) -> int:
	return roundi(first_prize(region, car_class) * SHARES[clampi(place - 1, 0, SHARES.size() - 1)] / 10.0) * 10


static func consolation(region: String, car_class: String, days: int) -> int:
	return roundi(first_prize(region, car_class) * CONSOLATION * days / 10.0) * 10


## The bills of the Sunday you are away, 0 if none falls into the week. `from`: the first day on the road.
static func bills_away(c: Career, from: int) -> int:
	var monday := from - (from - 1) % 7
	if monday + 6 > from + DAYS - 1:
		return 0
	var sum := Career.RENT + Career.UTILITIES + Career._loan_payment(c.loan + Career._interest(c.loan))
	for s in c.staff:
		sum += roundi(Career.STAFF[s].wage * maxi(0, from - maxi(monday, int(c.staff_since.get(s, 0)))) / 7.0)
	for ct in c.contracts:
		sum += roundi(AiProfile.get_profile(ct.id).salary * maxi(0, from - maxi(monday, int(ct.get("since", 0)))) / 7.0)
	return sum


## What the rest of the career does meanwhile, in plain words, before you sign: [[who, how it is], ...]
static func rules(c: Career) -> Array:
	var bills := bills_away(c, c.day + 1)
	var rent := "No Sunday falls into this week." if bills == 0 else "Due on Sunday as always, %s while you are away." % Career.fmt_money(bills)
	if c.days_to_bills() == 0:
		rent = "Due tonight as always, %s. Nothing more while you are away." % Career.fmt_money(c.bills_due())
	return [["The calendar", "You leave tomorrow at eight and wake up at home on day %d." % (c.day + 1 + DAYS)],
		["Rent and the bank", rent],
		["Customers and dares", "They wait: every day away moves their last day by one. So does the main event."],
		["Sponsors", "They skip a Sunday you are away: no pay, no missed week. Your wins stay counted."],
		["Staff and drivers", "They have the week off, and you don't pay them for it."]]


# --- the boot --------------------------------------------------------------------------------

static func boot_kg(b: CarBuild) -> float:
	return float(BOOT.get(b.model.category, 120.0)) + (NO_SEATS if b.parts.has("body") and b.parts.body.id == "stripped" else 0.0)


## What a spare weighs, or -1 when nobody takes such a thing along.
static func part_kg(id: String) -> float:
	var p := PartCatalog.get_part(id)
	return float(PART_KG.get(p.slot, -1.0)) if p != null else -1.0


## The weight of a list of kit and a list of storage items.
static func weight(kit: Array, items: Array) -> float:
	var sum := 0.0
	for k in kit:
		sum += float(KIT[k].kg)
	for item in items:
		sum += maxf(0.0, part_kg(item.part))
	return sum


static func kit_price(kit: Array) -> int:
	var sum := 0
	for k in kit:
		sum += int(KIT[k].price)
	return sum


## What is in the boot now. What is used up weighs nothing.
static func load_kg(c: Career) -> float:
	if not is_on(c):
		return 0.0
	var kit: Array = c.road.kit.filter(func(k): return not (k == "water" and not c.road.water) and not (k == "spares" and int(c.road.patches) < 1))
	return weight(kit, c.inventory)


static func has_kit(c: Career, id: String) -> bool:
	return is_on(c) and c.road.kit.has(id)


## × the hours of any job on the road.
static func work_factor(c: Career) -> float:
	return 1.0 if has_kit(c, "toolbox") else 2.0


# --- signing up ------------------------------------------------------------------------------

## Signs up with this car and what is packed: `kit` ids and places in the storage (`picks`). The day ends, and the next morning you
## are on the road. "" or why not.
static func sign_up(c: Career, b: CarBuild, kit: Array, picks: Array) -> String:
	var no := refusal(c, b)
	if no != "":
		return no
	var take: Array[Dictionary] = []
	var leave: Array[Dictionary] = []
	for i in c.inventory.size():
		(take if picks.has(i) and part_kg(c.inventory[i].part) > 0.0 else leave).append(c.inventory[i])
	kit = kit.filter(func(k): return KIT.has(k))
	if weight(kit, take) > boot_kg(b) + 0.01:
		return "Too much for the boot: %d kg, and it takes %d" % [roundi(weight(kit, take)), roundi(boot_kg(b))]
	if not c.can_afford(entry(c) + kit_price(kit)):
		return "Not enough money"
	c.spend(entry(c), "Road Week entry")
	if kit_price(kit) > 0:
		c.spend(kit_price(kit), "Stores for Road Week")
	var cls := class_of(b)
	var from := c.day + 1
	# The last day at home ends like any other, with what stays at home on the shelf: what is delivered in the morning lands there.
	c.inventory = leave
	c.news.clear()
	c.end_day()
	var bills := _bills_text(c)
	c.news.clear()
	if c.over:
		c.inventory.append_array(take)
		return ""
	c.road = {"on": true, "next": from + EVERY, "start": from, "region": c.world.region, "class": cls, "day": 1, "stage": "morning",
		"route": route(c.world.region), "field": _field(c, c.world.region, cls, from), "mine": [], "best": 0.0, "passes": 0, "event": {},
		"home": {"inventory": c.inventory, "tools": c.tools.duplicate()}, "kit": kit, "patches": PATCHES if kit.has("spares") else 0, "water": kit.has("water"),
		"favour": "", "cold": false, "tune": engine_settings(b), "laid": "", "lined": false, "left": false, "said": [], "off": [from, from], "last": c.road.get("last", {})}
	c.inventory = take
	# The jack does what the lift does at home, and the big tools stay there. (The garage keeps its places for cars.)
	c.tools.assign(c.tools.filter(func(t): return str(t).begins_with("bay_")))
	if kit.has("jack"):
		c.tools.append("lift")
	_morning(c)
	_say(c, bills)
	return ""


## The strips of the week: your own region's first, then on along the road. From the last region it ends at the last strip.
static func route(region: String) -> Array:
	var ring := Array(WorldState.LADDER_REGIONS)
	if region == "finals":
		return (ring.slice(2) + ["finals"]).map(func(r): return WorldData.legal_venue(r).id)
	var at := maxi(0, ring.find(region))
	return range(DAYS).map(func(i): return WorldData.legal_venue(ring[(at + i) % ring.size()]).id)


static func _dice(c: Career, what: String, day := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([c.rng.seed, int(c.road.start), day if day > 0 else int(c.road.day), "road week " + what])
	return r


static func _say(c: Career, s: String) -> void:
	if s != "":
		c.road.said.append(s)


# --- the seven others ----------------------------------------------------------------------------

## Who comes: drivers of the region, none of your own, spread over what the class runs. The better they are, the quicker.
static func _field(c: Career, region: String, cls: String, start: int) -> Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([c.rng.seed, start, "road week field"])
	var mine := func(p: AiProfile) -> bool: return not c.contract(p.id).is_empty()
	var pool: Array = Array(AiProfile.finals_field() if region == "finals" else AiProfile.for_region(region)).filter(func(p): return not mine.call(p))
	for p in AiProfile.for_region("puerto" if region in ["karsk", "finals"] else WorldState.ORDER[WorldState.ORDER.find(region) + 1]):  # guests, when some of them drive for you
		if pool.size() < FIELD and not mine.call(p) and not pool.any(func(q): return q.id == p.id):
			pool.append(p)
	while pool.size() > FIELD:
		pool.remove_at(dice.randi_range(0, pool.size() - 1))
	pool.sort_custom(func(a, b): return a.skill > b.skill or (a.skill == b.skill and (a.rank > b.rank or (a.rank == b.rank and a.id < b.id))))
	var span := pace(region, cls)
	var out := []
	for i in pool.size():
		var style: String = ["easy", "steady", "steady", "hard", "hard"][dice.randi_range(0, 4)]
		var at := clampf((i + dice.randf_range(-0.4, 0.4)) / maxf(1.0, pool.size() - 1), 0.0, 1.0)
		out.append({"id": pool[i].id, "pace": snappedf(lerpf(span[0], span[1], at) + float(STYLES[style].et), 0.001), "style": style, "times": [], "out": 0, "why": "", "late": false})
	return out


## The quickest and the slowest usual time of a class where you sign up.
static func pace(region: String, cls: String) -> Array:
	var n := WorldData.region(region).number
	if cls == "Open":
		return PACE_OPEN.get(n, PACE_OPEN[7])
	var better := PACE_PER_REGION * maxi(0, n - FIRST_REGION)
	return [PACE[cls][0] - better, PACE[cls][1] - better]


static var _yard := {}


## × a time, for the air and the track of a day.
static func weather_factor(cond: Conditions, cls: String) -> float:
	var key := str([cls, cond.to_dict()])
	if not _yard.has(key):
		var spec := AiProfile.get_profile(YARDSTICK.get(cls, "sharp")).build().to_spec()
		_yard[key] = float(Tuner.pass_of(cond.apply(spec)).et) / float(Tuner.pass_of(spec).et)
	return _yard[key]


## The day of all the others, once you have had yours: their times, and who doesn't go on.
static func _their_day(c: Career) -> void:
	var r := c.road
	var f := weather_factor(c.conditions, r["class"])
	for e in r.field:
		if int(e.out) > 0:
			continue
		var dice := _dice(c, "rival " + e.id)
		var style: Dictionary = STYLES[e.style]
		var luck := dice.randf()
		var t := float(e.pace) * f + absf(dice.randfn(0.0, 0.05))
		if dice.randf() < float(style.trouble):
			t += dice.randf_range(0.15, 0.7)
		if e.late:  # you got them going again: late, with time for one run, but they are still in it
			t += 0.12
		elif luck < float(style.out):
			e.out = int(r.day)
			e.why = THEIR_ENDS[dice.randi_range(0, THEIR_ENDS.size() - 1)]
			continue
		e.late = false
		e.times.append(snappedf(t, 0.001))


## Everybody with their average so far, best first: who is still in it, then who isn't, by how far they came.
## {"id" ("you"), "name", "times", "avg", "out" (the day it ended, 0 = it didn't), "why", "style"}
static func table(c: Career) -> Array:
	var r := c.road
	var rows := []
	for e in r.get("field", []):
		var p := AiProfile.get_profile(e.id)
		rows.append({"id": e.id, "name": p.display_name if p != null else "?", "times": e.times, "avg": average(e.times), "out": int(e.out), "why": e.why, "style": e.style})
	rows.append({"id": "you", "name": Session.driver_look.nickname, "times": r.get("mine", []), "avg": average(r.get("mine", [])), "out": int(r.get("out", 0)), "why": str(r.get("why", "")), "style": ""})
	rows.sort_custom(_before)
	return rows


static func _before(a: Dictionary, b: Dictionary) -> bool:
	if (a.out > 0) != (b.out > 0):
		return a.out == 0
	if a.times.size() != b.times.size():
		return a.times.size() > b.times.size()
	if absf(a.avg - b.avg) > 0.00001:
		return a.avg < b.avg
	return a.id < b.id


static func average(times: Array) -> float:
	var sum := 0.0
	for t in times:
		sum += float(t)
	return sum / times.size() if not times.is_empty() else 0.0


static func place_of(rows: Array, id := "you") -> int:
	for i in rows.size():
		if rows[i].id == id:
			return i + 1
	return rows.size()


# --- the road ------------------------------------------------------------------------------------

static func venue(c: Career, day := 0) -> Venue:
	return WorldData.venue(c.road.route[clampi((day if day > 0 else int(c.road.day)) - 1, 0, DAYS - 1)])


## The weather of a day, on the road and at its strip. The strip never stays closed: after rain the crew dries it, and it has less grip.
static func weather(c: Career, day := 0) -> Conditions:
	var v := venue(c, day)
	var dice := _dice(c, "weather", day)
	var w := Conditions.roll_for(dice, WorldData.region(v.region), v)
	w.air_c = minf(w.air_c + 4.0, 44.0)  # it is the afternoon
	w.track_c = w.air_c + snappedf(dice.randf_range(4.0, 14.0), 0.5)
	if w.wet:
		w.wet = false
		w.grip_mult = 0.93
	return w


static func rained(w: Conditions) -> bool:
	return w.grip_mult < 1.0


## Kilometres to the day's strip.
static func leg_km(c: Career, day := 0) -> int:
	return _dice(c, "leg", day).randi_range(15, 27) * 10


## Hours the drive takes at that pace with this load.
static func leg_hours(c: Career, b: CarBuild, how: String) -> float:
	var h := leg_km(c) / KMH * (1.0 + LOAD_HOURS * load_kg(c) / 100.0) * float(PACES[how].hours)
	if rained(weather(c)):
		h *= 1.12
	if b.model.is_electric():
		h += CHARGE_H
	return roundf(h * 12.0) / 12.0


## How hard the road is on the engine for what it makes: more than the factory's power, and knocking.
static func strain(b: CarBuild) -> float:
	var s := b.to_spec(false)
	var over := maxf(0.0, CarBuild.peak_hp(s) / maxf(1.0, CarBuild.peak_hp(b.model.base_spec)) - 1.0)
	return 1.0 + minf(1.6, 0.45 * over) + (0.35 if s.knock_room < 0.0 else 0.0)


## × the engine's wear for the heat of the day: a better radiator and fans help, and so does water.
static func heat(c: Career, b: CarBuild) -> float:
	var hot := maxf(0.0, weather(c).air_c - 22.0) * 0.03
	var fx := b.effects()
	hot *= maxf(0.2, 1.0 - float(fx.cool_rate_add) * 0.5 + float(fx.heat_add))
	return 1.0 + hot * (0.5 if c.road.water else 1.0)


## × the wear of the tyres, for how sticky they are.
static func soft_tyres(b: CarBuild) -> float:
	return 1.0 + maxf(0.0, float(b.effects().get("tyre_grip", STREET_RUBBER)) - STREET_RUBBER) * 10.0 * SOFT_PER_TENTH


## How hard today's road is on the part in every place, × the usual.
static func _hard_on(c: Career, b: CarBuild) -> Dictionary:
	var loaded := 1.0 + LOAD_WEAR * load_kg(c) / 100.0
	var engine := strain(b) * heat(c, b)
	var out := {}
	for slot in ROAD_WEAR:
		out[slot] = loaded * (engine if ENGINE.has(slot) else (soft_tyres(b) if slot == "tyres" else 1.0))
	return out


## The chance of trouble on today's road at that pace, and what it comes from, worst first:
## {"p", "why": [[slot, share], ...], "hidden": something is wrong that you haven't found}.
static func risk(c: Career, b: CarBuild, how := "steady") -> Dictionary:
	var why := []
	var age := CarAge.wear_factor(b.km) / maxf(0.2, b.model.durability)
	var sum := RISK_BASE
	var km := leg_km(c) / 200.0
	var hard := _hard_on(c, b)
	for slot in ROAD_WEAR:
		if not b.parts.has(slot) or not b.uses(slot) or slot in QUIET:
			continue
		var p: float = FaultModel.fault_chance(float(b.wear.get(slot, 0.0)), b.parts[slot].quality, b.line_of(slot)) * RISK_PART * age * hard[slot]
		if ENGINE.has(slot):  # an engine that is pushed can boil or cough however new it is
			p += RISK_PUSHED * maxf(0.0, hard[slot] - 1.0)
		for f in b.faults:
			if FaultCatalog.get_fault(f.id).slot == slot:
				p += RISK_FAULT
		p *= km
		sum += p
		why.append([slot, p])
	why.sort_custom(func(x, y): return x[1] > y[1])
	return {"p": minf(RISK_MOST, sum * float(PACES[how].risk)), "why": why, "hidden": b.faults.any(func(f): return not f.diagnosed)}


## The settings that take a laptop and half an hour, as one string.
static func engine_settings(b: CarBuild) -> String:
	var t := b.clamped_tune()
	return "%.2f %.1f %.1f %d %s" % [t.afr, t.ignition_adv_deg, t.boost_psi, t.fuel, t.nos_jets_hp]


static func retuned(c: Career, b: CarBuild) -> bool:
	return is_on(c) and c.road.tune != engine_settings(b)


## The time, 8 to 24.
static func clock(c: Career) -> float:
	return BED - c.hours_left


## Passes there is time for when you are at the gate at `h`.
static func passes_from(h: float) -> int:
	return maxi(0, floori((CLOSES - maxf(h, OPENS)) / PASS_H + 0.001))


## When you would be at today's gate at that pace, half an hour with the laptop included.
static func arrival(c: Career, b: CarBuild, how: String) -> float:
	return clock(c) + leg_hours(c, b, how) + (RETUNE_H if retuned(c, b) else 0.0)


## Drives to today's strip. "" or why not.
static func drive(c: Career, b: CarBuild, how: String) -> String:
	if not is_on(c) or c.road.stage != "morning" or not PACES.has(how):
		return "You are there already"
	if laid_up(c, b) != "":
		return "The car doesn't run without another %s" % noun(laid_up(c, b))
	var r := c.road
	r.said = []
	var km := leg_km(c)
	var trouble := risk(c, b, how)
	var hours := arrival(c, b, how) - clock(c)
	r.tune = engine_settings(b)
	c.use_hours(minf(hours, c.hours_left))
	_wear(c, b, km, float(PACES[how].wear))
	b.km = mini(b.km + km, CarAge.MAX_KM)
	r.stage = "track"
	var dice := _dice(c, "road")
	if dice.randf() < float(PACES[how].fine):
		c.charge_forced(fine(c), "Police fine (speeding)")
		_say(c, "A patrol car behind the last bend. The fine is %s." % Career.fmt_money(fine(c)))
	var luck := dice.randf()
	if luck < float(trouble.p):
		r.event = _breakdown(c, b, trouble.why, dice)
	elif dice.randf() < STRANDED:
		var left: Array = r.field.filter(func(e): return int(e.out) == 0)
		if not left.is_empty():
			r.event = {"kind": "stranded", "id": left[dice.randi_range(0, left.size() - 1)].id}
	if r.event.is_empty():
		_say(c, "%d km without any trouble. You are at the gate at %s." % [km, time_text(clock(c))])
	return ""


static func fine(c: Career) -> int:
	return roundi(FINE * region_mult(c.road.region) / 10.0) * 10


static func _wear(c: Career, b: CarBuild, km: int, by: float) -> void:
	var age := CarAge.wear_factor(b.km) / maxf(0.2, b.model.durability) * (Legend.WEAR if Legend.on() else 1.0)
	var hard := _hard_on(c, b)
	for slot in ROAD_WEAR:
		if b.parts.has(slot) and b.uses(slot):
			var w: float = ROAD_WEAR[slot] * km / 100.0 * by * age * FaultModel.quality_factor(b.parts[slot].quality) * float(PartLine.get_line(b.line_of(slot)).wear) * hard[slot]
			b.wear[slot] = minf(100.0, float(b.wear.get(slot, 0.0)) + w)


## "13:40"
static func time_text(h: float) -> String:
	var m := roundi(h * 12.0) * 5
	return "%02d:%02d" % [m / 60 % 24, m % 60]


# --- trouble ----------------------------------------------------------------------------------------

## What it looks like, by what gave in: [title, text, text when the part is finished].
const TROUBLE := {
	"tyres": ["A flat", "A bang from the back, and the car leans over like a tired dog. The tyre is in ribbons.", ""],
	"heat": ["It boils", "The needle climbs, then steam comes out of the front. You stop before something melts. It is the {part}.", ""],
	"spark": ["No spark", "It coughs, jerks and goes quiet. The starter turns, and nothing else does. It is the {part}.", "It coughs once and dies. The {part} is burnt through, and it smells like it."],
	"fuel": ["No fuel", "It runs on the flat and dies on every hill. The petrol is in the tank, it just doesn't come. It is the {part}.", "It dies on a hill and stays dead. The {part} has given up for good."],
	"drive": ["A noise underneath", "A knock, then a howl from under the floor that follows the speed. It is the {part}.", "A bang, and the engine turns without moving anything. The {part} is in pieces."],
	"ride": ["It wanders", "Over a bump something lets go, and the car steers where it likes. It is the {part}.", "Over a bump something snaps, and the car drops on one corner. The {part} is broken."],
	"air": ["It whistles", "A whistle, then a sigh, and half the power is gone. It is the {part}.", "A screech, blue smoke, and silence. The {part} is scrap."],
}
const KIND_OF := {"tyres": "tyres", "cooling": "heat", "short_block": "heat", "heads": "heat", "cams": "heat", "ignition": "spark", "electronics": "spark", "fuel_system": "fuel", "intake": "fuel",
	"clutch": "drive", "gearbox": "drive", "differential": "drive", "driveshaft": "drive", "suspension_front": "ride", "suspension_rear": "ride", "power_adder": "air"}
## One of them, in a sentence.
const NOUN := {"tyres": "tyre", "cooling": "radiator", "short_block": "engine block", "heads": "cylinder head", "cams": "camshaft", "ignition": "ignition", "electronics": "control box", "fuel_system": "fuel system", "intake": "intake",
	"clutch": "clutch", "gearbox": "gearbox", "differential": "differential", "driveshaft": "driveshaft", "suspension_front": "front suspension", "suspension_rear": "rear suspension", "power_adder": "turbo", "nos": "nitrous"}
## They give a warning and a bad day, but never end a week by themselves.
const NEVER_GRAVE: PackedStringArray = ["tyres", "short_block", "heads", "cams", "cooling"]


## The same on an electric car, and what it does instead of running out of petrol.
const ELECTRIC_NOUN := {"short_block": "motor", "heads": "inverter", "cams": "controller", "fuel_system": "battery", "ignition": "control box", "intake": "cooling", "gearbox": "reduction gear"}
const ELECTRIC_FUEL := ["No charge", "It runs on the flat and gives up on every hill. The gauge says half full, but nothing comes. It is the {part}.", "It stops on a hill without a sound and stays there. The {part} has given up for good."]


static func noun(slot: String) -> String:
	if Session.build != null and Session.build.model.is_electric() and ELECTRIC_NOUN.has(slot):
		return ELECTRIC_NOUN[slot]
	return NOUN.get(slot, PartText.slot(slot).to_lower())


static func _trouble(slot: String) -> Array:
	var kind: String = KIND_OF[slot]
	return ELECTRIC_FUEL if kind == "fuel" and Session.build != null and Session.build.model.is_electric() else TROUBLE[kind]


static func _breakdown(c: Career, b: CarBuild, why: Array, dice: RandomNumberGenerator) -> Dictionary:
	var sum := 0.0
	for w in why:
		sum += w[1]
	var at := dice.randf() * sum
	var slot: String = why[0][0]
	for w in why:
		at -= w[1]
		if at <= 0.0:
			slot = w[0]
			break
	var grave := not slot in NEVER_GRAVE and dice.randf() < grave_chance(b, slot)
	return {"kind": "breakdown", "slot": slot, "grave": grave, "kindness": not c.road.cold and dice.randf() < STOPS_FOR_YOU}


static func grave_chance(b: CarBuild, slot: String) -> float:
	return GRAVE + GRAVE_WORN * pow(float(b.wear.get(slot, 0.0)) / 100.0, 2.0)


static func event_title(c: Career) -> String:
	var e: Dictionary = c.road.event
	return "Somebody waves" if e.kind == "stranded" else _trouble(e.slot)[0]


static func event_text(c: Career) -> String:
	var e: Dictionary = c.road.event
	if e.kind == "stranded":
		return "%s stands beside the road with the bonnet up. One of the seven, and no truck in sight." % AiProfile.get_profile(e.id).display_name
	return _trouble(e.slot)[2 if e.grave else 1].replace("{part}", noun(e.slot))


static func lorry_price(c: Career) -> int:
	return roundi(120 * region_mult(c.road.region) / 10.0) * 10


## A spare for `slot` in the boot that fits and works: its place in the storage, the least worn, or -1.
static func spare_for(c: Career, b: CarBuild, slot: String) -> int:
	var best := -1
	for i in c.inventory.size():
		var p := PartCatalog.get_part(c.inventory[i].part)
		if p.slot == slot and p.fits_car(b.model) and float(c.inventory[i].wear) < 95.0 and (best < 0 or c.inventory[i].wear < c.inventory[best].wear):
			best = i
	return best


## What you can do about it now: [{"id", "label", "hours", "price" (if any), "hint"}]. There is always one that needs nothing.
static func choices(c: Career, b: CarBuild) -> Array:
	var r := c.road
	var e: Dictionary = r.event
	var out := []
	if e.is_empty():
		return out
	if e.kind == "stranded":
		out.append({"id": "pull", "label": "Pull them to the track", "hours": 1.0 if has_kit(c, "rope") else 2.0, "hint": "they owe you one"})
		if int(r.patches) > 0:
			out.append({"id": "give", "label": "Give them hoses and fuses", "hours": 0.25, "hint": "they owe you one, and you have %d left" % (int(r.patches) - 1)})
		out.append({"id": "pass", "label": "Drive on", "hours": 0.0, "hint": "they may be out, and nobody will stop for you"})
		return out
	var slot: String = e.slot
	var at := spare_for(c, b, slot)
	if at >= 0:
		var p := PartCatalog.get_part(c.inventory[at].part)
		out.append({"id": "fit", "label": "Fit the spare: %s" % PartLine.part_name(p, c.inventory[at].get("line")), "hours": c.fit_hours(p), "hint": "that settles it"})
	if not e.grave and slot in PATCHABLE and int(r.patches) > 0:
		out.append({"id": "patch", "label": "Mend it with hoses, belts and fuses", "hours": 0.75, "hint": "you have %d left then" % (int(r.patches) - 1)})
	if not e.grave and KIND_OF[slot] == "heat" and r.water:
		out.append({"id": "water", "label": "Pour the water in and wait", "hours": 0.5, "hint": "then the can is empty"})
	if r.favour != "":
		out.append({"id": "favour", "label": "Call %s" % AiProfile.get_profile(r.favour).display_name, "hours": 0.5, "hint": "they owe you one and bring what you need"})
	elif e.kindness:
		out.append({"id": "kind", "label": "Somebody stops: take their help", "hours": 1.0, "hint": "it holds, but stays worn"})
	if e.grave:
		out.append({"id": "lorry", "label": "Lorry to the track", "hours": 1.5, "price": lorry_price(c), "hint": "there it needs another %s before it runs" % noun(slot)})
		out.append({"id": "home", "label": "Go home", "hours": 0.0, "hint": "the week ends here"})
	else:
		out.append({"id": "lorry", "label": "Lorry to the track", "hours": 1.5, "price": lorry_price(c), "hint": "the fault stays, but gets no worse"})
		out.append({"id": "nurse", "label": "Crawl there", "hours": 2.5, "hint": "costs nothing, the fault stays, and it wears 20% more"})
	return out


## Why one of them can't be taken, or "".
static func choice_refusal(c: Career, what: Dictionary) -> String:
	if int(what.get("price", 0)) > c.money:
		return "Not enough money"
	if float(what.hours) > c.hours_left + 1e-6:
		return "It would be midnight"
	return ""


## Deals with what stands in the way. Returns what to tell the player, or "" when that can't be done.
static func answer(c: Career, b: CarBuild, id: String) -> String:
	if not is_on(c) or c.road.event.is_empty():
		return ""
	var all := choices(c, b).filter(func(x): return x.id == id)
	if all.is_empty() or choice_refusal(c, all[0]) != "":
		return ""
	var what: Dictionary = all[0]
	var r := c.road
	var e: Dictionary = r.event
	r.event = {}
	c.use_hours(float(what.hours))
	if int(what.get("price", 0)) > 0:
		c.spend(int(what.price), "Lorry on Road Week")
	var said := ""
	match id:
		"pull", "give":
			_rival(c, e.id).late = true
			r.favour = e.id
			if id == "give":
				r.patches = int(r.patches) - 1
			c.reputation = mini(100, c.reputation + 1)
			said = "%s gets there because of you, and tells everybody. Reputation +1. They owe you one: call them when you are stuck, or ask for a part in the evening." % AiProfile.get_profile(e.id).display_name
		"pass":
			r.cold = true
			var f := _rival(c, e.id)
			if _dice(c, "left behind").randf() < 0.5:
				f.out = int(r.day)
				f.why = "nobody stopped"
				said = "In the mirror they get smaller. They didn't get there before dark."
			else:
				f.late = true
				said = "In the mirror they get smaller. Later you see them roll in, with a look for you."
		"fit":
			_swap_in(c, b, spare_for(c, b, e.slot))
			said = "The old one goes in the boot, the spare is in. It runs."
		"patch":
			r.patches = int(r.patches) - 1
			said = "Two clamps, some tape and bad language. It runs."
		"water":
			r.water = false
			said = "It takes all you have and stops hissing. From now on the engine has to live with the heat."
		"favour":
			said = "%s turns round, has exactly the right thing, and waits until it runs. Now you are even." % AiProfile.get_profile(r.favour).display_name
			r.favour = ""
			b.wear[e.slot] = minf(float(b.wear.get(e.slot, 0.0)), 35.0)
		"kind":
			said = "A farmer with a tool roll and a lot of time. He takes a photo of the car, nothing else."
			b.wear[e.slot] = maxf(float(b.wear.get(e.slot, 0.0)), 60.0 if e.grave else 0.0)
		"lorry":
			if e.grave:
				b.wear[e.slot] = 100.0
				r.laid = e.slot
				said = "The driver tells you about every car he ever carried. The car needs another %s before it runs: see what is in the boot." % noun(e.slot)
			else:
				_leave_fault(c, b, e.slot)
				said = "The driver tells you about every car he ever carried. Look at the %s before you race: it isn't mended." % noun(e.slot)
		"nurse":
			b.wear[e.slot] = minf(100.0, float(b.wear.get(e.slot, 0.0)) + 20.0)
			_leave_fault(c, b, e.slot)
			said = "40 km/h with the hazard lights on, and everybody waves. The %s has suffered." % noun(e.slot)
		"home":
			give_up(c, b, "stopped beside the road")
			return "It ends beside the road."
	_say(c, said)
	_say(c, "You are at the gate at %s." % time_text(clock(c)))
	return said


static func _rival(c: Career, id: String) -> Dictionary:
	for f in c.road.field:
		if f.id == id:
			return f
	return {}


## The fault it leaves behind, where there is one for that part: never one that stops the car on the strip.
static func _leave_fault(c: Career, b: CarBuild, slot: String) -> void:
	var can := FaultCatalog.for_slot(slot).filter(func(f): return not f.effects.has("break_part") and not f.effects.get("cutout", false) and not b.has_fault(f.id))
	if can.is_empty():
		return
	b.add_fault(can[_dice(c, "fault").randi_range(0, can.size() - 1)].id, 200.0)
	b.faults[-1].diagnosed = true


## The place on the car that keeps it from running, or "": the part there is finished, and none has been fitted since.
static func laid_up(c: Career, b: CarBuild) -> String:
	if not is_on(c):
		return ""
	if b.has_fault(Mishap.ENGINE_FAULT):  # broken on a pass
		return "short_block"
	if b.has_fault(Mishap.AXLE_FAULT):
		return "differential"
	if c.road.laid == "":
		return ""
	if float(b.wear.get(c.road.laid, 0.0)) < 99.5:
		c.road.laid = ""
	return c.road.laid


## Fits storage item `at`; what was there goes into the boot, fit for nothing much.
static func _swap_in(c: Career, b: CarBuild, at: int) -> void:
	if at < 0:
		return
	var item: Dictionary = c.inventory[at]
	var p := PartCatalog.get_part(item.part)
	c.inventory.remove_at(at)
	var old: Part = b.parts.get(p.slot)
	if old != null:
		c.inventory.append(Career.make_item(old.id, maxf(80.0, float(b.wear.get(p.slot, 0.0))), "", b.line_of(p.slot)))
	b.install(p, item.get("line", PartLine.STANDARD))
	b.replace_part(p.slot)
	if float(item.wear) > 0.0:
		b.wear[p.slot] = float(item.wear)
	for id in [item.fault] + item.get("also", []):
		if id != "":
			b.add_fault(id, 200.0)


# --- at the track ---------------------------------------------------------------------------------------

## Why the car can't go to the line now, or "".
static func pass_refusal(c: Career, b: CarBuild) -> String:
	if not is_on(c) or c.road.stage != "track":
		return "The track is closed"
	if not c.road.event.is_empty():
		return "You aren't there yet"
	var slot := laid_up(c, b)
	if slot != "":
		return "The car doesn't run without another %s" % noun(slot)
	if passes_left(c, b) < 1:
		return "No time for another pass: the track closes at %s" % time_text(CLOSES)
	var no := over_class(c, b)
	return no if no != "" else Under.strip_refusal(b, false)


## Why this car is too strong for the class you signed up in, or "".
static func over_class(c: Career, b: CarBuild) -> String:
	var limit: float = {"Street": Ghost.STREET_MAX, "Sport": Ghost.SPORT_MAX}.get(c.road["class"], INF)
	var now := Ghost.power_index(b.to_spec(false))
	if now < limit:
		return ""
	return "Too strong for %s: %d hp a tonne, and the limit is %d. Turn it down under Tune" % [c.road["class"], ceili(now), roundi(limit)]


static func passes_left(c: Career, b: CarBuild) -> int:
	if not is_on(c) or c.road.stage != "track":
		return 0
	return passes_from(clock(c) + (RETUNE_H if retuned(c, b) else 0.0))


## Goes to the strip: the race scene takes over. "" or why not.
static func go_to_line(c: Career, b: CarBuild) -> String:
	var no := pass_refusal(c, b)
	if no != "":
		return no
	c.road.lined = false
	c.road.left = false
	c.night = {"kind": "road_week", "venue": venue(c).id, "opponent": "", "mult": 1.0}
	return ""


## The car rolls to the line: the hour is gone, whatever happens next. Backing out before the launch and lining up again is free.
## The race scene calls this before every pass. "" or why not.
static func line_up(c: Career, b: CarBuild) -> String:
	if c.road.lined and not c.road.left:
		return ""
	var no := pass_refusal(c, b)
	if no != "":
		return no
	var at := clock(c) + (RETUNE_H if retuned(c, b) else 0.0)
	c.road.tune = engine_settings(b)
	c.hours_left = BED - (maxf(at, OPENS) + PASS_H)
	c.road.lined = true
	c.road.left = false
	c.road.said = []
	return ""


## A pass of yours is over (`et` <= 0: without a time).
static func note_pass(c: Career, et: float) -> void:
	if not is_on(c):
		return
	var r := c.road
	r.left = true
	r.passes = int(r.passes) + 1
	if et > 0.0 and (float(r.best) <= 0.0 or et < float(r.best)):
		r.best = snappedf(et, 0.001)


## Back in the pits from the strip.
static func back(c: Career) -> void:
	c.night = {}
	if is_on(c):
		c.road.lined = false
		c.road.left = false


## One line for the strip.
static func strip_text(c: Career, b: CarBuild) -> String:
	var n := passes_left(c, b)
	return "Road Week, day %d of %d. %s. %s" % [int(c.road.day), DAYS, "Best today: %.3f s" % float(c.road.best) if float(c.road.best) > 0.0 else "No time yet today",
		"This is the last pass today" if n < 1 else ("Time for 1 more after this" if n == 1 else "Time for %d more after this" % n)]


## Packs up at the track: the day's best time goes on the list, and everybody else's. Without a time the week is over.
static func close_day(c: Career, b: CarBuild) -> void:
	if not is_on(c) or c.road.stage != "track" or not c.road.event.is_empty():
		return
	var r := c.road
	r.said = []
	back(c)
	if float(r.best) <= 0.0:
		give_up(c, b, "no time on day %d" % int(r.day))
		return
	r.mine.append(float(r.best))
	_their_day(c)
	c.reputation = mini(100, c.reputation + REP_DAY)
	r.stage = "evening"
	c.hours_left = minf(c.hours_left, BED - CLOSES)


# --- the evening -------------------------------------------------------------------------------------------

static func patch_hours(c: Career) -> float:
	return PATCH_H * work_factor(c)


## Small enough for hoses and fuses: not what a run broke for good, but plugs can be cleaned.
static func mendable(f: Fault) -> bool:
	return f.slot in PATCHABLE and (not f.earned or f.id == Mishap.PLUG_FAULT)


## Mends one known fault in something small with the hoses and fuses. "" or why not.
static func patch(c: Career, b: CarBuild, fault: String) -> String:
	var f := FaultCatalog.get_fault(fault)
	if not is_on(c) or f == null or not b.has_fault(fault):
		return "Nothing to mend"
	if not mendable(f):
		return "That takes another %s" % noun(f.slot)
	if int(c.road.patches) < 1:
		return "No hoses and fuses left"
	if not c.use_hours(patch_hours(c)):
		return "Not enough hours left tonight"
	c.road.patches = int(c.road.patches) - 1
	var keep: Array[Dictionary] = []
	keep.assign(b.faults.filter(func(x): return x.id != fault))
	b.faults = keep
	return ""


## What somebody who owes you would bring: a fair one of what is worst on your car, if it can be changed in an evening.
static func favour_part(c: Career, b: CarBuild) -> Dictionary:
	if not is_on(c) or c.road.favour == "":
		return {}
	var worst := ""
	var most := 25.0
	for slot in b.parts:
		var w := float(b.wear.get(slot, 0.0)) + (40.0 if b.faults.any(func(f): return f.diagnosed and FaultCatalog.get_fault(f.id).slot == slot) else 0.0) + (200.0 if slot == laid_up(c, b) else 0.0)
		if b.uses(slot) and PART_KG.has(slot) and not slot in ["short_block", "heads"] and w > most:
			most = w
			worst = slot
	if worst == "":
		return {}
	var p: Part = b.parts[worst]
	if p.price > 1500:  # nobody gives a fortune away: what the car came with will do
		p = PartCatalog.get_part(b.model.stock_parts.get(worst, ""))
	return Career.make_item(p.id, 25.0, "") if p != null else {}


## Calls in the favour for a part. Returns what to tell.
static func call_favour(c: Career, b: CarBuild) -> String:
	var item := favour_part(c, b)
	if item.is_empty():
		return "Nothing on your car needs one"
	var who := AiProfile.get_profile(c.road.favour).display_name
	c.road.favour = ""
	c.inventory.append(item)
	return "%s digs in a trunk and gives you this: %s. It is in your boot, and now you are even." % [who, PartCatalog.get_part(item.part).display_name]


## Off to bed: the next morning, or the prize-giving after the last day.
static func sleep(c: Career, b: CarBuild) -> void:
	if not is_on(c) or c.road.stage != "evening":
		return
	if int(c.road.day) >= DAYS:
		_finish(c, b)
		return
	c.road.said = []
	_night(c, b)
	if c.over:
		_go_home(c)
		return
	c.road.day = int(c.road.day) + 1
	_morning(c)


static func _morning(c: Career) -> void:
	var r := c.road
	r.stage = "morning"
	r.best = 0.0
	r.passes = 0
	r.event = {}
	c.hours_left = DAY_HOURS
	c.conditions = weather(c)
	if c.event.get("id", "") in DayEvents.STORY:
		r["story"] = c.event.duplicate()
	c.event = {}  # whatever else happens at home happens without you


## A night away: the career's own day goes by, and those who wait for you don't count it.
static func _night(c: Career, b: CarBuild) -> void:
	_wait(c, b)
	var boot := c.inventory
	c.inventory = _items(c.road.home.inventory)
	c.news.clear()
	c.road.off = [int(c.road.start), c.day]
	c.end_day()
	c.road.home.inventory = c.inventory
	c.inventory = boot
	_say(c, _bills_text(c))
	if c.road.favour != "" and int(_rival(c, c.road.favour).get("out", 0)) > 0:
		_say(c, "%s is out and went home, and the favour went too." % AiProfile.get_profile(c.road.favour).display_name)
		c.road.favour = ""


static func _items(list: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(list)
	return out


## Every date somebody at home gave you moves by the day you are away.
static func _wait(c: Career, b: CarBuild) -> void:
	for j in c.jobs + c.work:
		if j.accepted:
			j.due_day = int(j.due_day) + 1
	for ch in c.challenges:
		ch.due = int(ch.due) + 1
	for o in c.orders:
		o.day = int(o.day) + 1
	if not c.meet.is_empty():
		c.meet.until = int(c.meet.until) + 1
	if b.warranty_day >= c.day:
		b.warranty_day += 1
	for car in c.cars:
		if int(car.get("warranty_day", 0)) >= c.day:
			car.warranty_day = int(car.warranty_day) + 1


## Last night's bills in a line, or "".
static func _bills_text(c: Career) -> String:
	var sum := 0
	var short := false
	for n in c.news:
		if n.text in ["Buyout loan", "Bank covered the bills"]:
			short = true
		else:
			sum += mini(0, int(n.amount))
	if sum == 0:
		return ""
	return "It was Sunday: %s went to the bills at home.%s" % [Career.fmt_money(-sum), " You didn't have all of it. The bank paid the rest, and you owe it %s now." % Career.fmt_money(c.loan) if short else ""]


# --- the end --------------------------------------------------------------------------------------------------

## Ends the week before its end: home on the organisers' lorry, with something for the days that counted. `why` stands on the list.
static func give_up(c: Career, b: CarBuild, why := "went home") -> void:
	if not is_on(c):
		return
	var r := c.road
	r.event = {}
	back(c)
	if r.stage != "evening":
		_their_day(c)
	r["out"] = int(r.day)
	r["why"] = why
	var pay := consolation(r.region, r["class"], r.mine.size())
	c.earn(pay, "Prize money (Road Week, %d days)" % r.mine.size())
	_end(c, b, 0, pay, why)


static func _finish(c: Career, b: CarBuild) -> void:
	var r := c.road
	var place := place_of(table(c))
	var pay := prize(r.region, r["class"], place)
	c.earn(pay, "Prize money (Road Week, P%d)" % place)
	c.reputation = mini(100, c.reputation + REP_END + (REP_WIN if place == 1 else 0))
	var cup := {"what": "road_week", "day": c.day, "region": r.region, "class": r["class"], "place": place, "avg": snappedf(average(r.mine), 0.001), "car": b.model.id}
	c.records.cups.append(cup)
	b.honours.append(cup.duplicate())
	_end(c, b, place, pay, "")


static func _end(c: Career, b: CarBuild, place: int, pay: int, why: String) -> void:
	var r := c.road
	r["last"] = {"day": c.day, "region": r.region, "class": r["class"], "days": r.mine.size(), "place": place, "avg": snappedf(average(r.mine), 0.001), "pay": pay, "why": why, "rows": table(c).duplicate(true)}
	_night(c, b)
	_go_home(c)


## Everything back on its shelf, and the career goes on.
static func _go_home(c: Career) -> void:
	var r := c.road
	c.inventory = _items(r.home.inventory + c.inventory)
	c.tools.assign(r.home.tools)
	if r.has("story") and not c.over:
		c.event = r.story
	c.road = {"on": false, "next": int(r.next), "last": r.get("last", {}), "off": r.off}
	c.hours_left = c.day_hours()
	c.night = {}


## What to tell at home, or "".
static func result_text(last: Dictionary) -> String:
	if last.is_empty():
		return ""
	if int(last.place) > 0:
		return "Road Week: %s of 8 in %s, %.3f s on average. You won %s" % [nth(int(last.place)), last["class"], float(last.avg), Career.fmt_money(int(last.pay))]
	return "Road Week is over for you: %s. %s" % [last.why, "%s for the days that counted" % Career.fmt_money(int(last.pay)) if int(last.pay) > 0 else "Nothing for that, but a story"]


static func nth(n: int) -> String:
	return "%d%s" % [n, {1: "st", 2: "nd", 3: "rd"}.get(n, "th")]


## The line on a car's sheet.
static func honour_text(h: Dictionary) -> String:
	return "Finished Road Week, day 5: %s in %s, %.3f s on average (day %d)" % [nth(int(h.place)), h["class"], float(h.avg), int(h.day)]


# --- for Career ------------------------------------------------------------------------------------------------

## How many of the days `from` .. `to` nobody is paid for, because you were away.
static func days_off(c: Career, from: int, to: int) -> int:
	var off = c.road.get("off")
	return maxi(0, mini(to, int(off[1])) - maxi(from, int(off[0])) + 1) if off is Array else 0


# --- saving ------------------------------------------------------------------------------------------------------

static func clean_cups(list) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in list if list is Array else []:
		if not (d is Dictionary) or d.get("what") != "road_week" or not ["day", "place", "avg"].all(func(k): return Career._num(d.get(k))) or not (d.get("class") is String) or not Ghost.CLASSES.has(d["class"]):
			continue
		out.append({"what": "road_week", "day": int(d.day), "region": d.region.left(40) if d.get("region") is String else "", "class": d["class"], "place": clampi(int(d.place), 1, FIELD + 1), "avg": float(d.avg),
			"car": d.car.left(40) if d.get("car") is String else ""})
	return out


static func _times(list) -> Array:
	var out := []
	for t in list if list is Array else []:
		if Career._num(t) and float(t) > 0.0 and out.size() < DAYS:
			out.append(float(t))
	return out


static func _clean_last(d) -> Dictionary:
	if not (d is Dictionary) or not ["day", "days", "place", "avg", "pay"].all(func(k): return Career._num(d.get(k))) or not (d.get("class") is String) or not Ghost.CLASSES.has(d["class"]):
		return {}
	var rows := []
	for x in d.rows if d.get("rows") is Array else []:
		if x is Dictionary and x.get("id") is String and x.get("name") is String and Career._num(x.get("avg")) and Career._num(x.get("out")):
			rows.append({"id": x.id, "name": x.name, "times": _times(x.get("times")), "avg": float(x.avg), "out": int(x.out), "why": str(x.get("why", "")), "style": str(x.get("style", ""))})
	return {"day": int(d.day), "region": d.region.left(40) if d.get("region") is String else "", "class": d["class"], "days": clampi(int(d.days), 0, DAYS), "place": clampi(int(d.place), 0, FIELD + 1), "avg": float(d.avg), "pay": int(d.pay),
		"why": str(d.get("why", "")), "rows": rows}


## A saved week that makes sense. One that doesn't is over: you are at home with what was in the boot and on the shelf.
static func clean(d, c: Career) -> Dictionary:
	if not (d is Dictionary) or d.is_empty():
		return {}
	var out := {"on": false, "next": int(d.next) if Career._num(d.get("next")) else 0, "last": _clean_last(d.get("last"))}
	if d.get("off") is Array and d.off.size() == 2 and d.off.all(Career._num):
		out["off"] = [int(d.off[0]), int(d.off[1])]
	if not (d.get("on") is bool) or not d.on:
		return out
	var shelf: Array[Dictionary] = []
	var tools: Array = []
	var home: Dictionary = d.home if d.get("home") is Dictionary else {}
	for item in home.inventory if home.get("inventory") is Array else []:
		var ok := Career.clean_item(item)
		if not ok.is_empty():
			shelf.append(ok)
	for t in home.tools if home.get("tools") is Array else []:
		if t is String and Career.TOOLS.has(t) and not tools.has(t):
			tools.append(t)
	var strips: Array = (d.route if d.get("route") is Array else []).filter(func(v): return v is String and WorldData.venue(v) != null and WorldData.venue(v).legal)
	var field := []
	for f in d.field if d.get("field") is Array else []:
		if f is Dictionary and f.get("id") is String and AiProfile.get_profile(f.id) != null and Career._num(f.get("pace")) and STYLES.has(f.get("style")) and Career._num(f.get("out")):
			field.append({"id": f.id, "pace": float(f.pace), "style": f.style, "times": _times(f.get("times")), "out": clampi(int(f.out), 0, DAYS), "why": str(f.get("why", "")), "late": f.get("late") is bool and f.late})
	var is_field := func(id) -> bool: return field.any(func(f): return f.id == id)
	if strips.size() != DAYS or field.size() != FIELD or not (d.get("class") is String) or not Ghost.CLASSES.has(d["class"]) or not d.get("stage") in ["morning", "track", "evening"] \
			or not ["start", "day", "best", "passes", "patches"].all(func(k): return Career._num(d.get(k))) or not (d.get("region") is String) or WorldData.region(d.region) == null or not (d.get("tune") is String):
		c.inventory.append_array(shelf)
		c.tools.assign(tools)
		return out
	var e := {}
	var ev: Dictionary = d.event if d.get("event") is Dictionary else {}
	if ev.get("kind") == "stranded" and is_field.call(ev.get("id")):
		e = {"kind": "stranded", "id": ev.id}
	elif ev.get("kind") == "breakdown" and KIND_OF.has(ev.get("slot")):
		e = {"kind": "breakdown", "slot": ev.slot, "grave": ev.get("grave") is bool and ev.grave, "kindness": ev.get("kindness") is bool and ev.kindness}
	out.on = true
	out.merge({"start": int(d.start), "region": d.region, "class": d["class"], "day": clampi(int(d.day), 1, DAYS), "stage": d.stage, "route": strips, "field": field, "mine": _times(d.get("mine")),
		"best": maxf(0.0, float(d.best)), "passes": maxi(0, int(d.passes)), "event": e, "home": {"inventory": shelf, "tools": tools},
		"kit": (d.kit if d.get("kit") is Array else []).filter(func(k): return k is String and KIT.has(k)), "patches": clampi(int(d.patches), 0, PATCHES),
		"water": d.get("water") is bool and d.water, "favour": d.favour if is_field.call(d.get("favour")) else "", "cold": d.get("cold") is bool and d.cold,
		"tune": d.tune, "laid": d.laid if KIND_OF.has(d.get("laid")) else "", "lined": d.get("lined") is bool and d.lined, "left": d.get("left") is bool and d.left,
		"said": (d.said if d.get("said") is Array else []).filter(func(s): return s is String)})
	if not out.has("off"):
		out["off"] = [int(d.start), int(d.start)]
	var story := DayEvents.clean(d.get("story"))
	if not story.is_empty():
		out["story"] = story
	return out
