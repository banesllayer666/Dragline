class_name Knock
extends RefCounted
## Fuel that burns by itself before the spark: boost, hot air, a lean mixture and an early spark bring it on, good fuel and cooling
## keep it away. One number says how far off it is, the room, in points: above 0 nothing happens at all; below, power goes and the
## engine wears much faster; far below, pistons break.
## The room of an ordinary night (20 °C, engine at its right temperature) is in CarSpec.knock_room; Conditions and EngineHeat move it.

## Room of an engine without boost on pump petrol.
const BASE := 7.7
## Every psi takes this much of it...
const PER_PSI := 0.276
## ...and those over this share of what the turbo can give much more: it heats the air more than it squeezes it.
const PUSHED_FROM := 0.8
const PER_PSI_PUSHED := 0.7
## Per point of air/fuel leaner than the engine likes, and what a richer one gives back, up to RICH_MOST.
const PER_LEAN := 1.2
const PER_RICH := 0.9
const RICH_MOST := 1.2
## Per degree of advance over the best, and what a later spark gives back, up to LATE_MOST.
const PER_EARLY := 0.5
const PER_LATE := 0.25
const LATE_MOST := 1.2
## Per °C of air over an ordinary night, and per °C of engine over its best.
const PER_AIR_C := 0.05
const PER_ENGINE_C := 0.04

## Power that goes with every point below 0, and the most that can.
const LOSS := 0.04
const LOSS_MOST := 0.3
## Wear of the parts that take the beating: × (1 + this × points below 0).
const WEAR := 1.2
const BEATEN: PackedStringArray = ["short_block", "heads", "power_adder"]
## From here a piston may go, more likely with every point.
const BREAKS_FROM := 3.5
const BREAKS := 0.1
const BREAKS_PER := 0.12
const PISTON := "broken_piston"
## Less room than this shows on the plugs before anything is lost.
const CLOSE := 0.7
## Room of a car that can't knock: an electric one, or a rival's, who knows which fuel theirs needs.
const NEVER := 50.0


## How far `b` is from knocking with tune `t` on an ordinary night.
static func room(b: CarBuild, fx: Dictionary, t: Tune) -> float:
	if b.model.is_electric() or b.knock_free:
		return NEVER
	var out := BASE + float(fx.get("knock_margin", 0.0)) + float(Fuel.of(t.fuel).knock)
	if b.parts.has("power_adder"):  # without boost no setting brings an engine anywhere near it
		out -= PER_PSI * t.boost_psi + PER_PSI_PUSHED * maxf(0.0, t.boost_psi - PUSHED_FROM * float(fx.get("boost_max_psi", 0.0)))
		var lean := t.afr - b.best_afr()
		out -= PER_LEAN * lean if lean > 0.0 else -minf(RICH_MOST, PER_RICH * -lean)
		var early := t.ignition_adv_deg - b.best_adv()
		out -= PER_EARLY * early if early > 0.0 else -minf(LATE_MOST, PER_LATE * -early)
	return snappedf(out, 0.001)


## Points below 0: 0 = it doesn't knock.
static func over(room_left: float) -> float:
	return maxf(0.0, -room_left)


static func power_left(room_left: float) -> float:
	return 1.0 - minf(LOSS_MOST, LOSS * over(room_left))


## Moves the room of a car that is about to run, and takes or gives back the power that goes with it.
static func shift(s: CarSpec, by: float) -> void:
	if by == 0.0 or s.knock_room >= NEVER:
		return
	var before := power_left(s.knock_room)
	s.knock_room += by
	CarBuild._scale_curve(s, power_left(s.knock_room) / before)


static func wear(slot: String, over_by: float) -> float:
	return 1.0 + WEAR * over_by if BEATEN.has(slot) else 1.0


## Whether a run that knocked that badly cost a piston. No dice are thrown for a run that didn't.
static func breaks_piston(b: CarBuild, over_by: float, rng: RandomNumberGenerator) -> bool:
	if over_by < BREAKS_FROM or b.has_fault(PISTON):
		return false
	return rng.randf() < BREAKS + BREAKS_PER * (over_by - BREAKS_FROM)


## The most boost that doesn't knock with the fuel and the cooling on the car, at the engine's best mixture and advance or (`tuned` off)
## with those it has.
static func safe_boost(b: CarBuild, cond: Conditions = null, tuned := true) -> float:
	var fx := b.effects()
	var top := float(fx.get("boost_max_psi", 0.0)) if b.parts.has("power_adder") else 0.0
	var was := b.tune
	b.tune = b.clamped_tune()
	var psi := top
	while psi > 0.0:
		b.tune.boost_psi = psi
		if tuned:
			b.tune.afr = b.best_afr()
			b.tune.ignition_adv_deg = b.best_adv()
		if room(b, fx, b.tune) - (PER_AIR_C * (cond.air_c - Conditions.STD_AIR_C) if cond != null else 0.0) >= 0.0:
			break
		psi = maxf(0.0, psi - 0.25)
	b.tune = was
	return psi


## One line about a car that knocks, or "".
static func words(room_left: float) -> String:
	if over(room_left) < 0.1:
		return ""
	return "It knocks: %d%% of the power is lost" % maxi(1, roundi((1.0 - power_left(room_left)) * 100.0))
