class_name RivalMemory
extends RefCounted
## Rivals who remember you, and a gentle hand for a player who is struggling. Two things, both small, capped and shown:
##
## Memory (Career.rivals): every time you beat somebody one against one, they go and practise their starts (a little quicker
## off the line, at most PRACTICE_MAX) and, after 2, 4 and 6 losses in a row, they take the car to the dyno (a little more power,
## at most DYNO_MAX levels). Losing to you is what makes them work: beat them and they come back better, never better than
## a sharp human (QUICKEST_S), and never better than a rank and a half. Their cars never get worse; their practice fades
## when you don't meet.
##
## Catch-up (Career.adapt): the game measures how quickly you let go after green (your last starts) and how often you win
## one against one, and a slow or losing player's rivals are a little later off the line (at most ASSIST_MAX). Only in a
## career on Normal, only against the computer, and it can be switched off (Settings.rival_help). Never online: online and
## shared races are built without it (RaceEvent.ai_entrant), so everybody sees the same AI runs.

## A rival you beat practises: this much quicker off the line, up to PRACTICE_MAX all told.
const PRACTICE_STEP := 0.008
const PRACTICE_MAX := 0.03
## A rival who beats you gets a little lazy.
const COMPLACENT_S := 0.004
## Practice halves every this many days you don't meet.
const FORGET_DAYS := 14
## A dyno level (more power) when they have lost to you this many times in a row, the next at twice that, then three times
## (2, 4, 6 in a row), up to DYNO_MAX.
const DYNO_EVERY := 2
const DYNO_MAX := 3
## Power per dyno level: about half a percent of their ET, half a rank in the later regions.
const DYNO_POWER := 0.015
## Nobody lets go quicker than this after green (AiDriver.LIGHT_REACTION_S + this = 0.20 s): a sharp human.
const QUICKEST_S := 0.03
## The nights that count: one against one, against somebody.
const KINDS: PackedStringArray = ["heads_up", "friendly", "grudge"]
## Where they don't: the Grand Finals and the Undermarket have their own rules.
const NO_MEMORY: PackedStringArray = ["finals", "under"]

## The catch-up: at most this much later off the line, seconds.
const ASSIST_MAX := 0.08
## Your reaction, seconds after green over AiDriver.LIGHT_REACTION_S, that needs no help (0.24 s after green)...
const RT_FREE := 0.07
## ...and the share of what you are slower than that given back. Being slow on purpose never pays: you get back half.
const RT_SHARE := 0.5
## How quickly your measured reaction follows your starts, and how many starts before it counts.
const RT_GAIN := 0.15
const STARTS_NEEDED := 5
## What the odds take for your reaction before it is known (0.30 s after green, a decent player in a browser).
const RT_DEFAULT := 0.13
## Your share of one-against-one wins, and the band it is kept in: above it the help fades, below it grows a little.
const WIN_GAIN := 0.1
const WIN_LOW := 0.55
const WIN_HIGH := 0.65
const BIAS_STEP := 0.005
const BIAS_MIN := -0.08
const BIAS_MAX := 0.05
## Rivals remembered at most (the oldest go first).
const KEEP := 120


# --- memory ------------------------------------------------------------------------------------------

## What `id` remembers of you: {"won" (you beat them), "lost" (they beat you), "streak", "dyno", "practice", "day", "told_dyno",
## "told_practice" (what you had seen of them the last time you met)}.
static func of(c: Career, id: String) -> Dictionary:
	var m: Dictionary = c.rivals.get(id, {}) if c != null else {}
	return m if not m.is_empty() else {"won": 0, "lost": 0, "streak": 0, "dyno": 0, "practice": 0.0, "day": 0, "told_dyno": 0, "told_practice": 0.0}


## Their practice today: it halves every FORGET_DAYS you don't meet.
static func practice_s(c: Career, id: String) -> float:
	var m := of(c, id)
	var away := maxi(0, c.day - int(m.day)) if c != null else 0
	return float(m.practice) * pow(0.5, floori(away / float(FORGET_DAYS)))


static func dyno(c: Career, id: String) -> int:
	return int(of(c, id).dyno)


## Whether rivals remember you at a venue (a venue of null: wherever the career is).
static func remembers(c: Career, v: Venue) -> bool:
	if c == null or c.difficulty == Legend.DIFFICULTY:
		return false
	var region := v.region if v != null else c.world.region
	return not region in NO_MEMORY and not Session.underground


