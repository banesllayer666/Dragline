class_name Under
extends RefCounted
## The Undermarket: an illegal meet in the storm drains under the town. It is on no map until enough street races are won;
## then somebody leaves a black card. It opens after midnight, has parts no strip lets through, cars without papers and
## a man who makes trouble with the police go away. Its races start with a flag, one special event a night.

const REGION := "under"
const STREET_WINS := 6
## Parts on the table and cars in the corner each night.
const PARTS := 3
const CARS := 2
const HOT_PRICE := 0.42
## A dealer asks no questions about a car without papers, and pays accordingly.
const HOT_SELL_RATE := 0.3
const PAPERS_RATE := 0.2
const HEAT_FEE := 300
const IMPOUND_FEE := 1500
## The special race of the night, in turn.
const SPECIALS: PackedStringArray = ["shark_tank", "cash_days", "speed_run"]
const SPECIAL_TEXT := {
	"shark_tank": ["Shark tank", "Four cars, one drain, nobody lifts. The winner takes the pot."],
	"cash_days": ["Cash days", "Eight cars, lose and you're out. Only the winner is paid."],
	"speed_run": ["Speed run", "805 metres alone in the Long Tunnel, two tries. Paid by top speed."]}
## Speed run: from this many mph, this much.
const SPEEDS := [[260, 1200], [305, 3500], [370, 8000]]
const SPEED_TRIES := 2


static func is_open(c: Career) -> bool:
	return c != null and c.world.found_under and (c.midnight or Career.any_hour)


## Every morning: the black card when the street knows your name, and the car when everyone down there is beaten.
static func morning(c: Career) -> void:
	if not c.event.is_empty() and c.event.id in DayEvents.STORY:
		return
	if not c.world.found_under and c.world.street_wins >= STREET_WINS and c.world.unlocked.size() > 1:
		c.world.found_under = true
		c.event = {"id": "black_card", "n": 0, "name": ""}
	elif c.world.found_under and not c.world.night_car and c.has_free_bay() and c.world.left_in(REGION).is_empty():
		c.world.night_car = true
		var b := CarBuild.brand_new(CarCatalog.get_model("nocturne"))
		c.cars.append(CarSave.to_dict(b, night_paint()))
		c._log("The Nocturne is yours", 0)
		c.event = {"id": "night_car", "n": 0, "name": ""}


static func night_paint() -> Livery:
	var l := Livery.factory(0, "nocturne")
	l.body = "141018"
	l.roof = "2a2a30"
	l.stripe_color = "6a6a74"
	return l


static func special(c: Career) -> String:
	return SPECIALS[c.day % SPECIALS.size()]


static func special_venue(kind: String) -> String:
	return "long_tunnel" if kind == "speed_run" else "storm_drain"


static func speed_prize(mph: float) -> int:
	var out := 0
	for s in SPEEDS:
		if Units.kmh(mph) >= float(s[0]):
			out = s[1]
	return out


## Why a strip turns the car away, or "".
static func strip_refusal(b: CarBuild, street := true) -> String:
	for slot in b.parts:
		if b.parts[slot].black:
			return "The strip checks every car: take the %s off first" % b.parts[slot].display_name
	var banned := banned_part(b)
	if banned != null:
		return ("Legal strips don't allow %s. Take it off, or race on the street" if street else "Legal strips don't allow %s. Take it off first") % banned.display_name.to_lower()
	if b.origin == "hot":
		return "The strip checks papers, and this car has none"
	return Chassis.strip_refusal(b, street)


## The part that a legal strip's rules forbid although any shop sells it, or null.
static func banned_part(b: CarBuild) -> Part:
	for slot in b.parts:
		if b.parts[slot].effects.get("strip_banned", false):
			return b.parts[slot]
	return null


## Tonight's parts: {"part", "price", "key"}.
static func parts(c: Career) -> Array[Dictionary]:
	var dice := c.own_dice("black parts")
	var pool := PartCatalog.black()
	var out: Array[Dictionary] = []
	while out.size() < PARTS and not pool.is_empty():
		var p: Part = pool.pop_at(dice.randi_range(0, pool.size() - 1))
		out.append({"part": p.id, "price": roundi(p.price * dice.randf_range(0.9, 1.15) / 50.0) * 50, "key": "part " + p.id})
	return out


