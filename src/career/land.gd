class_name Land
extends RefCounted
## The plot next to the garage (Career.land): bought once, then a car stand and a parts shop are built on it. Cars and parts
## put up for sale there find buyers over the days. The rules and numbers: docs/superpowers/specs/2026-12-18-land-stand-shop-design.md.
##
## Career.land: {} while it isn't yours; then {"stand": day it opens (-1 = not built), "shop": the same, "cars": [car listing],
## "parts": [part listing], "next": the next listing id, "sold": [{"day", "what", "price"}, ...] the last few sales}.
## A car listing: {"id", "car" (CarSave data), "price", "since" (day), "offer" (what a buyer offers today, 0 = nobody)}.
## A part listing: an inventory item (Career.make_item) with "id", "price" and "since".
## A car or a part is always in exactly one place: the garage (Career.cars), storage (Career.inventory) or here.

const PRICE := 6000
const BUILD := {"stand": {"price": 3000, "days": 3}, "shop": {"price": 2500, "days": 2}}
## A week, with the other bills on Sunday night.
const UPKEEP := {"land": 25, "stand": 60, "shop": 45}
const STAND_PLACES := 3
const SHELVES := 8
const SOLD_KEEP := 8
const MIN_PRICE := 50
const MAX_PRICE := 2000000

## Car buyers: the chance a day of one who pays, at an asking price of what the car is worth, before demand and condition.
const CAR_BASE := 0.22
## Asking × what it is worth at which nobody pays the price any more (offers still come now and then).
const CAR_TOP := 1.25
## Below what it is worth buyers come quicker, up to this many times.
const CHEAP_MAX := 2.0
## Over this share of its worth a buyer may offer less instead: how often, and from what to what share of its worth.
const HAGGLE_FROM := 0.95
const HAGGLE := 0.45
const OFFER := [0.85, 0.98]
## Asking too much: somebody still comes with a low offer, this share of the time a buyer would.
const LOWBALL := 0.25
const LOWBALL_OFFER := [0.78, 0.9]
## Saturdays and Sundays bring more people.
const WEEKEND := 1.3

## Part buyers: the chance a day for each part, and what they think a part is worth: × its new price in its line, less its wear.
const PART_BASE := 0.18
const PART_FAIR := 0.65
const PART_TOP := 1.15
## A part with a fault is worth this share to a buyer (they check it).
const FAULTY := 0.4

## Rebuilding a part on the shop's bench: × its new price in its line for every 100 % of wear, plus a look over it that
## finds and fixes its faults; it comes out like this; the hours × its fitting hours for every 100 % of wear.
## A rebuild on the bench brings a part back to nearly new and finds its faults: never cheaper or quicker than the
## same wear repaired in the workshop (Repair.price, Repair.hours), and at least REBUILD_SHARE of the part by its wear
## + REBUILD_CHECK, REBUILD_HOURS of its fitting by its wear. Keeps junk rebuilt and sold at about a wage (test_land_economy).
const REBUILD_SHARE := 0.4
const REBUILD_CHECK := 0.05
const REBUILD_HOURS := 1.5
const REBUILT_WEAR := 5.0
const FAULT_HOURS := 1.0


# --- the land and what is built on it -------------------------------------------------------

static func owned(c: Career) -> bool:
	return c != null and not c.land.is_empty()


## Whether the stand ("stand") or the shop ("shop") is built and open.
static func is_open(c: Career, what: String) -> bool:
	return owned(c) and int(c.land.get(what, -1)) >= 0 and int(c.land[what]) <= c.day


## Built but not finished yet.
static func building(c: Career, what: String) -> bool:
	return owned(c) and int(c.land.get(what, -1)) > c.day


static func _closed(c: Career) -> String:
	if c == null:
		return "Career only"
	if c.over:
		return "Career over"
	if c.on_road():
		return "You are away on Road Week"
	return ""


static func buy(c: Career) -> String:
	var why := _closed(c)
	if why != "":
		return why
	if owned(c):
		return "The land is yours already"
	if not c.spend(PRICE, "Land next to the garage"):
		return "Not enough money: the land costs %s" % Career.fmt_money(PRICE)
	c.land = {"stand": -1, "shop": -1, "cars": [], "parts": [], "next": 1, "sold": []}
	return ""


## Builds the stand or the shop: paid now, open in a few days.
static func build(c: Career, what: String) -> String:
	var why := _closed(c)
	if why != "":
		return why
	if not BUILD.has(what):
		return "Nothing like that can be built"
	if not owned(c):
		return "Buy the land first"
	if int(c.land[what]) >= 0:
		return "It is built already"
	if not c.spend(int(BUILD[what].price), "Car stand built on your land" if what == "stand" else "Parts shop built on your land"):
		return "Not enough money"
	c.land[what] = c.day + int(BUILD[what].days)
	return ""


