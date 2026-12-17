class_name EngineHeat
extends RefCounted
## The engine's temperature from one run to the next in an event with several rounds. Every run heats it, waiting cools it, and a hot
## one makes less power and knocks sooner. A single race always starts with a good engine (GOOD_C), so this only matters in long events.

const GOOD_C := 90.0
const BEST_LOW_C := 80.0
const BEST_HIGH_C := 95.0
const HOTTEST_C := 135.0
## Power a boiling engine has lost, and a stone cold one (at COLDEST_C).
const HOT_LOSS := 0.06
const COLD_LOSS := 0.03
const COLDEST_C := 20.0
## °C a run adds to an engine as it left the factory, and for every time its power again.
const RUN_C := 8.0
const RUN_C_PER_POWER := 4.5
const POWER_MOST := 3.0
## Share more for every °C the night is warmer than usual.
const PER_AIR_C := 0.012
## What the car loses in a minute standing still, as a share of what it is above the air.
const COOL_PER_MIN := 0.012
## Driving back and lining up again takes this long even without a pit stop.
const TURNAROUND_MIN := 4.0
const WAIT_STEP_MIN := 5.0
## What a bag of ice does, and costs.
const ICE_C := 25.0
const ICE_PRICE := 20
## Minutes a strip's programme leaves you in a whole bracket; a rival gives you one of these.
const PROGRAMME_MIN := 20.0
const PATIENCE: PackedFloat32Array = [10.0, 15.0, 20.0]


## × torque at that temperature.
static func power(c: float) -> float:
	if c > BEST_HIGH_C:
		return 1.0 - HOT_LOSS * pow(clampf((c - BEST_HIGH_C) / (HOTTEST_C - BEST_HIGH_C), 0.0, 1.0), 1.5)
	return 1.0 - COLD_LOSS * clampf((BEST_LOW_C - c) / (BEST_LOW_C - COLDEST_C), 0.0, 1.0)


## Puts the engine's temperature into a car that is about to run.
static func apply(s: CarSpec, c: float) -> void:
	CarBuild._scale_curve(s, power(c) / power(s.engine_c))
	Knock.shift(s, Knock.PER_ENGINE_C * (maxf(0.0, s.engine_c - BEST_HIGH_C) - maxf(0.0, c - BEST_HIGH_C)))
	s.engine_c = c


## The temperature after a run: more with power over the factory's (nitrous counts) and on a warm night.
static func after_run(b: CarBuild, c: float, air_c := Conditions.STD_AIR_C) -> float:
	if b.model.is_electric():
		return c
	var s := b.to_spec(false)
	var more := clampf((CarBuild.peak_hp(s) + s.nos_hp) / maxf(1.0, CarBuild.peak_hp(b.model.base_spec)) - 1.0, 0.0, POWER_MOST)
	var by := (RUN_C + RUN_C_PER_POWER * more) * maxf(0.2, 1.0 + float(b.effects().heat_add)) * maxf(0.5, 1.0 + PER_AIR_C * (air_c - Conditions.STD_AIR_C))
	return minf(HOTTEST_C, c + by)


static func cooled(b: CarBuild, c: float, minutes: float, air_c := Conditions.STD_AIR_C) -> float:
	return air_c + (c - air_c) * exp(-COOL_PER_MIN * (1.0 + float(b.effects().cool_rate_add)) * minutes)


## Power lost in the third round of an event by somebody who never waits.
static func final_loss(b: CarBuild) -> float:
	var c := GOOD_C
	for i in 2:
		c = cooled(b, after_run(b, c), TURNAROUND_MIN)
	return 1.0 - power(c)


static func words(c: float) -> String:
	var lost := roundi((1.0 - power(c)) * 100.0)
	var how := "just right" if c >= BEST_LOW_C and c <= BEST_HIGH_C else ("cold" if c < BEST_LOW_C else ("warm" if lost < 1 else "hot"))
	return "Engine %d°C: %s%s" % [roundi(c), how, ", %d%% less power" % lost if lost > 0 else ""]


# --- the pits of an event -----------------------------------------------------------

static func _air(ev: RaceEvent) -> float:
	return ev.conditions.air_c if ev.conditions != null else Conditions.STD_AIR_C


## Your car comes back from a run of `ev`: hotter, less what the way back and lining up again take away.
static func ran(ev: RaceEvent, b: CarBuild) -> void:
	if b.model.is_electric():
		return  # no engine to keep warm
	ev.engine_c = cooled(b, after_run(b, ev.engine_c, _air(ev)), TURNAROUND_MIN, _air(ev))
	ev.iced = false


## Minutes the others wait for you in all rounds of the event together: spend them where they count.
static func patience(ev: RaceEvent) -> float:
	if ev.format == "best_of_3":
		for e in ev.entrants:
			if not e.is_human and e.profile != null:
				return PATIENCE[absi(str(e.profile.id).hash()) % PATIENCE.size()]
	return PROGRAMME_MIN


static func minutes_left(ev: RaceEvent) -> float:
	return maxf(0.0, patience(ev) - ev.waited_min)


static func waiting(ev: RaceEvent) -> String:
	var left := roundi(minutes_left(ev))
	if ev.format == "best_of_3":
		for e in ev.entrants:
			if not e.is_human:
				return "%s won't wait any longer" % e.name if left < WAIT_STEP_MIN else "%s waits %d more minutes tonight" % [e.name, left]
	return "You have to race now: the programme is full" if left < WAIT_STEP_MIN else "The programme leaves you %d more minutes tonight" % left


## Lets the engine cool for a while; "" or why not.
static func wait(ev: RaceEvent, b: CarBuild) -> String:
	if minutes_left(ev) < WAIT_STEP_MIN:
		return waiting(ev)
	ev.waited_min += WAIT_STEP_MIN
	ev.engine_c = cooled(b, ev.engine_c, WAIT_STEP_MIN, _air(ev))
	return ""


## Ice on the engine, once a round: quick, and for money. "" or why not.
static func ice(ev: RaceEvent, b: CarBuild, career: Career) -> String:
	if not b.effects().get("ice", false):
		return "Only an ice-box intercooler takes ice"
	if ev.iced:
		return "It is full of ice already"
	if career != null and not career.spend(ICE_PRICE, "Ice for the engine"):
		return "Not enough money for ice"
	ev.iced = true
	ev.engine_c = maxf(_air(ev), ev.engine_c - ICE_C)
	return ""
