class_name TodayBook
extends RefCounted
## Your own side of today's run: the tries of the last days, your best run of each as a ghost, the days in a row and the trophies.
## It has a file of its own and no career knows of it.

const PATH := "user://today.json"
const VERSION := 1
## Days with a time that make a trophy.
const WEEK := 7
## What a try is until it ends: whoever closes the game has used it.
const LEFT := "left"
## Why a try has no time.
const WHY := {LEFT: "Given up", "red": "Red light", "rolled": "Rolled through the lights", "none": "Without a time"}

var path := ""
## day -> {"tries": [{"et", "mph", "why"}], "best": ghost without its car, or {}}
var days := {}
## The last day with a time, how many there are in a row, whether the one missed day is used up, and what came of it.
var last_day := 0
var in_a_row := 0
var missed := false
var longest := 0
var trophies := 0
## Who to race: NextGhost.NEXT, BEST or NOBODY.
var against := NextGhost.NEXT

static var _mine: TodayBook = null


static func mine() -> TodayBook:
	if _mine == null:
		_mine = TodayBook.new(path_for(Web.player()))
	return _mine


## In a browser several people may play: each has their own three tries.
static func path_for(player: Dictionary) -> String:
	return PATH if player.is_empty() else "user://today_%s.json" % str(player.code).sha256_text().left(12)


func _init(p_path := "") -> void:
	path = p_path
	_load()


# --- tries ------------------------------------------------------------------------------------

func tries(day: int) -> Array:
	return days[day].tries if days.has(day) else []


func tries_left(day: int) -> int:
	return TodaysRun.TRIES - tries(day).size()


## You line up: from now on the try is used. False when there is none left.
func begin_try(day: int) -> bool:
	if tries_left(day) <= 0:
		return false
	if not days.has(day):
		days[day] = {"tries": [], "best": {}}
		_forget(day)
	days[day].tries.append({"et": 0.0, "mph": 0.0, "why": LEFT})
	save()
	return true


## The try that was begun last is over. `g` = its ghost, {} without a time (then `why`). True if it is your best of that day.
func end_try(day: int, g: Dictionary, why := "none") -> bool:
	if tries(day).is_empty() or tries(day)[-1].why != LEFT:
		return false
	var t: Dictionary = days[day].tries[-1]
	if g.is_empty():
		t.why = why if WHY.has(why) else "none"
		save()
		return false
	t.et = float(g.et)
	t.mph = float(g.mph)
	t.why = ""
	var is_best: bool = days[day].best.is_empty() or t.et < float(days[day].best.et)
	if is_best:
		days[day].best = TodaysRun.bare(g)
		days[day].best.name = "You"
	_count_day(day)
	save()
	return is_best


## Your best run of that day as a ghost to race, or {}.
func best(day: int) -> Dictionary:
	return TodaysRun.whole(days[day].best, day) if days.has(day) and not days[day].best.is_empty() else {}


func best_et(day: int) -> float:
	return float(days[day].best.et) if days.has(day) and not days[day].best.is_empty() else 0.0


## The days furthest from this one go first: a clock that was set wrong must not give new tries.
func _forget(day: int) -> void:
	var all := days.keys()
	all.sort_custom(func(a, b): return absi(a - day) < absi(b - day))
	for d in all.slice(TodaysRun.KEEP_DAYS):
		days.erase(d)


# --- days in a row ---------------------------------------------------------------------------

## A day got its first time. One missed day is forgiven until the next trophy.
func _count_day(day: int) -> void:
	if day <= last_day:
		return
	var gap := day - last_day
	if in_a_row > 0 and (gap == 1 or (gap == 2 and not missed)):
		in_a_row += 1
		missed = missed or gap == 2
	else:
		in_a_row = 1
		missed = false
	last_day = day
	longest = maxi(longest, in_a_row)
	if in_a_row % WEEK == 0:
		trophies += 1
		missed = false


## Days in a row as they count on `day`.
func row_on(day: int) -> int:
	var gap := day - last_day
	return in_a_row if gap <= 1 or (gap == 2 and not missed) else 0


# --- the file ---------------------------------------------------------------------------------

func save() -> void:
	if path == "":
		return
	var out := {}
	for d in days:
		out[str(d)] = days[d]
	SafeFile.write(path, JSON.stringify({"version": VERSION, "days": out, "last_day": last_day, "in_a_row": in_a_row, "missed": missed, "longest": longest,
		"trophies": trophies, "against": against}))


func _load() -> void:
	if path == "" or not SafeFile.exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary) or not (json.data.get("days") is Dictionary):
		DirAccess.rename_absolute(path, path + ".bad")  # kept, so nothing is lost for good
		return
	var d: Dictionary = json.data
	for k in d.days:
		if str(k).is_valid_int() and int(k) > 0:
			var one := _clean_day(d.days[k], int(k))
			if not one.is_empty() and days.size() < TodaysRun.KEEP_DAYS:
				days[int(k)] = one
	last_day = _count(d.get("last_day"), 1000000)
	in_a_row = _count(d.get("in_a_row"), 100000)
	longest = maxi(in_a_row, _count(d.get("longest"), 100000))
	trophies = _count(d.get("trophies"), 100000)
	missed = d.get("missed") is bool and d.missed
	if NextGhost.CHOICES.any(func(c): return c[0] == d.get("against")):
		against = d.against


static func _clean_day(d, day: int) -> Dictionary:
	if not (d is Dictionary) or not (d.get("tries") is Array) or d.tries.is_empty():
		return {}
	var out := {"tries": [], "best": {}}
	for t in d.tries.slice(0, TodaysRun.TRIES):
		var row := {"et": 0.0, "mph": 0.0, "why": "none"}  # a damaged try is still a used one
		if t is Dictionary and NetProtocol.check_result({"dnf": false, "red_light": false, "rt": 0.0, "et": t.get("et"), "mph": t.get("mph")}) == "":
			row = {"et": float(t.et), "mph": float(t.mph), "why": ""}
		elif t is Dictionary and WHY.has(t.get("why")):
			row.why = t.why
		out.tries.append(row)
	var g := TodaysRun.whole(d.get("best"), day)
	if not g.is_empty() and out.tries.any(func(t): return absf(t.et - float(g.et)) < 0.001):
		out.best = TodaysRun.bare(g)
		out.best.name = "You"
	return out


static func _count(v, most: int) -> int:
	return clampi(int(v), 0, most) if NetProtocol.is_number(v) else 0