## The week's upkeep of the land and what is on it (with the other bills).
static func upkeep(c: Career) -> int:
	if not owned(c):
		return 0
	var total: int = UPKEEP.land
	for what in BUILD:
		if int(c.land[what]) >= 0:
			total += int(UPKEEP[what])
	return total


## What the garage tag says about it.
static func hint(c: Career) -> String:
	if not owned(c):
		return "The empty lot next door: for sale, %s" % Career.fmt_money(PRICE)
	var said: Array[String] = []
	if is_open(c, "stand"):
		said.append("%d of %d cars on the stand" % [c.land.cars.size(), STAND_PLACES])
	if is_open(c, "shop"):
		said.append("%d parts on the shelves" % c.land.parts.size())
	if said.is_empty():
		return "Your land: build a car stand or a parts shop" if not (building(c, "stand") or building(c, "shop")) else "Your land: the builders are at work"
	return "Your land: %s" % ", ".join(said)


# --- the morning: builders, buyers -----------------------------------------------------------

## A new day: what was built opens, yesterday's offers are gone, and buyers come.
static func morning(c: Career) -> void:
	if not owned(c):
		return
	for what in BUILD:
		if int(c.land[what]) == c.day:
			c._log("Your car stand is open" if what == "stand" else "Your parts shop is open", 0)
	var dice := c.own_dice("land")
	for l in c.land.cars.duplicate():
		l.offer = 0
		if not is_open(c, "stand"):
			continue
		var fair := car_fair(l.car)
		var ratio := float(l.price) / fair
		var roll := dice.randf()
		if roll < car_chance(c, l):
			if ratio > HAGGLE_FROM and dice.randf() < HAGGLE and not c.on_road():
				_offered(c, l, _offer(fair, OFFER, dice, int(l.price)))
			else:
				_sold_car(c, l, int(l.price))
		elif ratio >= CAR_TOP and not c.on_road() and roll < CAR_BASE * _people(c) * LOWBALL:
			_offered(c, l, _offer(fair, LOWBALL_OFFER, dice, int(l.price)))
	for l in c.land.parts.duplicate():
		if is_open(c, "shop") and dice.randf() < part_chance(c, l):
			c.land.parts.erase(l)
			c.earn(int(l.price), "Sold at your shop: %s" % _part_name(l))
			_remember(c, _part_name(l), int(l.price))


## A buyer at the stand offers less: it waits there today, and the morning says so.
static func _offered(c: Career, l: Dictionary, offer: int) -> void:
	l.offer = offer
	c._log("A buyer offers %s for your %s at the stand" % [Career.fmt_money(offer), _car_name(l.car)], 0)


static func _car_name(car: Dictionary) -> String:
	var m := CarCatalog.get_model(str(car.get("model", "")))
	return m.display_name if m != null else "car"


static func _offer(fair: float, span: Array, dice: RandomNumberGenerator, asking: int) -> int:
	return clampi(roundi(fair * dice.randf_range(span[0], span[1]) / 50.0) * 50, MIN_PRICE, maxi(MIN_PRICE, asking - 50))


static func _remember(c: Career, what: String, price: int) -> void:
	c.land.sold.append({"day": c.day, "what": what, "price": price})
	if c.land.sold.size() > SOLD_KEEP:
		c.land.sold = c.land.sold.slice(c.land.sold.size() - SOLD_KEEP)


## More people on a weekend and for a garage people talk about.
static func _people(c: Career) -> float:
	return (WEEKEND if c.weekday() in ["Sat", "Sun"] else 1.0) * (1.0 + c.reputation / 200.0)


## × buyers for the asking price as a share of the worth: 1 at the worth, none at `top`, more below.
static func price_factor(ratio: float, top: float) -> float:
	return clampf((top - ratio) / (top - 1.0), 0.0, CHEAP_MAX)


# --- the car stand ------------------------------------------------------------------------------

## What buyers think a car is worth: what it is worth (Career.car_value).
static func car_fair(car: Dictionary) -> float:
	var b := CarSave.parse(car)
	return maxf(1.0, float(Career.car_value(b))) if b != null else 1.0


