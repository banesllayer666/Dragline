class_name DayEvents
extends RefCounted
## Things that just happen in a career: some mornings a card waits in the garage. It tells what happened, the player
## picks an answer, and the card says how it went. The events roll their own dice (Career.own_dice), so the rest of a
## career plays out the same whatever comes up, and reloading a save can't change how a choice turns out.

const CHANCE := 0.35
## Money at stake grows with what you have, within reason.
const MONEY_MIN := 100
const MONEY_MAX := 2500

## Off in the test suite, whose careers count every dollar.
static var enabled := true

## Moments of the career itself: told on the same card, never rolled.
const STORY: PackedStringArray = ["new_region", "champion", "black_card", "night_car"]

## id -> title, text ({n} = money, {name} = what it is about), icon (Icons), choices: [label, hint].
const ALL := {
	"break_in": {"icon": "police", "title": "Break-in", "text": "The back door is open and the till is empty. {n} is gone, and there are fresh tyre marks outside.",
		"choices": [["Call the police", "1 h of forms, the insurance pays half"], ["Follow the tracks", "3 h - all of it or nothing"]]},
	"barn_find": {"icon": "car", "title": "Barn find", "text": "A farmer says there is an old {name} under a tarp in his barn. He wants it gone.",
		"choices": [["Drive out there", "$100 and 2 h - it may be rust"], ["Not today", ""]]},
	"supplier_sale": {"icon": "offer", "title": "Supplier clearance", "text": "Your parts supplier is moving house. Everything new is 25 % off, today only.",
		"choices": [["Good to know", "new parts are cheaper today, in the speed shop and on the computer"]]},
	"bad_fuel": {"icon": "service", "title": "Bad fuel", "text": "The station down the road sold watered fuel all week. You filled up there.",
		"choices": [["Flush the system", "$120 and 1 h"], ["It'll be fine", "it might not be"]]},
	"mice": {"icon": "service", "title": "Mice", "text": "Something has been living under the hood. There are tooth marks on the ignition leads.",
		"choices": [["New leads", "$80 and half an hour"], ["They look all right", "maybe they are"]]},
	"big_crowd": {"icon": "race", "title": "Full grandstands", "text": "It's a holiday and everyone is coming out tonight. The promoters have raised the purses by half.",
		"choices": [["See you there", "tonight's prizes x1.5"]]},
	"power_cut": {"icon": "power", "title": "Power cut", "text": "The whole street is dark. The lift, the compressor and the coffee machine are all off.",
		"choices": [["Rent a generator", "$150"], ["Wait it out", "lose 4 h"]]},
	"new_region": {"icon": "travel", "title": "Nobody left here", "text": "You have beaten every one of them. They talk about you in {name} already: the road there is open.",
		"choices": [["On to the next", "the highway is in town"]]},
	"champion": {"icon": "trophy", "title": "Grand Finals champion", "text": "You won the Grand Finals. From a one-car garage in Harlan County to the quickest of them all: number one, everywhere.",
		"choices": [["Take it all in", "keep racing, or start New Game+ from the main menu"]]},
	"black_card": {"icon": "envelope", "title": "A black card", "text": "It was under your wiper this morning. No name on it, only a drawing of the storm drain behind the old mill and two words: after midnight.",
		"choices": [["Keep it to yourself", "the storm drain is on the town map at night"]]},
	"night_car": {"icon": "key", "title": "The keys", "text": "An envelope on the workbench, though the door was locked. A key without a badge, and a note: 'You beat all of us. Drive it only in the dark. - N.' Outside stands the Nocturne.",
		"choices": [["Take the keys", "it's under Your cars"]]},
	"tv_crew": {"icon": "friends", "title": "Local TV", "text": "A crew wants to film a real racing garage for the evening news.",
		"choices": [["Show them round", "2 h, good for your name"], ["No time", ""]]},
	"collector": {"icon": "car", "title": "A collector calls", "text": "Someone saw your {name} from the road and offers {n} for it, cash, more than it's worth.",
		"choices": [["Sell it", ""], ["It's not for sale", ""]]},
	"tax": {"icon": "career", "title": "Tax office", "text": "A letter: last year's books don't add up. They want {n}.",
		"choices": [["Pay it", ""], ["Argue", "2 h - nothing, or double"]]},
	"friend_loan": {"icon": "money", "title": "An old friend", "text": "A friend is short for an engine and asks for {n}. 'Back in five days, with half again on top.'",
		"choices": [["Lend it", "friends usually pay"], ["Sorry", ""]]},
	"cold_front": {"icon": "rain", "title": "Cold front", "text": "The air turned cold and dense overnight: engines will love it, tyres won't.",
		"choices": [["Adjust for it", "tonight: more power, less grip"]]},
	"fresh_prep": {"icon": "race", "title": "Fresh track", "text": "The strip crew worked all night. The surface is warm, sticky and dry.",
		"choices": [["Tonight, then", "tonight: best grip, no rain"]]},
	"crate": {"icon": "parts", "title": "Wrong address", "text": "A crate on the doorstep, no sender, no invoice. Inside: a {name}.",
		"choices": [["Keep it", "it goes to storage"], ["Send it back", "someone will hear about it"]]},
	"tip": {"icon": "money", "title": "A happy customer", "text": "A car you fixed just crossed the country without missing a beat. The owner left you {n}.",
		"choices": [["Nice", ""]]},
	"oil_spill": {"icon": "shop", "title": "Oil on the floor", "text": "A drum tipped over in the night and your car is standing in it.",
		"choices": [["Clean it all up", "1.5 h"], ["Just drive it out", "hard on the tyres"]]},
	"quiet_week": {"icon": "police", "title": "The police look away", "text": "There's a big game in town and every patrol car is there.",
		"choices": [["Useful", "street heat drops"]]},
}


