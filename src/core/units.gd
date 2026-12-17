class_name Units
extends RefCounted
## Everything the player reads is metric: km/h, bar, metres. Inside, the game keeps the units its saves, ghosts and rules were
## made with (mph, psi), so this is the only place that turns one into the other.

const KMH_PER_MPH := 1.609344
const BAR_PER_PSI := 0.0689476


static func kmh(mph: float) -> float:
	return mph * KMH_PER_MPH


static func bar(psi: float) -> float:
	return psi * BAR_PER_PSI


static func psi(bar_: float) -> float:
	return bar_ / BAR_PER_PSI


## A strip's length: "402 m (1/4 mile)".
static func distance(m: float) -> String:
	for d in [[Timeslip.EIGHTH_M, "1/8 mile"], [Timeslip.QUARTER_M, "1/4 mile"], [Timeslip.HALF_M, "1/2 mile"], [Timeslip.MILE_M, "1 mile"]]:
		if absf(m - d[0]) < 1.0:
			return "%d m (%s)" % [roundi(m), d[1]]
	return "%d m" % roundi(m)