## Tonight's one-against-one is over (Career.finish_night, before the night is cleared): the rival remembers, and your share
## of wins moves. `won`: you won; `you_drove`: not one of your drivers (their results say nothing about your own driving).
static func after_night(c: Career, won: bool, you_drove := true) -> void:
	if c == null or c.night.is_empty() or not str(c.night.get("kind", "")) in KINDS:
		return
	var id := str(c.night.get("opponent", ""))
	if AiProfile.get_profile(id) == null or not c.contract(id).is_empty():
		return
	if you_drove:
		note_series(c, won)
	if not remembers(c, WorldData.venue(str(c.night.get("venue", "")))):
		return
	var m := of(c, id).duplicate()
	m.practice = practice_s(c, id)  # what is left of it since you last met
	m.told_dyno = int(m.dyno)  # you have seen them as they are now
	m.told_practice = float(m.practice)
	m.day = c.day
	if won:
		m.won = int(m.won) + 1
		m.streak = int(m.streak) + 1
		m.practice = minf(PRACTICE_MAX, float(m.practice) + PRACTICE_STEP)
		var dynos := int(m.streak) >= DYNO_EVERY * (int(m.dyno) + 1)
		if c.night.get("stake", {}).get("type") == "pink":
			dynos = true  # they lost their car: the next one comes from the dyno
		if dynos:
			m.dyno = mini(DYNO_MAX, int(m.dyno) + 1)
	else:
		m.lost = int(m.lost) + 1
		m.streak = 0
		m.practice = maxf(0.0, float(m.practice) - COMPLACENT_S)
	c.rivals.erase(id)  # the newest last: the oldest are forgotten first
	c.rivals[id] = m
	while c.rivals.size() > KEEP:
		c.rivals.erase(c.rivals.keys()[0])


## The driver as they turn up tonight: their practice and dyno, and the catch-up (`help_you`: you drive, not one of your
## drivers). {"profile", "power"} (power: a multiplier on their car's). Off (as they are) with no career and in New Game+.
static func adjust(c: Career, p: AiProfile, v: Venue = null, help_you := true) -> Dictionary:
	if c == null or p == null or c.difficulty == Legend.DIFFICULTY:
		return {"profile": p, "power": 1.0}
	var practice := 0.0
	var power := 1.0
	if remembers(c, v):
		practice = practice_s(c, p.id)
		power = pow(1.0 + DYNO_POWER, dyno(c, p.id))
	var help := assist_s(c) if help_you else 0.0
	if practice == 0.0 and help == 0.0:
		return {"profile": p, "power": power}
	var q: AiProfile = p.duplicate()
	q.reaction_mean_s = maxf(minf(p.reaction_mean_s, QUICKEST_S), p.reaction_mean_s - practice) + help
	return {"profile": q, "power": power}


## A race entrant (RaceEvent.ai_entrant) as they turn up tonight. The same entrant when nothing changes.
static func entrant(c: Career, e: Dictionary, v: Venue = null, help_you := true) -> Dictionary:
	var a := adjust(c, e.profile, v, help_you)
	if a.profile == e.profile and float(a.power) == 1.0:
		return e
	var out := e.duplicate()
	out.profile = a.profile
	if float(a.power) != 1.0:
		out.build = CarSave.twin(e.build)
		out.build.power_tweak = e.build.power_tweak * float(a.power)
		out.build.knock_free = e.build.knock_free
	return out


# --- catch-up ----------------------------------------------------------------------------------------

## Whether the catch-up is on: a career on Normal, with the setting on.
static func help_on(c: Career) -> bool:
	return c != null and c.difficulty == "normal" and Settings.rival_help


## One of your starts, `offset` seconds after green over AiDriver.LIGHT_REACTION_S (red lights don't count).
static func note_start(c: Career, offset: float) -> void:
	if c == null or is_nan(offset):
		return
	var n := int(c.adapt.get("n", 0))
	var rt := float(c.adapt.get("rt", RT_DEFAULT))
	offset = clampf(offset, 0.0, 0.4)  # asleep at the line says nothing more
	c.adapt["rt"] = rt + (offset - rt) * maxf(RT_GAIN, 1.0 / (n + 1))
	c.adapt["n"] = mini(n + 1, 9999)