## This morning's event, or {}.
static func roll(c: Career) -> Dictionary:
	if not enabled or c.over or c.day < 2:
		return {}
	var dice := c.own_dice("event")
	if dice.randf() >= CHANCE:
		return {}
	var can: Array = ALL.keys().filter(func(id): return _fits(id, c))
	if can.is_empty():
		return {}
	return make(can[dice.randi_range(0, can.size() - 1)], c)


static func _fits(id: String, c: Career) -> bool:
	if id == c.last_event or id in STORY:
		return false
	match id:
		"collector":
			return not c.cars.is_empty() and c.friend_stake.is_empty()
		"break_in", "tax":
			return c.money >= 400
		"friend_loan":
			return c.money >= 1000 and c.owed.is_empty()
		"quiet_week":
			return not c.world.heat.is_empty()
		"power_cut", "tv_crew":
			return c.hours_left >= 4.0
	return true


## Event `id` with its figures worked out.
static func make(id: String, c: Career) -> Dictionary:
	var dice := c.own_dice("event " + id)
	var e := {"id": id, "n": 0, "name": ""}
	match id:
		"break_in":
			e.n = _money(c, 0.08)
		"tax":
			e.n = _money(c, 0.05)
		"friend_loan":
			e.n = 300 if c.money < 5000 else 800
		"tip":
			e.n = dice.randi_range(4, 20) * 20
		"barn_find":
			var old := CarCatalog.all().filter(func(m): return m.category in ["Classic", "Muscle", "Truck"])
			var m: CarModel = old[dice.randi_range(0, old.size() - 1)]
			e.name = m.display_name
			e["model"] = m.id
		"collector":
			var at := dice.randi_range(0, c.cars.size() - 1)
			var b := CarSave.parse(c.cars[at])
			e.name = b.model.display_name
			e["car"] = at
			e.n = roundi(Career.car_value(b) * 1.1)
		"crate":
			var pool := c._market_parts()
			var p: Part = pool[dice.randi_range(0, pool.size() - 1)]
			e.name = p.display_name
			e["part"] = p.id
	return e


## Where the car the collector saw stands now, or -1. The list may have moved since (a car lost on a pink slip that night).
static func _collector_car(c: Career, e: Dictionary) -> int:
	var order := range(c.cars.size())
	order.push_front(int(e.car))
	for i in order:
		if i < c.cars.size() and c.cars[i].model == CarCatalog.id_for_name(e.name):
			var b := CarSave.parse(c.cars[i])
			if b != null and roundi(Career.car_value(b) * 1.1) == int(e.n):
				return i
	return -1


static func _money(c: Career, share: float) -> int:
	return clampi(roundi(c.money * share / 10.0) * 10, MONEY_MIN, MONEY_MAX)