## Tonight's cars without papers: {"car", "price", "key"}.
static func cars(c: Career) -> Array[Dictionary]:
	var dice := c.own_dice("hot cars")
	var pool := CarCatalog.all().filter(func(m): return m.price >= 12000)
	var out: Array[Dictionary] = []
	for i in CARS:
		var m: CarModel = pool.pop_at(dice.randi_range(0, pool.size() - 1))
		var b := CarBuild.stock(m)
		b.origin = "hot"
		b.km = dice.randi_range(5, 60) * 1000
		for slot in b.parts:
			b.wear[slot] = float(dice.randi_range(5, 35))
		out.append({"car": CarSave.to_dict(b, Livery.factory(dice.randi(), m.id)), "price": roundi(Career.car_value(b) * HOT_PRICE / 50.0) * 50, "key": "car %d" % i})
	return out


static func _closed(c: Career) -> String:
	if not is_open(c):
		return "Nobody is there before midnight"
	if not c.night.is_empty() or not c.friend_stake.is_empty():
		return "Finish what is at stake first"
	return ""


static func buy_part(c: Career, i: int) -> String:
	var no := _closed(c)
	var list := parts(c)
	if no != "" or i < 0 or i >= list.size() or c.market_sold.has(list[i].key):
		return no if no != "" else "It's gone"
	if not c.spend(int(list[i].price), "Bought a part under the counter"):
		return "Not enough money"
	c.market_sold.append(list[i].key)
	c.inventory.append(Career.make_item(list[i].part, 0.0, ""))
	return ""


static func buy_car(c: Career, i: int) -> String:
	var no := _closed(c)
	var list := cars(c)
	if no != "" or i < 0 or i >= list.size() or c.market_sold.has(list[i].key):
		return no if no != "" else "It's gone"
	if not c.has_free_bay():
		return "No free garage place for it"
	if not c.spend(int(list[i].price), "Bought a car without papers"):
		return "Not enough money"
	c.market_sold.append(list[i].key)
	c.cars.append(list[i].car)
	return ""


# --- the Fixer -----------------------------------------------------------------------------

static func heat_fee(c: Career) -> int:
	return HEAT_FEE * WorldData.region(c.world.region).number


## The police forget every street of the region you live in.
static func clear_heat(c: Career) -> String:
	var no := _closed(c)
	if no != "":
		return no
	var hot := WorldData.venues_in(c.world.region).filter(func(v): return c.world.heat_at(v.id) > 0.0)
	if hot.is_empty():
		return "The police aren't looking for you"
	if not c.spend(heat_fee(c), "Police: the Fixer"):
		return "Not enough money"
	for v in hot:
		c.world.heat.erase(v.id)
	return ""


static func free_car(c: Career) -> String:
	var no := _closed(c)
	if no != "":
		return no
	if not c.impounded():
		return "Your car isn't with the police"
	if not c.spend(IMPOUND_FEE, "Police: the Fixer"):
		return "Not enough money"
	c.world.impound_until = 0
	return ""


## Papers cost PAPERS_RATE of what the car is worth (or of its model's price, if more): with the hot price that is more
## than a dealer pays for it afterwards (Career.CAR_SELL_RATE), so papers never turn a hot car into money.
static func papers_fee(b: CarBuild) -> int:
	return roundi(maxf(b.model.price, Career.car_value(b)) * PAPERS_RATE / 50.0) * 50


## Papers for the car you drive: then it may race at a strip and sells like any other.
static func make_papers(c: Career, b: CarBuild) -> String:
	var no := _closed(c)
	if no != "":
		return no
	if b.origin != "hot":
		return "Its papers are in order"
	if not c.spend(papers_fee(b), "Papers for the " + b.model.display_name):
		return "Not enough money"
	b.origin = "papered"  # it races and sells like any other, but buyers at a stand see its history (Land.PAPERED_RATE)
	return ""
