class_name GrudgeRace
extends MultiRace
## A race of one against one by what the two drivers agreed (GrudgeTerms): one may start some metres ahead of the line, or have
## the break: they leave when they like, and the other may go as soon as they move. Whoever leaves before that has lost, as
## with a red light. Nobody measures it: the result is who was first, and by how many cars it looked.

## A tree that won't go green by itself.
const NEVER_S := 10000.0
## Distance behind at the line, in cars, and how it is told.
const CAR_M := 4.6
const GAPS := [[0.2, "inches behind"], [0.75, "half a car behind"], [1.25, "one car behind"], [1.75, "a car and a half behind"], [2.5, "two cars behind"],
	[3.5, "three cars behind"], [6.0, "four or five cars behind"], [12.0, "a long way behind"], [INF, "out of sight"]]

## The lane that may leave first (-1 = both on the flag), and whether it leaves by hand: then there is nothing to wait for.
var break_lane := -1
var by_hand := false
## The one with the break is on their way.
var gone := false


## `ahead`: metres each lane starts in front of the line.
func _init(specs: Array[CarSpec], race_seed: int, finish := Timeslip.QUARTER_M, ahead: Array = [], p_break := -1, p_by_hand := false) -> void:
	super(specs, ChristmasTree.TreeType.FLAG, race_seed, finish)
	break_lane = p_break
	by_hand = p_by_hand
	for k in mini(ahead.size(), lanes.size()):
		lanes[k].finish_m = finish - float(ahead[k])
		if float(ahead[k]) > 0.0:
			specs[k].bump_at_m = maxf(0.0, specs[k].bump_at_m - float(ahead[k]))  # nearer, or behind them


func step(inputs: Array[RunInput], dt: float) -> void:
	super(inputs, dt)
	if break_lane < 0 or tree == null or gone or lanes[break_lane].phase < DragRun.Phase.RUNNING:
		return
	gone = true
	tree = _now()
	var other := lanes[1 - break_lane]
	if other.phase == DragRun.Phase.TREE:
		other.arm(tree)


func _maybe_arm() -> void:
	super()
	if tree == null or break_lane < 0:
		return
	var first := lanes[break_lane]
	var other := lanes[1 - break_lane]
	var both := first.phase == DragRun.Phase.TREE and other.phase == DragRun.Phase.TREE
	if by_hand and first.phase == DragRun.Phase.TREE:
		tree = _now()
		first.arm(tree)
	if both:
		other.arm(ChristmasTree.new(ChristmasTree.TreeType.FLAG, time_s + NEVER_S))
	else:
		break_lane = -1  # one of them never lined up: nobody to wait for


## A flag that has just dropped.
func _now() -> ChristmasTree:
	return ChristmasTree.new(ChristmasTree.TreeType.FLAG, time_s - ChristmasTree.PRO_DELAY_S)


## Who was at the line first: the two may have started by different flags, so it goes by the clock nobody sees.
func results() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for k in lanes.size():
		var e := RaceRules.entry_for(lanes[k], k)
		if not e.dnf:
			e.total_s += lanes[k].timeslip.reference_time_s
		if e.red_light:
			e.reason = "Left too soon"
		entries.append(e)
	return RaceRules.rank_entries(entries)


## How far behind the first one the second was, in words, or why they didn't get there.
func told(row: Dictionary) -> String:
	if int(row.place) == 1:
		return "first"
	if row.dnf or row.red_light:
		return str(row.reason)
	var first: Dictionary = results()[0]
	if first.dnf or first.red_light:
		return ""
	return words(behind_m(int(row.lane), float(first.total_s)) / CAR_M)


## Metres lane `k` had left to the line at `at_s`.
func behind_m(k: int, at_s: float) -> float:
	var run := lanes[k]
	var log := run.data_log
	var t := (at_s - run.launch_time_s()) * DataLog.SAMPLE_HZ
	var i := clampi(int(t), 0, maxi(0, log.size() - 2))
	if log.size() < 2:
		return run.finish_m
	var gone_m := lerpf(log.distance_m[i], log.distance_m[i + 1], clampf(t - i, 0.0, 2.0))
	return maxf(0.0, run.finish_m - run.launch_front_m() - gone_m)


static func words(cars: float) -> String:
	for g in GAPS:
		if cars < float(g[0]):
			return g[1]
	return GAPS[-1][1]
