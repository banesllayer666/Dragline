class_name NextGhost
extends RefCounted
## Which recorded pass to race: your best one, or the next one up, the ghost just quicker than your best. Beat it and the one
## after it is loaded. Three house ghosts, driven by AiDriver in the very same car, are always there, also without a server.

const NOBODY := ""
const BEST := "best"
const NEXT := "next"
## What the player can choose, in the order the list shows them.
const CHOICES := [[NEXT, "The next ghost up"], [BEST, "Your best run"], [NOBODY, "Nobody"]]

## Slowest first. "early": rpm before the lamp, "error": how much that varies, "nos": the gear it comes on (0 = never), "foot".
const HOUSE := [
	{"name": "Easy ghost", "early": 700.0, "error": 350.0, "nos": 0, "foot": 0.95},
	{"name": "Good ghost", "early": 250.0, "error": 200.0, "nos": 2, "foot": 1.0},
	{"name": "Very good ghost", "early": 0.0, "error": 40.0, "nos": 1, "foot": 1.0},
]
const MOST_S := 60.0

## Ghosts of the friends ladder that were asked for during this visit.
var fetched: Array[Dictionary] = []
var _house: Array[Dictionary] = []


## The slowest of `pool` that is quicker than `et` (0 = no time yet: the slowest of all), or {} when nobody is.
static func after(pool: Array, et: float) -> Dictionary:
	var out := {}
	for g in pool:
		if (et <= 0.0 or float(g.et) < et) and (out.is_empty() or float(g.et) > float(out.et)):
			out = g
	return out


## `mine` = your best as a ghost, or {}; `et` = its time when there is one without a ghost (a red light on a test drive).
static func choose(how: String, mine: Dictionary, pool: Array, et := 0.0) -> Dictionary:
	if how == NOBODY:
		return {}
	var next := after(pool, float(mine.get("et", et))) if how == NEXT else {}
	return next if not next.is_empty() else mine


# --- house ghosts ---------------------------------------------------------------------------

## A pass of house driver `k` in that car. The same car, distance and seed always give the same pass.
static func house_run(k: int, spec: CarSpec, finish_m: float, seed: int) -> Dictionary:
	var h: Dictionary = HOUSE[k]
	var p := AiProfile.new()
	p.reaction_mean_s = 0.05
	p.reaction_spread_s = 0.0
	p.shift_error_rpm = h.error
	p.nos_from_gear = h.nos
	var driver := AiDriver.new(p, seed * 8 + k)
	driver.shift_offset_rpm = -float(h.early)
	var run := DragRun.new(spec, ChristmasTree.TreeType.PRO, seed)
	run.finish_m = finish_m
	while run.phase != DragRun.Phase.FINISHED and run.time_s < MOST_S:
		var i := driver.input_for(run)
		if run.phase == DragRun.Phase.RUNNING:
			i.throttle *= float(h.foot)
		run.step(i, 1.0 / 120.0)
	var g := Ghost.of(run, Livery.new())
	if not g.is_empty():
		g["name"] = h.name
		g["house"] = true
	return g


## Puts the names in the order of their times: an easy ghost is never the quickest one.
static func in_order(ghosts: Array[Dictionary]) -> Array[Dictionary]:
	ghosts.sort_custom(func(a, b): return a.et > b.et)
	for i in ghosts.size():
		ghosts[i].name = HOUSE[i + HOUSE.size() - ghosts.size()].name
	return ghosts


static func house(spec: CarSpec, finish_m: float, seed: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in HOUSE.size():
		var g := house_run(k, spec, finish_m, seed)
		if not g.is_empty():
			out.append(g)
	return in_order(out)


# --- test drives ----------------------------------------------------------------------------

## The ghost for a test drive over `finish_m` in your car as it runs tonight.
func for_test(how: String, spec: CarSpec, finish_m: float) -> Dictionary:
	if how == NOBODY:
		return {}
	var quarter := finish_m == Timeslip.QUARTER_M
	var mine: Dictionary = Session.test_best(finish_m).get("ghost", {})
	var kept := Net.own_best.run_of("You", Ghost.car_class(spec)) if quarter else {}  # of another day, maybe in another car
	if how == BEST:
		return mine if not mine.is_empty() else kept
	if _house.is_empty():
		_house = house(Trouble.without(spec), finish_m, 7)
	var pool: Array = _house.duplicate()
	if quarter:
		take_fetched(Ghost.car_class(spec))
		pool.append_array(fetched)
		if not kept.is_empty():
			pool.append(kept)
	return choose(how, mine, pool, float(Session.test_best(finish_m).get("et", 0.0)))


## Asks the friends server for the ghost just ahead of `et` on its ladder; it is there for the run after this one.
static func ask_ladder(car_class: String, et: float) -> void:
	if Net.state != Net.State.ONLINE:
		return
	var rows = Net.ladder.get(car_class)
	var me := Net.player_name(Net.my_id)
	var others: Array = rows.filter(func(r): return r is Dictionary and NetProtocol.is_number(r.get("et")) and r.get("name") is String and r.name != me) if rows is Array else []
	var row := after(others, et)
	if not row.is_empty():
		Net.send({"t": "get_ghost", "name": row.name, "class": car_class})


func take_fetched(car_class: String) -> void:
	if Net.ghost.is_empty():
		return
	var g := Net.ghost
	Net.ghost = {}
	if Ghost.car_class(NetProtocol.spec_from_dict(g.car)) == car_class and not fetched.any(func(f): return f.name == g.name and f.et == g.et):
		fetched.append(g)