static func text(e: Dictionary) -> String:
	return ALL[e.id].text.replace("{n}", Career.fmt_money(int(e.n))).replace("{name}", str(e.name))


## Why an answer can't be given now, or "". The last answer of an event is always possible.
static func refusal(c: Career, e: Dictionary, choice: int) -> String:
	var price: int = {"barn_find/0": 100, "bad_fuel/0": 120, "mice/0": 80, "power_cut/0": 150, "friend_loan/0": int(e.n), "tax/0": int(e.n)}.get("%s/%d" % [e.id, choice], 0)
	var hours: float = {"break_in/0": 1.0, "barn_find/0": 2.0, "bad_fuel/0": 1.0, "mice/0": 0.5, "tv_crew/0": 2.0, "oil_spill/0": 1.5}.get("%s/%d" % [e.id, choice], 0.0)
	if c.money < price:
		return "Not enough money"
	if hours > c.hours_left + 1e-6:
		return "Not enough hours left today"
	return ""


## Answers the career's event and returns how it went. The car being driven is `mine`.
static func answer(c: Career, choice: int, mine: CarBuild) -> String:
	var e := c.event
	if e.is_empty() or choice < 0 or choice >= ALL[e.id].choices.size():
		return ""
	var no := refusal(c, e, choice)
	if no != "":
		return no
	c.event = {}
	var dice := c.own_dice("answer %s" % e.id)
	var lucky := dice.randf()
	var title: String = ALL[e.id].title
	match "%s/%d" % [e.id, choice]:
		"break_in/0":
			c.use_hours(1.0)
			c.charge_forced(int(e.n), "Break-in")
			c.earn(int(e.n) / 2, "Insurance")
			return "The insurance pays %s. The police 'will be in touch'." % Career.fmt_money(int(e.n) / 2)
		"break_in/1":
			c.use_hours(minf(3.0, c.hours_left))
			if lucky < 0.5:
				return "You find the van, the money and two very apologetic teenagers. Nothing lost."
			c.charge_forced(int(e.n), "Break-in")
			return "The tracks end at the highway. %s gone." % Career.fmt_money(int(e.n))
		"barn_find/0":
			c.spend(100, "Trip to a barn")
			c.use_hours(2.0)
			if lucky < 0.35:
				return "The tarp holds the shape. Underneath there is only rust and a cat."
			var b := CarBuild.stock(CarCatalog.get_model(e.model))
			b.km = dice.randi_range(90, 220) * 1000
			b.origin = "junkyard"
			for slot in b.parts:
				b.wear[slot] = float(dice.randi_range(45, 85))
			var price := barn_price(b)
			c.car_offers.append({"kind": "junkyard", "price": price, "car": CarSave.to_dict(b, Livery.factory(dice.randi(), b.model.id)), "inspected": true})
			return "It's real, it's complete, and he only wants %s. It stands in the junkyard until tonight." % Career.fmt_money(price)
		"supplier_sale/0":
			c.sale = true
			return "You start a shopping list."
		"bad_fuel/0":
			c.spend(120, "Flushed the fuel system")
			c.use_hours(1.0)
			return "The old fuel looks like lemonade. The new fuel doesn't."
		"bad_fuel/1":
			return _hidden_fault(mine, "fuel_system", lucky < 0.6, dice)
		"mice/0":
			c.spend(80, "New ignition leads")
			c.use_hours(0.5)
			return "New leads, and a trap."
		"mice/1":
			return _hidden_fault(mine, "ignition", lucky < 0.6, dice)
		"big_crowd/0":
			c.purse_mult = 1.5
			return "Tonight's prizes are half as big again."
		"power_cut/0":
			c.spend(150, "Generator")
			return "It's loud, but everything works."
		"power_cut/1":
			c.use_hours(minf(4.0, c.hours_left))
			return "The lights come back after four hours."
		"tv_crew/0":
			c.use_hours(2.0)
			c.reputation = mini(100, c.reputation + 5)
			return "You're on just before the weather. Reputation +5."
		"new_region/0":
			return "Travel costs money and a day. The ladders start again there, and the prizes are bigger."
		"black_card/0":
			return "You burn the card. The place you won't forget."
		"night_car/0":
			return "There is no other one. Nobody will tell you who built it."
		"champion/0":
			return "And tomorrow somebody will want to beat you."
		"collector/0":
			var at := _collector_car(c, e)
			if at < 0:
				return "That car isn't in the garage any more."
			c.cars.remove_at(at)
			c.earn(int(e.n), "Sold the %s to a collector" % e.name)
			return "He counts out the notes and drives away smiling."
		"tax/0":
			c.spend(int(e.n), "Back taxes")
			return "Paid, stamped and forgotten."
		"tax/1":
			c.use_hours(minf(2.0, c.hours_left))
			if lucky < 0.45:
				return "It was their mistake. They almost apologise."
			c.charge_forced(int(e.n) * 2, "Back taxes and a penalty")
			return "It was not their mistake. With the penalty: %s." % Career.fmt_money(int(e.n) * 2)
		"friend_loan/0":
			c.spend(int(e.n), "Lent to a friend")
			# Whether they pay is decided now, and told on the day.
			c.owed = {"day": c.day + 5, "amount": roundi(int(e.n) * 1.5) if lucky < 0.8 else 0}
			return "'You won't regret it.' Day %d, then." % (c.day + 5)
		"cold_front/0":
			c.conditions.air_c = maxf(-5.0, c.conditions.air_c - 12.0)
			c.conditions.track_c = maxf(0.0, c.conditions.track_c - 12.0)
			return "Tonight: " + c.conditions.summary()
		"fresh_prep/0":
			c.conditions.track_c = 38.0
			c.conditions.wet = false
			return "Tonight: " + c.conditions.summary()
		"crate/0":
			c.inventory.append(Career.make_item(e.part, float(dice.randi_range(0, 30)), ""))
			return "Finders keepers. It's in storage."
		"crate/1":
			c.reputation = mini(100, c.reputation + 3)
			return "Word gets round that you're straight. Reputation +3."
		"tip/0":
			c.earn(int(e.n), "A happy customer")
			return "That's going on the wall."
		"oil_spill/0":
			c.use_hours(1.5)
			return "You could eat off this floor now."
		"oil_spill/1":
			mine.wear["tyres"] = minf(100.0, float(mine.wear.get("tyres", 0.0)) + 15.0)
			return "It slides out sideways. The tyres have aged a season (+15 % wear)."
		"quiet_week/0":
			for i in 3:
				c.world.decay_heat()
			return "Nobody is watching the back roads tonight."
	return "%s: you leave it at that." % title


