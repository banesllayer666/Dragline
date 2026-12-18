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
	"busy_hands": {"text": "Earn {n} from customers", "n": 600, "days": 7, "money": 250, "rep": 2},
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
			c._log("Challenge missed: " + text_of(ch), 0)
	var dice := c.own_dice("challenges")
	var can: Array = ALL.keys().filter(func(id): return not c.challenges.any(func(x): return x.id == id) and not c.last_challenges.has(id))
	while c.challenges.size() < ACTIVE and not can.is_empty():
		var id: String = can.pop_at(dice.randi_range(0, can.size() - 1))
		c.challenges.append({"id": id, "n": 0, "due": c.day + int(ALL[id].days), "x": region_mult(c)})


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
		if int(ch.n) < goal(ch):
			continue
		c.challenges.erase(ch)
		c.last_challenges.append(ch.id)
		if c.last_challenges.size() > 5:
			c.last_challenges.pop_front()
		c.challenges_done += 1
		c.earn(money_of(ch), "Challenge: " + text_of(ch))
		c.reputation = mini(100, c.reputation + int(def.rep))
		done.append(text_of(ch))
	return done


## × the first region's money where the challenge was made: prizes and pay grow there, and so do dares.
static func region_mult(c: Career) -> float:
	return float(Career.REGION_MULT.get(WorldData.region(c.world.region).number, 1.0)) if c.world.region != "finals" else float(Career.REGION_MULT[7])


static func money_of(ch: Dictionary) -> int:
	return roundi(int(ALL[ch.id].money) * float(ch.get("x", 1.0)) / 50.0) * 50


## How many it takes (the money from customers grows like the money).
static func goal(ch: Dictionary) -> int:
	return roundi(int(ALL[ch.id].n) * float(ch.get("x", 1.0)) / 50.0) * 50 if ch.id == "busy_hands" else int(ALL[ch.id].n)


static func text_of(ch: Dictionary) -> String:
	return str(ALL[ch.id].text).replace("{n}", Career.fmt_money(goal(ch)))


## The id alone: as in the first region. Else the challenge as it stands.
static func reward_text(id, ch := {}) -> String:
	var c: Dictionary = ch if not ch.is_empty() else {"id": id}
	return "%s and reputation +%d" % [Career.fmt_money(money_of(c)), int(ALL[c.id].rep)]


static func clean(list) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ch in list if list is Array else []:
		if ch is Dictionary and ALL.has(ch.get("id")) and Career._num(ch.get("n")) and Career._num(ch.get("due")) and out.size() < ACTIVE:
			out.append({"id": ch.id, "n": maxi(0, int(ch.n)), "due": int(ch.due), "x": clampf(float(ch.x), 1.0, Career.MULT_MAX) if Career._num(ch.get("x")) else 1.0})
	return out
