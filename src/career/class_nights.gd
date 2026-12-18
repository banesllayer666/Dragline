class_name ClassNights
extends RefCounted
## Two nights a week the region's bracket is for one kind of car only: Classics, front-wheel drive, under 1,100 kg, or Street
## class. Which is known in advance, it changes from week to week, and it pays the full purse whatever you won lately: a reason to
## keep a second car, or to buy one. The others come in cars that fit, as quick as such a car is in that region.

## Off in the test suite, whose old tests race brackets on any night.
static var enabled := true

const DAYS: PackedStringArray = ["Tue", "Sat"]
const ORDER: PackedStringArray = ["street", "light", "classic", "front"]
## name, what fits, and the quickest and slowest usual time in the first region, seconds over 402 m; every region after it is
## `step` quicker.
const ALL := {
	"street": {"name": "Street class", "rule": "Up to 375 hp per tonne, nitrous counted.", "quick": 11.45, "slow": 12.9, "step": 0.2},
	"light": {"name": "Under 1,100 kg", "rule": "The car weighs under 1,100 kg as it races.", "quick": 11.3, "slow": 12.9, "step": 0.35},
	"classic": {"name": "Classics", "rule": "Only cars of the Classic kind.", "quick": 11.4, "slow": 13.0, "step": 0.35},
	"front": {"name": "Front-wheel drive", "rule": "Only cars that pull with the front wheels.", "quick": 11.8, "slow": 13.2, "step": 0.3},
}
const LIGHT_KG := 1100.0
## Drivers whose usual time on a normal night is known (AiDriver.typical_et, 402 m): a rival for a time drives the nearest one's car with
## its power changed to fit. test_class_nights checks these against the simulation.
const PACERS := [["rookie", 13.10], ["regular", 12.60], ["wildcard", 12.20], ["sharp", 11.90], ["hothead", 11.65], ["veteran", 11.48], ["pro", 11.32],
	["champ", 11.17], ["dusty_rhoades", 11.07], ["mina_kowalski", 10.94], ["sid_barlow", 10.82], ["hector_vail", 10.70], ["jolene_pratt", 10.58],
	["rex_calder", 10.46], ["ivy_santos", 10.35], ["aya_fujita", 10.23], ["taro_ishida", 10.12], ["yuki_nagano", 10.02], ["daisuke_ota", 9.92],
	["rina_kato", 9.82], ["sho_hayama", 9.73], ["mei_tanabe", 9.64], ["greta_vogt", 9.54], ["matteo_ricci", 9.46], ["sven_aalto", 9.38]]


## The class of the bracket on that day where you are, or "".
static func on_day(c: Career, day: int, region := "") -> String:
	if not enabled or c == null:
		return ""
	region = region if region != "" else c.world.region
	if not c.world.ladders.has(region):
		return ""  # not in the finals, not under the town
	var k := DAYS.find(Career.WEEKDAYS[(day - 1) % 7])
	if k < 0:
		return ""
	var week := (day - 1) / 7
	return ORDER[(week * 2 + k + week / 2) % ORDER.size()]


## Tonight's, at the venue (a strip of a region with a ladder), or "".
static func tonight(c: Career, v: Venue) -> String:
	return on_day(c, c.day, v.region) if c != null and v != null and v.legal else ""


static func title(id: String) -> String:
	return ALL[id].name if ALL.has(id) else ""


## Whether a car may race in the class.
static func fits(id: String, b: CarBuild) -> bool:
	match id:
		"classic":
			return b.model.category == "Classic"
		"front":
			return int(b.model.base_spec.drive) == 1
		"light":
			return b.to_spec(false).mass_kg < LIGHT_KG
		"street":
			return Ghost.car_class(b.to_spec(false)) == "Street"
	return true


## Why the car can't race in tonight's bracket, or "".
static func refusal(c: Career, b: CarBuild, v: Venue) -> String:
	var id := tonight(c, v)
	if id == "" or fits(id, b):
		return ""
	return "Tonight's bracket is for %s. %s" % [title(id).to_lower() if id != "street" else "Street class", advice(c, b, id)]


