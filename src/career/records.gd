class_name Records
extends RefCounted
## The career's statistics: every race, the money of every day and what it was for, and the bests.

const RACES_KEEP := 400
const DAYS_KEEP := 500
## What money is for, by how its line in the ledger begins or what it contains. The first that fits counts.
const GROUPS := [["at your stand", "Your car stand"], ["at your shop", "Your parts shop"], ["Shop rebuild", "Your parts shop"], ["Land next", "Your land"],
	["on your land", "Your land"], ["Upkeep of your land", "Your land"],
	["Fuel: ", "Fuel and ice"], ["Ice for", "Fuel and ice"], ["Challenge", "Challenges"], ["Prize money", "Prize money"], ["Won the bet", "Bets"], ["Bet ", "Bets"], ["entry", "Race entries"], ["Rent", "Rent and utilities"],
	["Utilities", "Rent and utilities"], ["Wages", "Team"], ["Salary", "Team"], ["share", "Team"], ["Let the", "Team"], ["Sponsor", "Sponsors"], ["Loan", "Loan"], ["loan", "Loan"],
	["Bank", "Loan"], ["paid for the", "Customers"], ["Part for", "Customers"], ["happy customer", "Customers"], ["Travel", "Travel"], ["Road Week", "Travel"], ["olice", "Police"], ["Sold the", "Cars"],
	["Bought a new", "Cars"], ["without papers", "Cars"], ["Papers for", "Cars"], ["(classified)", "Cars"], ["(junkyard)", "Cars"], ["Inspected", "Cars"], ["Multimeter", "Repairs"], ["the dyno", "Parts and tools"], ["Scan tool", "Repairs"], ["Compression", "Repairs"], ["Dyno pull", "Repairs"], ["Break-in", "Bad luck"], ["Insurance", "Bad luck"],
	["Fine on credit", "Police"], ["axes", "Bad luck"], ["Body shop", "Paint and style"], ["Bought a", "Parts and tools"],
	["Bought", "Parts and tools"], ["Ordered", "Parts and tools"], ["Sold", "Parts and tools"], ["Replace", "Repairs"], ["Patched", "Repairs"], ["Cleaned", "Repairs"], ["test", "Repairs"]]

var races: Array[Dictionary] = []
## [day, money at the end of it], oldest first.
var days: Array = []
## group -> [in, out]
var books := {}
## The quickest run over each distance, for all cars ("402") and for each ("402 kanzai_shiro"); and the sums. They outlive
## the list of races.
var top := {}
var sums := {"races": 0, "wins": 0, "streak": 0, "longest": 0}
## Cups on the shelf in the garage (RoadWeek), oldest first. They come along into New Game+.
var cups: Array[Dictionary] = []
## The most perfect shifts in a row in one run (ShiftRow), and where it was.
var row := {"n": 0, "day": 0, "car": "", "venue": ""}


static func group_of(text: String) -> String:
	for g in GROUPS:
		if text.contains(g[0]):
			return g[1]
	return "Other"


func money(text: String, amount: int) -> void:
	if amount == 0:
		return
	var g := group_of(text)
	if not books.has(g):
		books[g] = [0, 0]
	books[g][0 if amount > 0 else 1] += absi(amount)


func day_over(day: int, balance: int) -> void:
	days.append([day, balance])
	if days.size() > DAYS_KEEP:
		days = days.slice(days.size() - DAYS_KEEP)


## r: day, venue, kind, rival (id or ""), won, place, of, et, rt, mph, finish (m), car, pay.
func add_race(r: Dictionary) -> void:
	races.append(r)
	if races.size() > RACES_KEEP:
		races = races.slice(races.size() - RACES_KEEP)
	if float(r.et) > 0.0:
		for key in [_key(r.finish), _key(r.finish, r.car)]:
			if not top.has(key) or float(r.et) < float(top[key].et):
				top[key] = r
	if not r.kind in ["test", "qualifying", "road_week"]:
		sums.races += 1
		sums.wins += int(r.won)
		sums.streak = int(sums.streak) + 1 if r.won else 0
		sums.longest = maxi(sums.longest, sums.streak)


