class_name GrudgeNight
extends RefCounted
## Once a week, on one street of the region, the clocks stay at home. No times for anybody: who was first, and by how many
## cars it looked. Nobody has numbers for the cars either: people talk, and about two things in three are true. Before the race
## you agree with the other driver on the money and the start, in at most three offers (they answer by what is known of your
## car here: what it won in front of people, not what it can do). Both put the money in and the winner takes it: no entry, and
## no prize from anybody else. What was said is kept in Career.grudge until the next one:
## {"day", "talks": {driver: {"n" offers made, "state" ("open", "more", "deal", "no"), "sum", "pink", "start", "car"}}, "respect": {driver: 0..3}}

const DAY := "Thu"
const KIND := "grudge"
## The sums of the first region; further on they grow with the prizes (sums()).
const SUMS: PackedInt32Array = [100, 250, 500, 1000, 2000]
## Before they put up their car they look under your bonnet: this much quicker than theirs, with the start, and they keep it.
const PINK_LOOK_S := 0.175
const OFFERS := 3
## A car this much quicker than at the talk isn't the car they agreed to race.
const TURNED_UP_S := 0.04
## The start, from -4 to 4: below 0 it helps them, above 0 you. The step says what it is: metres ahead of the line, or the break
## (leaving when they like, while the other has to wait and see).
const STEPS := 4
const METRES: PackedInt32Array = [0, 10, 0, 20, 40]
const BREAK_STEP := 2
## What the break is worth: the time somebody needs to see it and react.
const BREAK_S := 0.3
## Word gets round: on top of what any won race brings.
const REPUTATION := 3
const RESPECT_MAX := 3

## How sure they want to be of winning: nearly even (they are proud), more for more of their money, much more for their car.
const NEED := 0.39
const NEED_SUM := 0.08
const NEED_PINK := 0.17
const EAGER := -0.12
const TIGHT := 0.05
const PER_RESPECT := -0.04
## So much surer than that, and they want more money on it.
const GREEDY := 0.22
## How far apart two cars have to be before people are sure, seconds.
const DOUBT_S := 0.3
## People see what a car is like, but nobody can hide more than this: who comes here with it has done something to it, seconds.
const HIDDEN_S := 0.28
## What your car showed here in this many days counts. Unknown, they see a third of what it hides; every night it won shows more,
## every night it lost hides some. To somebody they haven't seen race they only put up a part of the money.
const MEMORY_DAYS := 28
const SEEN_UNKNOWN := 0.35
const SEEN_PER_NIGHT := 0.15
## A grudge won is talked about as much as this many more.
const BIG := 2
const STRANGER := 0.35
const STRANGER_PER_NIGHT := 0.2
## A rumour is true this often.
const TRUTH := 0.67
## What a car can be like tonight (× power), and a driver who is tired.
const FORMS := [0.92, 1.0, 1.09]
const TIRED_S := 0.08


# --- when, where, who ------------------------------------------------------------------

## Tonight's street, or null: a street of the region that is open to you, another one every week.
static func spot(c: Career) -> Venue:
	if c == null:
		return null
	var open := WorldData.venues_in(c.world.region).filter(func(v): return not v.legal and not v.roofed and c.world.is_open(v.id))
	return open[(c.day - 1) / 7 % open.size()] if not open.is_empty() else null


## × the first region's sums where it is tonight.
static func mult(c: Career) -> float:
	var v := spot(c)
	return Career.venue_mult(v.id) if v != null else 1.0


## What can be put on a race here: the first region's sums, grown with the prizes.
static func sums(c: Career) -> Array:
	var m := mult(c) if c != null else 1.0
	return Array(SUMS).map(func(x): return RaceTerms.bet_sum(x, m))


static func is_tonight(c: Career) -> bool:
	return c != null and c.weekday() == DAY and spot(c) != null


## Who is there, weakest first, without the drivers who work for you.
static func crowd(c: Career) -> Array:
	var v := spot(c)
	return [] if v == null else Array(c.world.present_at(v.id)).filter(func(id): return c.contract(id).is_empty())


static func night_at(c: Career, v: Venue) -> Conditions:
	return Session.night_at(v) if Session.career == c else c.conditions.street()


# --- what they bring, and what people say -------------------------------------------------