## A one-against-one is over: your share of wins, and the help kept in its band.
static func note_series(c: Career, won: bool) -> void:
	var w := float(c.adapt.get("win", (WIN_LOW + WIN_HIGH) / 2.0))
	w += WIN_GAIN * (float(won) - w)
	c.adapt["win"] = w
	var bias := float(c.adapt.get("bias", 0.0))
	if w > WIN_HIGH:
		bias -= BIAS_STEP
	elif w < WIN_LOW:
		bias += BIAS_STEP
	c.adapt["bias"] = clampf(bias, BIAS_MIN, BIAS_MAX)


## How quickly you let go after green, over AiDriver.LIGHT_REACTION_S: measured once there are enough starts.
static func your_reaction(c: Career) -> float:
	if c == null or int(c.adapt.get("n", 0)) < STARTS_NEEDED:
		return RT_DEFAULT
	return float(c.adapt.get("rt", RT_DEFAULT))


## Seconds every rival is later off the line tonight, 0..ASSIST_MAX.
static func assist_s(c: Career) -> float:
	if not help_on(c):
		return 0.0
	var slow := RT_SHARE * (float(c.adapt.get("rt", RT_DEFAULT)) - RT_FREE) if int(c.adapt.get("n", 0)) >= STARTS_NEEDED else 0.0
	return clampf(slow + float(c.adapt.get("bias", 0.0)), 0.0, ASSIST_MAX)


# --- what the player sees ----------------------------------------------------------------------------

## A line for the rival's card: the score between you, and what they have done since you last met ("" for a stranger).
static func card_line(c: Career, id: String) -> String:
	var p := AiProfile.get_profile(id)
	if c == null or p == null or not c.rivals.has(id):
		return ""
	var m := of(c, id)
	var first := p.display_name.get_slice(" ", 0)
	var out: Array[String] = ["Against %s: %d won, %d lost" % [first, int(m.won), int(m.lost)]]
	if int(m.dyno) > int(m.told_dyno):
		out.append("%s fitted more power since you last met" % first)
	elif int(m.dyno) > 0:
		out.append("%s's car has been to the dyno (%d)" % [first, int(m.dyno)])
	if practice_s(c, id) > float(m.told_practice) + 0.001:
		out.append("%s has been practising starts" % first)
	return ". ".join(out) + "."


## What the catch-up does now, for the settings: "" when it is off.
static func help_line(c: Career) -> String:
	if not help_on(c):
		return ""
	return "Rivals are %.2f s later off the line for you now." % assist_s(c)


# --- the save ----------------------------------------------------------------------------------------

static func clean_rivals(d) -> Dictionary:
	var out := {}
	if not (d is Dictionary):
		return out
	for id in d:
		var m = d[id]
		if not (id is String) or not (m is Dictionary) or AiProfile.get_profile(id) == null or out.size() >= KEEP:
			continue
		var dy := clampi(_int(m.get("dyno")), 0, DYNO_MAX)
		var pr := clampf(_float(m.get("practice")), 0.0, PRACTICE_MAX)
		out[id] = {"won": clampi(_int(m.get("won")), 0, 9999), "lost": clampi(_int(m.get("lost")), 0, 9999), "streak": clampi(_int(m.get("streak")), 0, 9999),
			"dyno": dy, "practice": pr, "day": maxi(0, _int(m.get("day"))), "told_dyno": clampi(_int(m.get("told_dyno")), 0, dy),
			"told_practice": clampf(_float(m.get("told_practice")), 0.0, PRACTICE_MAX)}
	return out


static func clean_adapt(d) -> Dictionary:
	var out := {}
	if not (d is Dictionary):
		return out
	if _ok(d.get("rt")):
		out["rt"] = clampf(float(d.rt), 0.0, 0.4)
	if _ok(d.get("n")):
		out["n"] = clampi(int(d.n), 0, 9999)
	if _ok(d.get("win")):
		out["win"] = clampf(float(d.win), 0.0, 1.0)
	if _ok(d.get("bias")):
		out["bias"] = clampf(float(d.bias), BIAS_MIN, BIAS_MAX)
	return out


static func _ok(v) -> bool:
	return (v is float or v is int) and not is_nan(float(v)) and not is_inf(float(v))


static func _int(v) -> int:
	return int(v) if _ok(v) else 0


static func _float(v) -> float:
	return float(v) if _ok(v) else 0.0