## The chance a day that a buyer comes for this car (and pays, or offers less).
static func car_chance(c: Career, l: Dictionary) -> float:
	var b := CarSave.parse(l.car)
	if b == null:
		return 0.0
	var worn := 0.0
	for slot in b.parts:
		worn += float(b.wear.get(slot, 0.0)) / maxf(1.0, b.parts.size())
	var condition := 0.6 + 0.4 * (1.0 - worn / 100.0)
	# Cheap cars have more buyers than supercars.
	var demand := clampf(sqrt(Career.MARKET_COMMON_PRICE / maxf(1.0, b.model.price)), 0.45, 1.0)
	return clampf(CAR_BASE * demand * condition * _people(c) * price_factor(float(l.price) / car_fair(l.car), CAR_TOP), 0.0, 0.9)


static func car_listing(c: Career, id: int) -> Dictionary:
	for l in c.land.get("cars", []):
		if int(l.id) == id:
			return l
	return {}


## Puts stored car `i` (Career.cars) on the stand at `price`. It leaves the garage.
static func list_car(c: Career, i: int, price: int) -> String:
	var why := _closed(c)
	if why != "":
		return why
	if not is_open(c, "stand"):
		return "Build a car stand on your land first" if not building(c, "stand") else "The stand isn't finished yet"
	if i < 0 or i >= c.cars.size():
		return "No such car"
	if c.land.cars.size() >= STAND_PLACES:
		return "The stand is full (%d cars)" % STAND_PLACES
	var b := CarSave.parse(c.cars[i])
	if b == null:
		return "No such car"
	if c.cars[i].get("apart", false):
		return "That car is still in pieces"
	if b.origin == "hot":
		return "A car without papers can't be sold in the open"
	if price < MIN_PRICE or price > MAX_PRICE:
		return "Ask between %s and %s" % [Career.fmt_money(MIN_PRICE), Career.fmt_money(MAX_PRICE)]
	var car: Dictionary = c.cars[i]
	c.cars.remove_at(i)
	c.land.cars.append({"id": int(c.land.next), "car": car, "price": price, "since": c.day, "offer": 0})
	c.land.next = int(c.land.next) + 1
	return ""


## Takes a car off the stand and back into the garage.
static func unlist_car(c: Career, id: int) -> String:
	var l := car_listing(c, id)
	if l.is_empty():
		return "That car isn't on the stand"
	if c.over:
		return "Career over"
	if not c.has_free_bay():
		return "No free garage place for it"
	c.land.cars.erase(l)
	c.cars.append(l.car)
	return ""


static func price_car(c: Career, id: int, price: int) -> String:
	var l := car_listing(c, id)
	if l.is_empty():
		return "That car isn't on the stand"
	if price < MIN_PRICE or price > MAX_PRICE:
		return "Ask between %s and %s" % [Career.fmt_money(MIN_PRICE), Career.fmt_money(MAX_PRICE)]
	l.price = price
	return ""


## Takes today's offer for a car on the stand.
static func accept_offer(c: Career, id: int) -> String:
	var l := car_listing(c, id)
	if l.is_empty():
		return "That car isn't on the stand"
	if int(l.offer) <= 0:
		return "Nobody is offering anything for it today"
	if c.over:
		return "Career over"
	_sold_car(c, l, int(l.offer))
	return ""


static func decline_offer(c: Career, id: int) -> String:
	var l := car_listing(c, id)
	if l.is_empty() or int(l.offer) <= 0:
		return "Nobody is offering anything for it today"
	l.offer = 0
	return ""


## The one way a car leaves the stand sold: off the stand, money in, written down.
static func _sold_car(c: Career, l: Dictionary, price: int) -> void:
	if not c.land.cars.has(l):
		return  # sold already: never twice
	c.land.cars.erase(l)
	var name := _car_name(l.car)
	c.earn(price, "Sold at your stand: %s" % name)
	_remember(c, name, price)


## The first car on the stand back in the garage (the last car you drove is gone and the career needs one), or {}.
static func recall_first(c: Career) -> Dictionary:
	if not owned(c) or c.land.cars.is_empty():
		return {}
	var l: Dictionary = c.land.cars.pop_front()
	return l.car


# --- the parts shop ------------------------------------------------------------------------------

static func _part_name(item: Dictionary) -> String:
	var p := PartCatalog.get_part(str(item.part))
	return PartLine.part_name(p, item.get("line")) if p != null else "part"


## What buyers think a part is worth: its new price in its line × PART_FAIR, less its wear; much less with a fault.
static func part_fair(item: Dictionary) -> float:
	var p := PartCatalog.get_part(str(item.part))
	if p == null or p.price <= 0:
		return 1.0
	var faulty: bool = str(item.get("fault", "")) != "" or not item.get("also", []).is_empty()
	return maxf(1.0, PartLine.price(p, item.get("line")) * PART_FAIR * (1.0 - clampf(float(item.wear), 0.0, 100.0) / 100.0) * (FAULTY if faulty else 1.0))