## What would fit: one of your own cars, how far yours is off, or a car to buy.
static func advice(c: Career, b: CarBuild, id: String) -> String:
	for d in c.cars:
		var other := CarSave.parse(d)
		if other != null and fits(id, other):
			return "Your %s fits: drive it tonight." % other.model.display_name
	var s := b.to_spec(false)
	if id == "light" and s.mass_kg < LIGHT_KG + 80.0:
		return "Yours weighs %d kg: take %d kg off, or bring a lighter car." % [roundi(s.mass_kg), ceili(s.mass_kg - LIGHT_KG + 1.0)]
	if id == "street":
		return "Yours has %d hp per tonne, and Street class goes up to %d. Take power off, or bring a weaker car." % [roundi(Ghost.power_index(s)), roundi(Ghost.STREET_MAX)]
	for o in c.car_offers:
		var used := CarSave.parse(o.car)
		if used != null and fits(id, used) and o.kind == "classified":
			return "A %s at Used cars would fit, for %s." % [used.model.display_name, Career.fmt_money(int(o.price))]
	var m := cheapest(id)
	return "A %s would fit, new at the dealership for %s." % [m.display_name, Career.fmt_money(Career.new_car_price(m))] if m != null else ""


## The cheapest car new at the dealership that fits the class as it comes.
static func cheapest(id: String) -> CarModel:
	var out: CarModel = null
	for m in models(id):
		if out == null or m.price < out.price:
			out = m
	return out


static var _models := {}


## Every car in the shops that fits the class as it leaves the factory, cheapest first.
static func models(id: String) -> Array:
	if not _models.has(id):
		var list := CarCatalog.all().filter(func(m): return not m.secret and fits(id, CarBuild.stock(m)))
		list.sort_custom(func(a, b): return a.price < b.price or (a.price == b.price and a.id < b.id))
		_models[id] = list
	return _models[id]


# --- who comes, and how quick -------------------------------------------------------------------------

## The usual time of the `i`-th of `n` drivers (0 = the slowest) in the class in that region.
static func time_of(id: String, region: String, i: int, n: int) -> float:
	var d: Dictionary = ALL[id]
	var steps := maxi(0, WorldData.region(region).number - 1) if WorldData.region(region) != null else 0
	var at := float(i) / maxf(1.0, n - 1)
	return lerpf(float(d.slow), float(d.quick), at) - float(d.step) * steps


## A driver as they come to a class night: in a car that fits, as quick as their place says. `usual`: their entrant any other night.
static func entrant(id: String, p: AiProfile, region: String, i: int, n: int, usual: Dictionary) -> Dictionary:
	var want := time_of(id, region, i, n)
	var near: Array = PACERS[0]
	for x in PACERS:
		if absf(float(x[1]) - want) < absf(float(near[1]) - want):
			near = x
	var pacer := AiProfile.get_profile(near[0])
	var who: AiProfile = usual.profile.duplicate()
	var list := models(id)
	who.car = list[clampi(roundi(float(i) / maxf(1.0, n - 1) * (list.size() - 1) + (absi(hash(p.id)) % 3 - 1)), 0, list.size() - 1)].id if not list.is_empty() else p.car
	who.parts = PackedStringArray()  # their tyres go with the car shown
	who.nos_from_gear = pacer.nos_from_gear
	var b := pacer.build()
	b.power_tweak = pacer.tweak * pow(float(near[1]) / want, 3.0)
	return {"name": usual.name, "is_human": false, "profile": who, "build": b}


## The field of a class night: the region's drivers (without your team) in cars that fit, strongest first. `you`: your entrant.
static func field(c: Career, id: String, region: String, you: Dictionary, usual: Callable) -> Array:
	var drivers := AiProfile.for_region(region).filter(func(p): return c.contract(p.id).is_empty())
	var out := []
	for i in drivers.size():
		out.push_front(entrant(id, drivers[i], region, i, drivers.size(), usual.call(drivers[i])))
	return [you] + out.slice(0, RaceEvent.MAX_ENTRANTS - 1)


# --- the calendar -------------------------------------------------------------------------------------

## The class nights of this week and the next that are still to come, from today: [{"day", "weekday", "class"}].
static func coming(c: Career, region := "") -> Array:
	var out := []
	if c == null:
		return out
	for d in range(c.day, c.day + 14 - (c.day - 1) % 7):
		var id := on_day(c, d, region)
		if id != "":
			out.append({"day": d, "weekday": Career.WEEKDAYS[(d - 1) % 7], "class": id})
	return out


## One line for the calendar: "Class nights at the strip pay the full purse. Tomorrow: Street class, Day 6: Classics."
static func line(c: Career) -> String:
	var parts := []
	for n in coming(c).slice(0, 3):
		var d := int(n.day)
		parts.append("Tonight: %s" % title(n.class) if d == c.day else ("Tomorrow: %s" % title(n.class) if d == c.day + 1 else "Day %d: %s" % [d, title(n.class)]))
	return "Class nights at the strip pay the full purse. %s." % ", ".join(parts) if not parts.is_empty() else ""
