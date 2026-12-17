class_name Fuel
extends RefCounted
## What is in the tank. Better fuel takes more boost before the engine knocks and gives a little power, but every run costs
## money and some of it needs far more flow than the fuel system was made for.

const PUMP := 0
const RACE := 1
const E85 := 2
const METHANOL := 3

## For Tune.fuel, in order. "price": dollars a run in a career (the sandbox pays nothing). "knock": points of room before knocking
## (see Knock). "power": × torque. "flow": how much more of it has to flow than of petrol. "wear": × wear of the fuel system.
const ALL: Array[Dictionary] = [
	{"id": "pump", "name": "Pump petrol", "price": 0, "knock": 0.0, "power": 1.0, "flow": 1.0, "wear": 1.0,
		"what": "Free, and fine for most cars. Very high boost makes it knock."},
	{"id": "race", "name": "Race fuel", "price": 35, "knock": 3.0, "power": 1.01, "flow": 1.0, "wear": 1.0,
		"what": "Takes high boost with the fuel system you have. The dearest by the run."},
	{"id": "e85", "name": "E85", "price": 12, "knock": 4.5, "power": 1.02, "flow": 1.3, "wear": 1.0,
		"what": "Cheap and takes a lot of boost, but a third more of it has to flow: it needs a bigger fuel system."},
	{"id": "methanol", "name": "Methanol", "price": 25, "knock": 7.0, "power": 1.05, "flow": 2.0, "wear": 3.0,
		"what": "Never knocks and gives the most power. It needs double the fuel system, and eats it."},
]


static func of(i: int) -> Dictionary:
	return ALL[clampi(i, 0, ALL.size() - 1)]


## What a run on it costs: nothing in the sandbox.
static func price(i: int, career: Career) -> int:
	return int(of(i).price) if career != null else 0


## The fuel the next run really burns: pump petrol when the career can't pay for what the tune asks.
static func burns(b: CarBuild, career: Career) -> int:
	var i := b.clamped_tune().fuel
	return i if price(i, career) == 0 or career.can_afford(price(i, career)) else PUMP


## What to tell the player when that isn't the fuel they chose, or "".
static func short_of_money(b: CarBuild, career: Career) -> String:
	var want := b.clamped_tune().fuel
	if burns(b, career) == want:
		return ""
	return "No money for %s: you run on pump petrol" % (of(want).name if want == E85 else str(of(want).name).to_lower())


## Power the fuel system can feed with this fuel.
static func feeds_hp(b: CarBuild, fx: Dictionary, i: int) -> float:
	if b.model.is_electric():
		return INF
	return float(fx.get("fuel_support_hp", INF)) * (1.0 + b.line_perf("fuel_system")) / float(of(i).flow)


## Whether the engine asks for more than the fuel system gives: it runs lean at the top.
static func starved(b: CarBuild) -> bool:
	var s := b.to_spec(false)
	var made := CarBuild.peak_hp(s) / Knock.power_left(s.knock_room) / maxf(0.1, b.power_tweak)
	return made > feeds_hp(b, b.effects(), b.clamped_tune().fuel) + 0.5


## The cheapest fuel this car doesn't knock on as it is set up.
static func needed(b: CarBuild) -> int:
	var was := b.tune.fuel
	var found := METHANOL
	for i in [PUMP, E85, RACE, METHANOL]:
		b.tune.fuel = i
		if b.to_spec(false).knock_room >= 0.0 and not (i != PUMP and starved(b)):
			found = i
			break
	b.tune.fuel = was
	return found if found != METHANOL else RACE