static func part_chance(c: Career, l: Dictionary) -> float:
	return clampf(PART_BASE * _people(c) * price_factor(float(l.price) / part_fair(l), PART_TOP), 0.0, 0.9)


static func part_listing(c: Career, id: int) -> Dictionary:
	for l in c.land.get("parts", []):
		if int(l.id) == id:
			return l
	return {}


## Puts storage item `i` (Career.inventory) on a shelf at `price`.
static func list_part(c: Career, i: int, price: int) -> String:
	var why := _closed(c)
	if why != "":
		return why
	if not is_open(c, "shop"):
		return "Build a parts shop on your land first" if not building(c, "shop") else "The shop isn't finished yet"
	if i < 0 or i >= c.inventory.size():
		return "No such part"
	if c.land.parts.size() >= SHELVES:
		return "The shelves are full (%d parts)" % SHELVES
	var p := PartCatalog.get_part(str(c.inventory[i].part))
	if p == null or p.price <= 0:
		return "Nobody pays for a factory part: the dealer scraps it"
	if price < MIN_PRICE or price > MAX_PRICE:
		return "Ask between %s and %s" % [Career.fmt_money(MIN_PRICE), Career.fmt_money(MAX_PRICE)]
	var l: Dictionary = c.inventory[i].duplicate(true)
	c.inventory.remove_at(i)
	l["id"] = int(c.land.next)
	l["price"] = price
	l["since"] = c.day
	c.land.parts.append(l)
	c.land.next = int(c.land.next) + 1
	return ""


static func unlist_part(c: Career, id: int) -> String:
	var l := part_listing(c, id)
	if l.is_empty():
		return "That part isn't on the shelves"
	c.land.parts.erase(l)
	c.inventory.append(Career.clean_item(l))
	return ""


static func price_part(c: Career, id: int, price: int) -> String:
	var l := part_listing(c, id)
	if l.is_empty():
		return "That part isn't on the shelves"
	if price < MIN_PRICE or price > MAX_PRICE:
		return "Ask between %s and %s" % [Career.fmt_money(MIN_PRICE), Career.fmt_money(MAX_PRICE)]
	l.price = price
	return ""


## What a rebuild of a storage item costs: [money, hours].
static func rebuild_cost(item: Dictionary) -> Array:
	var p := PartCatalog.get_part(str(item.part))
	if p == null or p.price <= 0:
		return [0, 0.0]
	var wear := clampf(float(item.wear), 0.0, 100.0)
	var faulty: bool = str(item.get("fault", "")) != "" or not (item.get("also", []) as Array).is_empty()
	var line_price := float(PartLine.price(p, item.get("line")))
	var bench := line_price * (REBUILD_SHARE * wear / 100.0 + REBUILD_CHECK)
	var shop := float(Repair.price(p, item.get("line"), wear)) + (line_price * REBUILD_CHECK if faulty else 0.0)
	var hours := maxf(p.install_hours * REBUILD_HOURS * wear / 100.0, Repair.hours(p, wear) + (FAULT_HOURS if faulty else 0.0))
	return [maxi(10, ceili(maxf(bench, shop) / 5.0) * 5), maxf(0.5, snappedf(hours, 0.5))]


## Rebuilds storage item `i` on the shop's bench: like new (REBUILT_WEAR), its faults found and fixed. Today's hours.
static func rebuild(c: Career, i: int) -> String:
	var why := _closed(c)
	if why != "":
		return why
	if not is_open(c, "shop"):
		return "The bench is in the parts shop: build it first"
	if i < 0 or i >= c.inventory.size():
		return "No such part"
	var item: Dictionary = c.inventory[i]
	var p := PartCatalog.get_part(str(item.part))
	if p == null or p.price <= 0:
		return "A factory part isn't worth rebuilding"
	if float(item.wear) <= REBUILT_WEAR and str(item.fault) == "" and item.get("also", []).is_empty():
		return "It is as good as it gets"
	var cost: Array = rebuild_cost(item)
	if float(cost[1]) > c.hours_left + 1e-6:
		return "Not enough hours left today: it takes %.1f h and you have %.1f" % [cost[1], c.hours_left]
	if not c.spend(int(cost[0]), "Shop rebuild: %s" % _part_name(item)):
		return "Not enough money"
	c.use_hours(float(cost[1]))
	item.wear = minf(float(item.wear), REBUILT_WEAR)
	item.fault = ""
	item.erase("also")
	return ""


