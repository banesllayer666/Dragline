class_name Conditions
extends RefCounted
## One night's weather and track: air density changes power, track temperature, prep and rain
## change grip. A standard night (20 °C, 50 %, sea level, track 35 °C, prepped, dry) changes
## nothing, so every balance number is a standard-night number.

const STD_AIR_C := 20.0
const STD_HUMIDITY := 50.0
const STD_TRACK_C := 35.0
## Boosted engines feel this share of a change in air density.
const BOOST_SENSITIVITY := 0.5
const GRIP_BEST_LOW_C := 30.0
const GRIP_BEST_HIGH_C := 45.0
const GRIP_COLD_PER_C := 0.006
const GRIP_HOT_PER_C := 0.004
const GRIP_COLD_FLOOR := 0.85
const GRIP_HOT_FLOOR := 0.88
const STREET_GRIP := 0.88
const WET_GRIP := 0.55
const RAIN_CHANCE := 0.15

var air_c := STD_AIR_C
var humidity_pct := STD_HUMIDITY
var altitude_m := 0.0
var track_c := STD_TRACK_C
var prepped := true
var wet := false
## A surprise on the track tonight (oil, fresh prep): × grip.
var grip_mult := 1.0
## Grip of the left and the right lane where the cars leave, and how far out each has a bump (0 = none): see Lanes.
var lane_grip: Array[float] = [1.0, 1.0]
var lane_bump: Array[float] = [0.0, 0.0]


static func standard() -> Conditions:
	return Conditions.new()


static func roll(rng: RandomNumberGenerator) -> Conditions:
	var c := Conditions.new()
	c.air_c = snappedf(rng.randf_range(5.0, 35.0), 0.5)
	c.humidity_pct = roundf(rng.randf_range(20.0, 90.0))
	c.track_c = c.air_c + snappedf(rng.randf_range(0.0, 15.0), 0.5)
	c.wet = rng.randf() < RAIN_CHANCE
	return c


## The same night on the street: no track prep.
func street() -> Conditions:
	var c := Conditions.from_dict(to_dict())
	c.prepped = false
	return c


func air_density_ratio() -> float:
	return _density(air_c, humidity_pct, altitude_m) / _density(STD_AIR_C, STD_HUMIDITY, 0.0)


func power_factor(boost_psi: float) -> float:
	var r := air_density_ratio()
	return r if boost_psi <= 0.0 else 1.0 + (r - 1.0) * BOOST_SENSITIVITY


func grip_factor() -> float:
	var g := 1.0
	if track_c < GRIP_BEST_LOW_C:
		g = maxf(GRIP_COLD_FLOOR, 1.0 - (GRIP_BEST_LOW_C - track_c) * GRIP_COLD_PER_C)
	elif track_c > GRIP_BEST_HIGH_C:
		g = maxf(GRIP_HOT_FLOOR, 1.0 - (track_c - GRIP_BEST_HIGH_C) * GRIP_HOT_PER_C)
	if not prepped:
		g *= STREET_GRIP
	if wet:
		g *= WET_GRIP
	return g * grip_mult


func has_equal_lanes() -> bool:
	return lane_grip[0] == 1.0 and lane_grip[1] == 1.0 and lane_bump[0] == 0.0 and lane_bump[1] == 0.0


## A copy of `spec` as it runs tonight (the original is not changed), in one of the two lanes or, with -1, in neither:
## the same for everybody.
func apply(spec: CarSpec, lane := -1) -> CarSpec:
	var s: CarSpec = spec.duplicate(true)
	if lane >= 0:
		s.lane_grip = lane_grip[lane]
		s.bump_at_m = lane_bump[lane]
	var p := power_factor(spec.boost_psi)
	if p != 1.0:
		var curve := PackedVector2Array()
		for pt in s.torque_curve:
			curve.append(Vector2(pt.x, pt.y * p))
		s.torque_curve = curve
	Knock.shift(s, (STD_AIR_C - air_c) * Knock.PER_AIR_C)  # hot air brings knock closer, cold air keeps it away
	s.tyre_grip *= grip_factor()
	s.track_grip = grip_factor()
	s.air_density *= air_density_ratio()
	s.track_c = track_c
	return s


func summary() -> String:
	return "%d°C %d%% %dm, track %d°C, %s, %s" % [roundi(air_c), roundi(humidity_pct), roundi(altitude_m),
		roundi(track_c), "prepped" if prepped else "street", "WET" if wet else "dry"]


func to_dict() -> Dictionary:
	var d := {"air_c": air_c, "humidity_pct": humidity_pct, "altitude_m": altitude_m, "track_c": track_c,
		"prepped": prepped, "wet": wet, "grip_mult": grip_mult}
	if not has_equal_lanes():
		d["lane_grip"] = lane_grip.duplicate()
		d["lane_bump"] = lane_bump.duplicate()
	return d


static func from_dict(d) -> Conditions:
	if not (d is Dictionary):
		return null
	var c := Conditions.new()
	for k in ["air_c", "humidity_pct", "altitude_m", "track_c"]:
		var v = d.get(k)
		if not ((v is float or v is int) and is_finite(float(v))):
			return null
		c.set(k, float(v))
	if not (d.get("prepped") is bool) or not (d.get("wet") is bool):
		return null
	c.prepped = d.prepped
	c.wet = d.wet
	var gm = d.get("grip_mult", 1.0)
	c.grip_mult = clampf(float(gm), 0.5, 1.2) if (gm is float or gm is int) and is_finite(float(gm)) else 1.0
	c.humidity_pct = clampf(c.humidity_pct, 0.0, 100.0)
	c.altitude_m = clampf(c.altitude_m, -500.0, 5000.0)
	c.air_c = clampf(c.air_c, -40.0, 60.0)
	c.track_c = clampf(c.track_c, -40.0, 80.0)
	for f in [["lane_grip", 0.9, 1.1], ["lane_bump", 0.0, 200.0]]:  # nights from before the lanes differed have none
		var two = d.get(f[0])
		if two is Array and two.size() == 2 and two.all(func(x): return (x is float or x is int) and is_finite(float(x))):
			for lane in 2:
				c.get(f[0])[lane] = clampf(float(two[lane]), f[1], f[2])
	return c


## Moist-air density in kg/m³.
static func _density(t_c: float, rh_pct: float, alt_m: float) -> float:
	var t_k := t_c + 273.15
	var p := 101325.0 * pow(1.0 - 2.25577e-5 * alt_m, 5.25588)
	var e := rh_pct / 100.0 * 610.78 * pow(10.0, 7.5 * t_c / (t_c + 237.3))
	return (p - e) / (287.058 * t_k) + e / (461.495 * t_k)


## A night in `region` at `venue`: the region's ranges, altitude and rain; street spots aren't prepped.
static func roll_for(rng: RandomNumberGenerator, region: Region, venue: Venue) -> Conditions:
	var c := Conditions.new()
	c.air_c = snappedf(rng.randf_range(region.air_min_c, region.air_max_c), 0.5)
	c.humidity_pct = roundf(rng.randf_range(region.humidity_min, region.humidity_max))
	c.altitude_m = region.altitude_m
	c.track_c = c.air_c + snappedf(rng.randf_range(0.0, 15.0), 0.5)
	c.wet = rng.randf() < region.rain_chance
	c.prepped = venue == null or venue.legal
	return c