## What is true of a driver tonight: "form" (0 down on power, 1 as always, 2 better than ever), "tired", "eager" (with money).
static func truth(c: Career, id: String) -> Dictionary:
	var d := c.own_dice("grudge " + id)
	var roll := d.randf()
	var t := {"form": 0 if roll < 0.3 else (1 if roll < 0.65 else 2), "tired": d.randf() < 0.35, "eager": d.randf() < 0.4}
	if c.difficulty == Legend.DIFFICULTY:  # their car is made to match yours
		t.form = 1
	return t


## What people say of them: the three things, each true two times in three. [{"text", "true"}]
static func rumours(c: Career, id: String) -> Array[Dictionary]:
	var t := truth(c, id)
	var d := c.own_dice("rumours " + id)
	var out: Array[Dictionary] = []
	var form: int = t.form
	if d.randf() >= TRUTH:
		form = (form + d.randi_range(1, 2)) % 3
	out.append({"text": ["The engine isn't well. They tried to hide it.", "Nothing new in that car since last month.", "They found a lot of power since last month."][form], "true": form == t.form})
	for k in [["tired", "Up all night. Slow to wake when it counts.", "Wide awake tonight."], ["eager", "Wants this race badly, whatever it costs.", "Counts every dollar twice."]]:
		var said: bool = t[k[0]] if d.randf() < TRUTH else not t[k[0]]
		out.append({"text": k[1] if said else k[2], "true": said == t[k[0]]})
	return out


## The driver as they turn up tonight, for the race (RaceEvent.ai_entrant). `as_usual`: the entrant on any other night.
static func entrant(c: Career, p: AiProfile, as_usual: Dictionary) -> Dictionary:
	var t := truth(c, p.id)
	var out := as_usual.duplicate()
	out.build = CarSave.twin(as_usual.build)
	out.build.power_tweak = as_usual.build.power_tweak * float(FORMS[t.form])
	out.build.knock_free = as_usual.build.knock_free
	if t.tired:
		out.profile = as_usual.profile.duplicate()
		out.profile.reaction_mean_s += TIRED_S
	return out


# --- what they know of your car -----------------------------------------------------------

## What the car has shown people in this region lately: {"won", "lost"} in nights, and "big", the grudges among the wins. Test
## nights are nobody's business.
static func seen(c: Career, b: CarBuild) -> Dictionary:
	var nights := {}
	for r in c.records.races:
		var v := WorldData.venue(r.venue)
		if r.car == b.model.id and v != null and v.region == c.world.region and int(r.day) > c.day - MEMORY_DAYS and int(r.day) <= c.day and int(r.get("round", 0)) == c.round_no and not r.kind in ["test", "qualifying", "speed_run", "road_week"]:
			nights[int(r.day)] = (2 if r.kind == KIND else 1) if r.won else 0  # of a series the last run says who won it
	var lost := nights.values().count(0)
	return {"won": nights.size() - lost, "lost": lost, "big": nights.values().count(2)}


## How much of what your car hides they see all the same, 0 to 1.
static func credit(c: Career, b: CarBuild) -> float:
	if c.difficulty == Legend.DIFFICULTY:
		return 1.0  # they built their cars to match it
	var s := seen(c, b)
	return clampf(SEEN_UNKNOWN + SEEN_PER_NIGHT * (int(s.won) + BIG * int(s.big) - int(s.lost)), 0.1, 1.0)


## What people say about your car, so you know where you stand.
static func your_name(c: Career, b: CarBuild) -> String:
	var s := seen(c, b)
	var n: int = s.won + s.lost
	if n == 0:
		return "Nobody here has seen your %s race." % b.model.display_name
	var what := "They think it is slower than it looks." if s.lost > s.won else ("They know it is quick." if credit(c, b) > 0.75 else "They aren't sure about it.")
	return "They saw your %s win on %d of %d nights. %s" % [b.model.display_name, s.won, n, what]


## The most they put up against your car tonight.
static func limit(c: Career, p: AiProfile, b: CarBuild) -> int:
	var s := seen(c, b)
	var most := RaceTerms.bet_limit(p, mult(c)) * minf(1.0, STRANGER + STRANGER_PER_NIGHT * (int(s.won) + int(s.lost)))
	var out: int = sums(c)[0]
	for x in sums(c):
		if x <= most:
			out = x
	return out


