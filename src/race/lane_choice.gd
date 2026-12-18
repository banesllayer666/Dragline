class_name LaneChoice
extends RefCounted
## Who is in which lane in an event's races of one against one, and what is known of the two lanes (Lanes). The quicker of the
## last round chooses; in the first round whoever was called out, at the main event whoever qualified better, and otherwise a coin.
## Computer drivers choose by themselves, the better ones better; when it is you the race asks (LaneCard).

## How often a driver finds the better lane: this, and more for every step of skill (1 to 5).
const KNOWS := 0.5
const KNOWS_PER_SKILL := 0.09
## Being polite is noticed, once a night.
const POLITE_REPUTATION := 1
## Two lanes closer than this in how dark they look can't be told apart.
const LOOKS_SAME := 0.18
const NAMES: PackedStringArray = ["left", "right"]

## Who was called out tonight (entrant), or -1; and whether the field is in the order it qualified in.
var called := -1
var seeded := false
## The next race: entrant -> lane. Empty while nobody has chosen, and where lanes don't matter.
var side := {}
## Who has the choice, and why: "quicker", "called", "seed" or "coin".
var who := -1
var why := ""
## Entrant -> their last run: {"et" (INF = no time), "s18", "side", "spun", "bump"}.
var last := {}
## Your own runs tonight, oldest first, the same way.
var mine: Array[Dictionary] = []
var was_polite := false


## Whether there is anything to choose: one against one, on a night with two different lanes, and nobody has named a time
## for it beforehand.
static func matters(ev: RaceEvent, def: Dictionary) -> bool:
	return ev != null and not def.is_empty() and def.entrants.size() == 2 and not ev.dial_in and ev.conditions != null and not ev.conditions.has_equal_lanes() \
		and not def.entrants.any(func(i): return ev.entrants[i].has("peer"))


## -1 = no lane of its own: the same for everybody.
func side_of(entrant: int) -> int:
	return int(side.get(entrant, -1))


## True while the human still has to say which lane.
func asks() -> bool:
	return who >= 0 and side.is_empty()


## Finds out who chooses for the race `def`; computer drivers do it at once.
func settle(ev: RaceEvent, def: Dictionary) -> void:
	if not matters(ev, def) or who >= 0:
		return
	var a := int(def.entrants[0])
	var b := int(def.entrants[1])
	var et_a := float(last.get(a, {}).get("et", INF))
	var et_b := float(last.get(b, {}).get("et", INF))
	if et_a != et_b:
		_gives(a if et_a < et_b else b, "quicker")
	elif last.is_empty() and called in [a, b]:
		_gives(called, "called")
	elif last.is_empty() and seeded:
		_gives(mini(a, b), "seed")
	else:
		_gives(a if _dice(ev, "coin").randf() < 0.5 else b, "coin")
	if not ev.entrants[who].is_human or not Steps.has(Session.career, "lanes"):  # a new career chooses for you until the street is open
		take(def, who, picks(ev, who))


func _gives(entrant: int, reason: String) -> void:
	who = entrant
	why = reason


## `entrant` goes in `lane`, the other one beside them.
func take(def: Dictionary, entrant: int, lane: int) -> void:
	for i in def.entrants:
		side[int(i)] = lane if int(i) == entrant else 1 - lane


## The lane a computer driver chooses.
func picks(ev: RaceEvent, entrant: int) -> int:
	var p: AiProfile = ev.entrants[entrant].profile
	var better := Lanes.LEFT if Lanes.cost_s(ev.conditions, Lanes.LEFT) < Lanes.cost_s(ev.conditions, Lanes.RIGHT) else Lanes.RIGHT
	return better if _dice(ev, "lane").randf() < KNOWS + KNOWS_PER_SKILL * (p.skill if p != null else 3) else 1 - better


## "Let them choose": the other driver does, and thinks the better of you for it.
func let_them(ev: RaceEvent, def: Dictionary, c: Career) -> void:
	var other: int = def.entrants[0] if int(def.entrants[1]) == who else def.entrants[1]
	take(def, other, picks(ev, other))
	if not was_polite and c != null:
		was_polite = true
		c.reputation = mini(100, c.reputation + POLITE_REPUTATION)
		var p: AiProfile = ev.entrants[other].profile
		if p != null:
			GrudgeNight.respect(c, p.id)