static func _key(finish_m: float, car := "") -> String:
	return ("%d %s" % [roundi(finish_m), car]).strip_edges()


## A run to the line, driven by you.
func note_row(run: DragRun, day: int, car: String, venue: String) -> void:
	var n: int = ShiftRow.of(run.car.shift_log).best
	if n > int(row.n):
		row = {"n": n, "day": day, "car": car, "venue": venue}


func wins() -> int:
	return sums.wins


## Won and lost against a driver: [w, l].
func against(rival: String) -> Array:
	var mine := races.filter(func(r): return r.rival == rival)
	var w: int = mine.filter(func(r): return r.won).size()
	return [w, mine.size() - w]


## The quickest run over a distance, or {}.
func best(finish_m: float, car := "") -> Dictionary:
	return top.get(_key(finish_m, car), {})


## Wins in a row: [now, longest].
func streaks() -> Array:
	return [sums.streak, sums.longest]


## car id -> {"runs", "wins", "best" (quarter), "pay"}, most raced first.
func by_car() -> Array:
	var out := {}
	for r in races:
		if not out.has(r.car):
			out[r.car] = {"car": r.car, "runs": 0, "wins": 0, "pay": 0}
		out[r.car].runs += 1
		out[r.car].wins += int(r.won)
		out[r.car].pay += int(r.pay)
	var list := out.values()
	list.sort_custom(func(a, b): return a.runs > b.runs)
	return list


func to_dict() -> Dictionary:
	return {"races": races.duplicate(true), "days": days.duplicate(true), "books": books.duplicate(true), "top": top.duplicate(true), "sums": sums.duplicate(), "cups": cups.duplicate(true), "row": row.duplicate()}


## A saved race, or {}.
static func _clean(r) -> Dictionary:
	if not (r is Dictionary) or not ["day", "place", "of", "et", "rt", "mph", "finish", "pay"].all(func(k): return Career._num(r.get(k))) \
			or not ["venue", "kind", "rival", "car"].all(func(k): return r.get(k) is String) or not (r.get("won") is bool):
		return {}
	var out := {"day": int(r.day), "venue": r.venue, "kind": r.kind, "rival": r.rival, "won": r.won, "place": int(r.place), "of": int(r.of), "et": float(r.et),
		"rt": float(r.rt), "mph": float(r.mph), "finish": float(r.finish), "car": r.car, "pay": int(r.pay)}
	if Career._num(r.get("round")):
		out["round"] = int(r.round)  # days start at 1 again in New Game+
	return out


static func from_dict(d) -> Records:
	var out := Records.new()
	if not (d is Dictionary):
		return out
	for r in d.races if d.get("races") is Array else []:
		var clean := _clean(r)
		if not clean.is_empty():
			out.add_race(clean)
	if d.get("top") is Dictionary:
		for k in d.top:
			var clean := _clean(d.top[k])
			if not clean.is_empty() and (not out.top.has(k) or clean.et < out.top[k].et):
				out.top[k] = clean
	out.cups = RoadWeek.clean_cups(d.get("cups"))
	var r = d.get("row")
	if r is Dictionary and Career._num(r.get("n")) and Career._num(r.get("day")) and r.get("car") is String and r.get("venue") is String and int(r.n) > 0 and int(r.n) < NetProtocol.MAX_GEARS:
		out.row = {"n": int(r.n), "day": int(r.day), "car": r.car, "venue": r.venue}
	if d.get("sums") is Dictionary:
		for k in out.sums:
			if Career._num(d.sums.get(k)):
				out.sums[k] = maxi(out.sums[k], int(d.sums[k])) if k != "streak" else int(d.sums[k])
	for x in d.days if d.get("days") is Array else []:
		if x is Array and x.size() == 2 and Career._num(x[0]) and Career._num(x[1]):
			out.days.append([int(x[0]), int(x[1])])
	if d.get("books") is Dictionary:
		for g in d.books:
			var v = d.books[g]
			if g is String and v is Array and v.size() == 2 and Career._num(v[0]) and Career._num(v[1]):
				out.books[g] = [int(v[0]), int(v[1])]
	return out