static var _ets := {}


## Seconds a car needs over a street's distance tonight, with somebody steady in it.
static func et_of(b: CarBuild, p: AiProfile, v: Venue, cond: Conditions) -> float:
	var d := CarSave.to_dict(b, Livery.new())
	d.erase("notebook")
	var key := hash([d, b.power_tweak, p.id, p.reaction_mean_s, v.finish_m, cond.to_dict()])
	if not _ets.has(key):
		if _ets.size() > 200:
			_ets.clear()
		var best := INF
		var driver: AiProfile = p.duplicate()
		for gear in ([1, 2, 3] if b.parts.has("nos") and p.id == "veteran" else [p.nos_from_gear]):
			driver.nos_from_gear = gear
			best = minf(best, AiDriver.typical_et(driver, cond.apply(b.to_spec()), v.finish_m))
		_ets[key] = best
	return _ets[key]


## The seconds between you at the line: {"true" and "seen"} (what they believe), above 0 = they are first. Both on the flag.
static func gap(c: Career, p: AiProfile, b: CarBuild, usual: Dictionary) -> Dictionary:
	var v := spot(c)
	var cond := night_at(c, v)
	var steady := AiProfile.get_profile("veteran")
	var who := entrant(c, p, usual)
	var theirs: float = et_of(who.build, who.profile, v, cond) + who.profile.reaction_mean_s
	var mine := et_of(b, steady, v, cond) + RivalMemory.your_reaction(c)
	var plain := et_of(CarBuild.stock(b.model), steady, v, cond) + RivalMemory.your_reaction(c)
	var hidden := clampf(plain - mine, 0.0, HIDDEN_S) * (1.0 - credit(c, b))  # against the car as it left the factory
	return {"true": mine - theirs, "seen": mine + hidden - theirs, "speed": 1.5 * v.finish_m / maxf(1.0, theirs)}


# --- the talk ---------------------------------------------------------------------------------

static func metres(start: int) -> int:
	return METRES[absi(start)] * signi(start)


static func is_break(start: int) -> bool:
	return absi(start) == BREAK_STEP


## What a start is worth to you, in seconds.
static func worth_s(start: int, speed_mps: float) -> float:
	return BREAK_S * signi(start) if is_break(start) else metres(start) / maxf(1.0, speed_mps)


static func start_text(start: int) -> String:
	if start == 0:
		return "Both on the flag"
	if is_break(start):
		return "You leave first" if start > 0 else "They leave first"
	return ("You start %d m ahead" if start > 0 else "They start %d m ahead") % absi(metres(start))


static func start_help(start: int) -> String:
	if start == 0:
		return "Somebody drops a flag, and both go."
	if is_break(start):
		return "No flag: you go when you like, and they follow when you move." if start > 0 else "No flag: they go when they like. You may go when they move, not before."
	return "The line stays where it is. A car is about 5 m long."


static func sum_text(sum: int, pink: bool) -> String:
	return "Pink slips" if pink else Career.fmt_money(sum)


## The talk with a driver tonight.
static func talk(c: Career, id: String) -> Dictionary:
	if int(c.grudge.get("day", -1)) != c.day:
		c.grudge["day"] = c.day
		c.grudge["talks"] = {}
	if not c.grudge.talks.has(id):
		c.grudge.talks[id] = {"n": 0, "state": "open", "sum": sums(c)[1], "pink": false, "start": 0, "car": "", "time": 0.0}
	return c.grudge.talks[id]


static func offers_left(c: Career, id: String) -> int:
	return OFFERS - int(talk(c, id).n)


static func respect(c: Career, id: String) -> void:
	if not c.grudge.has("respect"):
		c.grudge["respect"] = {}
	c.grudge.respect[id] = mini(RESPECT_MAX, int(c.grudge.respect.get(id, 0)) + 1)


## The car you talk about: they don't race another one.
static func car_key(b: CarBuild) -> String:
	return str(hash([b.model.id, Array(Part.SLOTS).map(func(s): return [b.parts[s].id, b.line_of(s)] if b.parts.has(s) else [])]))


## What your car does tonight, in seconds: they agreed to race the one they heard, not a better one.
static func your_time(c: Career, b: CarBuild) -> float:
	var v := spot(c)
	return et_of(b, AiProfile.get_profile("veteran"), v, night_at(c, v))