## What the farmer wants for the car in his barn: a bargain (BARN_SHARE of its worth) to anyone who wants to race it,
## but never so little that repairing it and selling it on at the stand pays more than the same hours of work
## (Repair.restore, Career.HOUR_PAY).
const BARN_SHARE := 0.65


static func barn_price(b: CarBuild) -> int:
	var r := Repair.restore(b)
	return maxi(roundi(Career.car_value(b) * BARN_SHARE), int(r.sell) - int(r.money) - roundi(float(r.hours) * Career.HOUR_PAY) + 1)


## Half the trouble with a gamble is not knowing: a fault goes in undiagnosed, and the card only says it runs.
static func _hidden_fault(b: CarBuild, slot: String, bad: bool, dice: RandomNumberGenerator) -> String:
	var options := FaultCatalog.for_slot(slot).filter(func(f): return not b.has_fault(f.id))
	if bad and b.parts.has(slot) and not options.is_empty():
		b.add_fault(options[dice.randi_range(0, options.size() - 1)].id, snappedf(dice.randf_range(FaultModel.AT_MIN_M, FaultModel.AT_MAX_M), 1.0))
	return "It starts, at least. Time will tell."


## A saved event that still makes sense, or {}.
static func clean(e) -> Dictionary:
	if not (e is Dictionary) or not ALL.has(e.get("id")) or not Career._num(e.get("n")) or not (e.get("name") is String):
		return {}
	var out := {"id": e.id, "n": maxi(0, int(e.n)), "name": e.name}
	match e.id:
		"barn_find":
			if CarCatalog.get_model(e.get("model")) == null:
				return {}
			out["model"] = e.model
		"collector":
			if not Career._num(e.get("car")):
				return {}
			out["car"] = maxi(0, int(e.car))
		"crate":
			if not (e.get("part") is String) or PartCatalog.get_part(e.part) == null:
				return {}
			out["part"] = e.part
	return out
