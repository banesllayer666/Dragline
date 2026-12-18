class_name Challenges
extends RefCounted
## Things people dare you to do: three at a time, each with a reward and some days to do it in. Races and paid jobs are
## looked at as facts; a challenge counts the ones that fit.

const ACTIVE := 3

## Off in the test suite, whose careers count every dollar.
static var enabled := true

## id -> what to do, how often, how many days, reward. {"money"}, {"rep"}.
const ALL := {
	"quick_hands": {"text": "React in under 0.880 s in a race, without a red light (0.400 would be leaving exactly on green)", "n": 1, "days": 4, "money": 200, "rep": 1},
	"old_iron": {"text": "Win a race in a car with over 100,000 km on it", "n": 1, "days": 7, "money": 400, "rep": 2},
	"clean_win": {"text": "Win a race without touching the nitrous", "n": 1, "days": 5, "money": 250, "rep": 1},
	"giant_killer": {"text": "Beat a driver with four stars or more", "n": 1, "days": 7, "money": 600, "rep": 4},
	"three_nights": {"text": "Win on three nights", "n": 3, "days": 7, "money": 500, "rep": 3},
	"smooth": {"text": "Finish a race with nothing but perfect shifts, three or more", "n": 1, "days": 5, "money": 250, "rep": 1},
	"wreck_to_win": {"text": "Win a race in a car from the junkyard", "n": 1, "days": 10, "money": 900, "rep": 5},
	"busy_hands": {"text": "Earn $600 from customers", "n": 600, "days": 7, "money": 250, "rep": 2},
	"street_king": {"text": "Win on the street on two nights", "n": 2, "days": 7, "money": 450, "rep": 2},
	"strip_regular": {"text": "Win at the strip on two nights", "n": 2, "days": 7, "money": 450, "rep": 3},
	"new_best": {"text": "Beat your own best time over any distance", "n": 1, "days": 6, "money": 300, "rep": 1},
	"classic_night": {"text": "Win a race in a car of the Classic kind", "n": 1, "days": 7, "money": 400, "rep": 2},
	"truck_night": {"text": "Win a race in a truck or a van", "n": 1, "days": 7, "money": 450, "rep": 2},
	"close_call": {"text": "Win a race by less than a tenth of a second", "n": 1, "days": 7, "money": 350, "rep": 2},
	"big_field": {"text": "Win an 8-wide or a bracket", "n": 1, "days": 10, "money": 800, "rep": 4},
}


## Every morning: the ones whose time is up go, new ones fill the places.
static func morning(c: Career) -> void:
	if not enabled or c.over:
		return
	for ch in c.challenges.duplicate():
		if int(ch.due) < c.day:
			c.challenges.erase(ch)
			c._log("Challenge missed: " + ALL[ch.id].text, 0)
	var dice := c.own_dice("challenges")
	var can: Array = ALL.keys().filter(func(id): return not c.challenges.any(func(x): return x.id == id) and not c.last_challenges.has(id))
	while c.challenges.size() < ACTIVE and not can.is_empty():
		var id: String = can.pop_at(dice.randi_range(0, can.size() - 1))
		c.challenges.append({"id": id, "n": 0, "due": c.day + int(ALL[id].days)})


## A race that counted. Facts: won, street, rival_skill, reaction, red_light, finished, used_nos, perfect, shifts, km, origin,
## category, kind, best, margin. Returns the challenges it finished.
static func race(c: Career, f: Dictionary) -> Array[String]:
	return _count(c, func(id: String) -> int: return int(_fits(id, f)))


## Money a customer paid.
static func customer_paid(c: Career, amount: int) -> Array[String]:
	return _count(c, func(id: String) -> int: return amount if id == "busy_hands" else 0)


static func _fits(id: String, f: Dictionary) -> bool:
	if f.get("kind", "") in ["test", "qualifying", "friendly", "road_week"] and id != "new_best" or f.get("hired", false):
		return false  # only races with something at stake, and only your own driving
	var won: bool = f.get("won", false)
	var night: bool = f.get("event_won", false)
	match id:
		"quick_hands":
			return f.get("finished", false) and not f.get("red_light", true) and float(f.get("reaction", 9.0)) < 0.88
		"smooth":
			return f.get("finished", false) and int(f.get("shifts", 0)) >= 3 and f.get("perfect", false)
		"new_best":
			return f.get("best", false)
		"old_iron":
			return won and int(f.get("km", 0)) > 100000
		"clean_win":
			return won and not f.get("used_nos", true)
		"giant_killer":
			return won and int(f.get("rival_skill", 0)) >= 4
		"three_nights":
			return night
		"wreck_to_win":
			return won and f.get("origin", "") == "junkyard"
		"street_king":
			return night and f.get("street", false)
		"strip_regular":
			return night and not f.get("street", true)
		"classic_night":
			return won and f.get("category", "") == "Classic"
		"truck_night":
			return won and f.get("category", "") == "Truck"
		"close_call":
			return won and float(f.get("margin", 9.0)) < 0.1
		"big_field":
			return won and f.get("kind", "") in ["wide", "bracket", "dial_in", "main_event"] and f.get("event_won", false)
	return false


static func _count(c: Career, gain: Callable) -> Array[String]:
	var done: Array[String] = []
	for ch in c.challenges.duplicate():
		ch.n = int(ch.n) + int(gain.call(ch.id))
		var def: Dictionary = ALL[ch.id]
		if int(ch.n) < int(def.n):
			continue
		c.challenges.erase(ch)
		c.last_challenges.append(ch.id)
		if c.last_challenges.size() > 5:
			c.last_challenges.pop_front()
		c.challenges_done += 1
		c.earn(int(def.money), "Challenge: " + def.text)
		c.reputation = mini(100, c.reputation + int(def.rep))
		done.append(def.text)
	return done


static func reward_text(id: String) -> String:
	return "%s and reputation +%d" % [Career.fmt_money(int(ALL[id].money)), int(ALL[id].rep)]


static func clean(list) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ch in list if list is Array else []:
		if ch is Dictionary and ALL.has(ch.get("id")) and Career._num(ch.get("n")) and Career._num(ch.get("due")) and out.size() < ACTIVE:
			out.append({"id": ch.id, "n": maxi(0, int(ch.n)), "due": int(ch.due)})
	return out