## A car that has become quicker since the talk opens the talk again, with at least one offer left. "" or what they say.
static func turned_up(c: Career, t: Dictionary, b: CarBuild) -> String:
	if float(t.get("time", 0.0)) <= 0.0 or your_time(c, b) > float(t.time) - TURNED_UP_S:
		return ""
	t.state = "open"
	t.n = mini(int(t.n), OFFERS - 1)
	return "That car is quicker now than when you talked. They want to talk again, or you put the settings back"


## How sure they have to be for this.
static func need(c: Career, p: AiProfile, sum: int, pink: bool) -> float:
	var t := truth(c, p.id)
	return NEED + (NEED_PINK if pink else NEED_SUM * sum / float(maxi(1, RaceTerms.bet_limit(p, mult(c))))) + (EAGER if t.eager else TIGHT) + PER_RESPECT * int(c.grudge.get("respect", {}).get(p.id, 0))


## How sure they are of winning with this start, 0 to 1.
static func sure(g: Dictionary, start: int) -> float:
	return 0.5 + 0.5 * tanh((float(g.seen) - worth_s(start, g.speed)) / DOUBT_S)


## Why nobody can race for that at all, whatever they think of your car, or "". The street's rules for stakes hold here too.
static func refusal(c: Career, p: AiProfile, b: CarBuild, sum: int, pink: bool) -> String:
	if not pink and not c.can_afford(sum):
		return "You don't have %s" % Career.fmt_money(sum)
	return c.stake_refusal(stake_of(sum, pink), spot(c).id, p, b)


static func stake_of(sum: int, pink: bool) -> Dictionary:
	return {"type": "pink"} if pink else {"type": "bet", "amount": sum, "odds": 1.0}


## You offer: so much money (or the cars), and that start. Returns their answer: {"state", "text"}; the talk keeps what they
## agree to, or what they want instead.
static func offer(c: Career, p: AiProfile, b: CarBuild, usual: Dictionary, sum: int, pink: bool, start: int) -> Dictionary:
	var t := talk(c, p.id)
	start = clampi(start, -STEPS, STEPS)
	if t.state in ["deal", "no"] or not is_tonight(c):
		return {"state": t.state, "text": ""}
	var g := gap(c, p, b, usual)
	var no := refusal(c, p, b, sum, pink)
	if no != "":
		return {"state": t.state, "text": no + "."}  # nothing they could answer: it costs no offer
	t.n = int(t.n) + 1
	t.car = car_key(b)
	t.time = your_time(c, b)
	var most := limit(c, p, b)
	var wants := {"sum": sum, "pink": pink, "start": start}
	var text := "Deal. See you at the line."
	var state := "deal"
	var sure_of := sure(g, start)
	var first := int(t.n) == 1
	if pink and float(g["true"]) - worth_s(start, g.speed) < -PINK_LOOK_S:
		# Before they put up their car they look: what yours really does counts, with the start you want. It costs an offer.
		state = "more"
		wants.pink = false
		wants.sum = most
		wants.start = _easiest(c, p, g, most, false, start)
		text = "I looked under your bonnet. Money, but not my car."
	elif not pink and sum > most:
		state = "more"
		wants.sum = most
		text = "I've never seen that car run. %s at most." % Career.fmt_money(most)
		wants.start = _easiest(c, p, g, most, false, start)
	elif sure_of < need(c, p, sum, pink):
		state = "more"
		wants.start = _easiest(c, p, g, sum, pink, start)
		if first and wants.start > -STEPS:
			wants.start -= 1  # they ask for more than they'd take: that is what the other offers are for
		text = "That car is quicker than it looks. I want something for it."
	elif first and not pink and sum < most and sure_of > need(c, p, sum, pink) + GREEDY:
		state = "more"
		wants.sum = sums(c)[mini(sums(c).find(sum) + 1, SUMS.size() - 1)]
		text = "For %s I don't start my engine. Make it %s." % [Career.fmt_money(sum), Career.fmt_money(wants.sum)]
	if state == "more" and (int(t.n) >= OFFERS or wants.start < -STEPS):
		state = "no"
		text = "No. Not against that car." if wants.start < -STEPS else "We're done talking. Find somebody else."
	t.state = state
	if state != "no":
		t.merge(wants, true)
	return {"state": state, "text": text}