## Takes an upgrade off car `b` for the shop: it goes to storage with its wear and faults. A place that can't be empty gets a
## new factory part (paid). Hours as for fitting; long work runs into tomorrow and leaves the car in pieces.
static func strip(c: Career, b: CarBuild, slot: String) -> String:
	var why := _closed(c)
	if why != "":
		return why
	var part: Part = b.parts.get(slot)
	if part == null:
		return "Nothing fitted there"
	if part.price <= 0 or b.model.stock_parts.get(slot) == part.id:
		return "That is the factory part: it's worth nothing to a buyer"
	var cost := strip_cost(c, b, slot)
	if c.hours_left <= 0.0:
		return "No hours left today"
	if not c.can_afford(int(cost[0])):
		return "Not enough money for the factory part"
	var faults := []
	for f in b.faults:
		var flt := FaultCatalog.get_fault(f.id)
		if flt != null and flt.slot == slot:
			faults.append(f.id)
	var item := Career.make_item(part.id, float(b.wear.get(slot, 0.0)), faults[0] if not faults.is_empty() else "", b.line_of(slot), faults.slice(1))
	if CarBuild.OPTIONAL_SLOTS.has(slot):
		b.remove(slot)
	else:
		var stock := PartCatalog.get_part(str(b.model.stock_parts.get(slot, "")))
		if stock == null or b.install(stock) != "":
			return "There is no factory part for it"
		b.replace_part(slot)
	c.inventory.append(item)
	if int(cost[0]) > 0:
		c.spend(int(cost[0]), "Bought a factory part for the %s" % PartText.slot(slot).to_lower())
	c.use_hours_spanning(float(cost[1]))
	if c.carry_hours > 0.0:
		b.apart = true
	return ""


## [money, hours] to take an upgrade off for the shop.
static func strip_cost(c: Career, b: CarBuild, slot: String) -> Array:
	var part: Part = b.parts.get(slot)
	if part == null:
		return [0, 0.0]
	if CarBuild.OPTIONAL_SLOTS.has(slot):
		return [0, c.fit_hours(part) * 0.5]
	return [Career.stock_part_cost(b.model), c.fit_hours(part)]


## Upgrades on car `b` that could go to the shop: [slot, ...].
static func strippable(b: CarBuild) -> Array:
	return b.parts.keys().filter(func(s): return b.parts[s].price > 0 and b.model.stock_parts.get(s) != b.parts[s].id and s != "frame")


# --- saves ---------------------------------------------------------------------------------------

## The land out of a save, with everything that can't be used left out; {} when it isn't yours.
static func clean(d) -> Dictionary:
	if not (d is Dictionary) or d.is_empty():
		return {}
	var out := {"stand": -1, "shop": -1, "cars": [], "parts": [], "next": 1, "sold": []}
	for what in BUILD:
		if Career._num(d.get(what)):
			out[what] = maxi(-1, int(d[what]))
	var ids := {}
	for l in d.cars if d.get("cars") is Array else []:
		if out.cars.size() >= STAND_PLACES or out.stand < 0 or not (l is Dictionary) or not Career._num(l.get("id")) or ids.has(int(l.id)):
			continue
		var car := Career.clean_car(l.get("car"))
		if car.is_empty() or not Career._num(l.get("price")):
			continue
		ids[int(l.id)] = true
		var price := clampi(int(l.price), MIN_PRICE, MAX_PRICE)
		out.cars.append({"id": int(l.id), "car": car, "price": price, "since": int(l.since) if Career._num(l.get("since")) else 1,
			"offer": clampi(int(l.offer), 0, price) if Career._num(l.get("offer")) else 0})
	for l in d.parts if d.get("parts") is Array else []:
		if out.parts.size() >= SHELVES or out.shop < 0 or not (l is Dictionary) or not Career._num(l.get("id")) or ids.has(int(l.id)):
			continue
		var item := Career.clean_item(l)
		if item.is_empty() or not Career._num(l.get("price")) or PartCatalog.get_part(item.part).price <= 0:
			continue
		ids[int(l.id)] = true
		item["id"] = int(l.id)
		item["price"] = clampi(int(l.price), MIN_PRICE, MAX_PRICE)
		item["since"] = int(l.since) if Career._num(l.get("since")) else 1
		out.parts.append(item)
	var top := 0
	for id in ids:
		top = maxi(top, id)
	out.next = maxi(top + 1, int(d.next) if Career._num(d.get("next")) else 1)
	for s in d.sold if d.get("sold") is Array else []:
		if s is Dictionary and Career._num(s.get("day")) and s.get("what") is String and Career._num(s.get("price")) and out.sold.size() < SOLD_KEEP:
			out.sold.append({"day": int(s.day), "what": s.what, "price": maxi(0, int(s.price))})
	return out