## What a race that was just run taught: who was how quick, in which lane. Call it before the event goes on to the next one.
func note(ev: RaceEvent, def: Dictionary, race: MultiRace) -> void:
	if def.entrants.size() != 2:
		return
	for k in race.lanes.size():
		var run := race.lanes[k]
		var i := int(def.entrants[k])
		var slip := run.timeslip
		var ok := slip != null and slip.is_complete() and not slip.red_light()
		last[i] = {"et": slip.et_s() if ok else INF, "s18": slip.sixty_ft_s() if slip != null else -1.0, "side": side_of(i), "spun": run.data_log.wheelspin.slice(0, 30).count(true) >= 8,
			"bump": run.car.spec.bump_at_m if passed_bump(run) else 0.0}
		if ev.entrants[i].is_human:
			mine.append(last[i])


## The race is over: the next one is chosen for again.
func clear() -> void:
	side = {}
	who = -1
	why = ""


static func passed_bump(run: DragRun) -> bool:
	return run.car.spec.bump_at_m > 0.0 and run.car.distance_m > run.car.spec.bump_at_m


## What your own run tells you about the lane you were in, for the slip ("" = nothing to say).
static func felt(run: DragRun) -> String:
	return "A bump in this lane, %d m out" % roundi(run.car.spec.bump_at_m) if passed_bump(run) else ""


## Everything that can be known about a lane before the race, in a few lines: how it looks, how earlier cars did, and how
## you and your rival did in it.
func known(ev: RaceEvent, def: Dictionary, lane: int) -> Array[String]:
	var c := ev.conditions
	var out: Array[String] = [looks(c, lane)]
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([c.lane_grip, c.lane_bump, "earlier cars"])
	var n := dice.randi_range(4, 7)
	var left := 0
	for i in n:  # the better lane wins more of them, by as much as it is better
		left += int(dice.randf() < clampf(0.5 + (Lanes.cost_s(c, Lanes.RIGHT) - Lanes.cost_s(c, Lanes.LEFT)) * 5.0, 0.15, 0.85))
	out.append("Earlier tonight %d of %d won from here." % [left if lane == Lanes.LEFT else n - left, n])
	var bumps := [dice.randf() < 0.6, dice.randf() < 0.6]
	if c.lane_bump[lane] > 0.0 and bumps[lane] and not mine.any(func(r): return r.side == lane):
		out.append("A car got loose about %d m out." % (roundi(c.lane_bump[lane] / 10.0) * 10))
	for r in mine.filter(func(r): return r.side == lane).slice(-1):
		out.append(_ran("You", r, ev.no_times))
	for i in def.entrants:
		if not ev.entrants[i].is_human and last.get(int(i), {}).get("side", -1) == lane:
			out.append(_ran(ev.entrants[i].name, last[int(i)], ev.no_times))
	return out


static func looks(c: Conditions, lane: int) -> String:
	var by := Lanes.ink(c.lane_grip[lane]) - Lanes.ink(c.lane_grip[1 - lane])
	if absf(by) < LOOKS_SAME:
		return "Looks the same as the other one."
	return "Darker, with more rubber on it." if by > 0.0 else "Paler, with less rubber on it."


static func _ran(name: String, r: Dictionary, no_times: bool) -> String:
	var how := "it spun" if r.spun else "it held"
	if float(r.bump) > 0.0:
		how += ", and jumped %d m out" % roundi(r.bump)
	return "%s: %s." % [name, how] if no_times or float(r.s18) <= 0.0 else "%s: 18 m in %.2f s, %s." % [name, r.s18, how]


## Why the one who chooses does.
func reason(ev: RaceEvent) -> String:
	var you: bool = who >= 0 and ev.entrants[who].is_human
	var name: String = ev.entrants[who].name if who >= 0 else ""
	match why:
		"quicker":
			return "You were quicker last round, so you choose." if you else "%s was quicker last round and chooses" % name
		"called":
			return "You were called out, so you choose." if you else "%s was called out and chooses" % name
		"seed":
			return "You qualified better, so you choose." if you else "%s qualified better and chooses" % name
	return "The coin says you choose." if you else "The coin says %s chooses" % name


## Who is where, for the screen: "Lou was called out and chooses: the left lane. You are on the right."
func told(ev: RaceEvent, def: Dictionary) -> String:
	for i in def.entrants:
		if ev.entrants[i].is_human and side.has(int(i)):
			var lane: String = NAMES[side[int(i)]]
			return "You are in the %s lane" % lane if ev.entrants[who].is_human else "%s. You are in the %s lane" % [reason(ev), lane]
	return ""


func _dice(ev: RaceEvent, what: String) -> RandomNumberGenerator:
	var d := RandomNumberGenerator.new()
	d.seed = hash([ev.seed, ev.races_run(), what])
	return d