## The start nearest to the one you want with which they'd race, or less than -STEPS when there is none.
static func _easiest(c: Career, p: AiProfile, g: Dictionary, sum: int, pink: bool, start: int) -> int:
	var out := start
	while out >= -STEPS and sure(g, out) < need(c, p, sum, pink):
		out -= 1
	return out


## You say yes to what they want instead. "" or why not.
static func agree(c: Career, p: AiProfile, b: CarBuild) -> String:
	var t := talk(c, p.id)
	if t.state != "more":
		return "Nothing to agree to"
	if t.car != car_key(b):
		return "That isn't the car they talked about"
	var no := refusal(c, p, b, int(t.sum), t.pink)
	if no == "":
		no = turned_up(c, t, b)
	if no == "":
		t.state = "deal"
	return no


# --- the race -----------------------------------------------------------------------------------

## Pays in and starts the night with what was agreed. "" or why not (Career.RAIDED: the police came first).
static func start_night(c: Career, p: AiProfile, b: CarBuild) -> String:
	var t := talk(c, p.id)
	if not is_tonight(c):
		return "Grudge night is on Thursdays"
	if t.state != "deal":
		return "Agree on the terms first"
	if t.car != car_key(b):
		return "That isn't the car they talked about"
	var more := turned_up(c, t, b)
	if more != "":
		return more
	var why := c.start_night(KIND, spot(c).id, p.id, stake_of(int(t.sum), t.pink))
	if why == "":
		c.night["helped"] = int(t.start) > 0
	return why


## The race itself. `you` and `them` are entrants (GrudgeNight.entrant).
static func event(c: Career, you: Dictionary, them: Dictionary, race_seed: int) -> RaceEvent:
	var v := spot(c)
	var ev := RaceEvent.heads_up(you, them, race_seed)
	ev.no_times = true
	ev.finish_m = v.finish_m
	ev.conditions = night_at(c, v)
	ev.tree_type = ChristmasTree.TreeType.FLAG
	ev.mishaps = Mishap.share()
	ev.on_road = true
	ev.animals = not v.roofed
	var start := int(talk(c, them.profile.id).start)
	if is_break(start):
		ev.break_for = 0 if start > 0 else 1
	elif start != 0:
		ev.ahead = {0 if start > 0 else 1: float(absi(metres(start)))}
	return ev


## What the night brought, in a line.
static func message(won: bool, stake: Dictionary, rival: AiProfile) -> String:
	var who := rival.display_name if rival != null else "them"
	if stake.get("type") != "bet":
		return "Night over (grudge): %s" % ("won against %s" % who if won else "lost against %s" % who)
	return "Night over (grudge): %s" % (("won %s from %s" if won else "lost %s to %s") % [Career.fmt_money(int(stake.amount)), who])


# --- saved data -----------------------------------------------------------------------------------

static func clean(d) -> Dictionary:
	var out := {"day": -1, "talks": {}, "respect": {}}
	if not (d is Dictionary):
		return out
	if Career._num(d.get("day")):
		out.day = int(d.day)
	if d.get("respect") is Dictionary:
		for id in d.respect:
			if AiProfile.get_profile(str(id)) != null and Career._num(d.respect[id]):
				out.respect[str(id)] = clampi(int(d.respect[id]), 0, RESPECT_MAX)
	for id in d.talks if d.get("talks") is Dictionary else {}:
		var t = d.talks[id]
		if AiProfile.get_profile(str(id)) == null or not (t is Dictionary) or not ["n", "sum", "start"].all(func(k): return Career._num(t.get(k))) \
				or not t.get("state") in ["open", "more", "deal", "no"] or not (t.get("pink") is bool) or int(t.sum) < SUMS[0] or int(t.sum) > roundi(SUMS[-1] * Career.MULT_MAX):
			continue
		out.talks[str(id)] = {"n": clampi(int(t.n), 0, OFFERS), "state": t.state, "sum": int(t.sum), "pink": t.pink, "start": clampi(int(t.start), -STEPS, STEPS), "car": str(t.get("car", "")), "time": float(t.time) if Career._num(t.get("time")) else 0.0}
	return out
