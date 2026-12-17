class_name Lanes
extends RefCounted
## The two lanes of a strip or a street are never quite the same: more or less grip where the cars leave, and sometimes a bump.
## Rolled once a night (roll), carried and saved by Conditions, put into a car by Conditions.apply() and felt in CarSim. The
## player never gets the numbers: they see the rubber, hear what happened to others, and feel their own run (LaneChoice).
## Like the springs (CarSim) a lane takes or gives a share of the push and the wheels don't feel it: as plain grip, three percent
## less would leave most cars untouched and send the ones on the edge up in smoke.
## What doesn't know about lanes (the odds, dial-ins, eight cars at once, friends' races) uses neither: exactly 1 and no bump.

const LEFT := 0
const RIGHT := 1
## Alone on the track you are in this one.
const SOLO := RIGHT

## × push where the cars leave, against the same track with equal lanes.
const LOWEST := 0.97
const HIGHEST := 1.02
## All of it up to here, then less and less: further down nobody has burnt rubber into the road.
const FULL_M := 10.0
const GONE_M := 40.0
const BUMP_CHANCE := 0.3
const BUMP_FROM_M := 12.0
const BUMP_TO_M := 60.0
const BUMP_LONG_M := 2.5
## × push while the tyres are half in the air over it.
const BUMP_GRIP := 0.5

## Off in the test suite, whose races count on equal lanes; its own tests switch it on.
static var enabled := true


## Tonight's lanes. `dice` is never the career's own, so the same career still brings the same days.
static func roll(c: Conditions, dice: RandomNumberGenerator) -> void:
	if not enabled:
		return
	for lane in 2:
		c.lane_grip[lane] = snappedf(dice.randf_range(LOWEST, HIGHEST), 0.001)
		var bumpy := dice.randf() < BUMP_CHANCE
		var at := snappedf(dice.randf_range(BUMP_FROM_M, BUMP_TO_M), 0.5)
		c.lane_bump[lane] = at if bumpy else 0.0


## × push of a car `at_m` metres from where it left. Only + - * /: the same on every machine.
static func grip_at(s: CarSpec, at_m: float) -> float:
	var g := 1.0 + (s.lane_grip - 1.0) * clampf((GONE_M - at_m) / (GONE_M - FULL_M), 0.0, 1.0)
	if s.bump_at_m > 0.0 and at_m >= s.bump_at_m and at_m < s.bump_at_m + BUMP_LONG_M:
		g *= BUMP_GRIP
	return g


## How dark the rubber of a lane is drawn: 1 as it always was, less on a lane with less grip.
static func ink(grip: float) -> float:
	return clampf(1.0 + (grip - 1.0) * 24.0, 0.2, 1.5)


## Roughly what a lane costs over a run, in seconds (below 0 it gives some), as somebody who knows it all would say.
static func cost_s(c: Conditions, lane: int) -> float:
	var out := (1.0 - c.lane_grip[lane]) * 2.0
	if c.lane_bump[lane] > 0.0:
		out += lerpf(0.07, 0.02, clampf((c.lane_bump[lane] - BUMP_FROM_M) / (BUMP_TO_M - BUMP_FROM_M), 0.0, 1.0))
	return out
