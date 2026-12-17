class_name TodaysRun
extends RefCounted
## One race a day, the same for everybody: the date alone gives the car, its parts and settings, the strip, the weather and the
## distance. Nothing of it comes from lists that grow: cars and places are named in this file, and the dice are our own, so the
## same date is the same run on every machine. Days are counted from 1970 in world time (UTC).

const TRIES := 3
const DAY_S := 86400
## Boards and tries are kept this many days.
const KEEP_DAYS := 7
## A server takes a run of the day before, and one of the day after when its own clock is this close to midnight.
const CLOCKS_DIFFER_S := 600
## A time this much quicker than a faultless computer driver's is not believed.
const BEST_POSSIBLE := 0.9
## Between a run's time and what its samples say.
const SAMPLES_DIFFER_S := 0.05
const MONTHS: PackedStringArray = ["%d January %d", "%d February %d", "%d March %d", "%d April %d", "%d May %d", "%d June %d", "%d July %d", "%d August %d",
	"%d September %d", "%d October %d", "%d November %d", "%d December %d"]

## [place, its distances, air from and to, humidity from and to, altitude, is the track prepared].
const PLACES := [
	["harlan_dragway", [402.336, 804.672], 8.0, 32.0, 35.0, 75.0, 150.0, true],
	["sundown_speedway", [402.336, 804.672], 24.0, 42.0, 10.0, 35.0, 900.0, true],
	["bayside", [402.336], 12.0, 32.0, 60.0, 95.0, 0.0, true],
	["alpenfeld_airfield", [402.336, 804.672], 2.0, 20.0, 40.0, 80.0, 1400.0, true],
	["sol_dragway", [402.336], 25.0, 37.0, 65.0, 95.0, 5.0, true],
	["karsk_proving", [402.336, 804.672], -15.0, 3.0, 45.0, 85.0, 60.0, true],
	["finals_raceway", [402.336], 15.0, 25.0, 40.0, 60.0, 100.0, true],
	["mill_road", [201.168], 8.0, 32.0, 35.0, 75.0, 150.0, false],
	["county_fair", [201.168], 8.0, 32.0, 35.0, 75.0, 150.0, false],
	["canyon_dam", [402.336], 24.0, 42.0, 10.0, 35.0, 900.0, false],
	["dry_lake", [402.336, 804.672], 24.0, 42.0, 10.0, 35.0, 900.0, false],
	["container_yard", [201.168], 12.0, 32.0, 60.0, 95.0, 0.0, false],
	["neon_row", [201.168], 12.0, 32.0, 60.0, 95.0, 0.0, false],
	["wangan", [402.336, 804.672], 12.0, 32.0, 60.0, 95.0, 0.0, false],
	["old_runway", [402.336], 2.0, 20.0, 40.0, 80.0, 1400.0, false],
	["cane_road", [402.336], 25.0, 37.0, 65.0, 95.0, 5.0, false],
	["old_malecon", [201.168], 25.0, 37.0, 65.0, 95.0, 5.0, false],
	["rail_yard", [402.336], -15.0, 3.0, 45.0, 85.0, 60.0, false],
]

## The cars, each with two sets of parts and the settings a tuner found for them (tools/gen_today.gd). Only cars with pictures from every side.
## Adding or moving a car here gives every date another run, so only do it in a version that shares no board with the one before.
const CARS := [
	{"id": "vortek_stinger_gt", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust", "frame_connectors"], {"afr": 12.5, "boost_psi": 0, "final_drive": 4.1, "ignition_adv_deg": 5, "launch_rpm": 5400, "rev_limiter_rpm": 7000, "shift_light_rpm": 6850}],
		[["drag_radial", "t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_shocks", "frame_connectors"], {"afr": 12.1, "boost_psi": 12, "final_drive": 4.1, "ignition_adv_deg": 2, "launch_rpm": 5150, "rev_limiter_rpm": 7000, "shift_light_rpm": 6850}]]},
	{"id": "vortek_hauler", "setups": [
		[["drag_radial", "perf_ignition", "nos_single", "street_clutch", "drag_shocks"], {"afr": 12.7, "boost_psi": 0, "final_drive": 4.29, "ignition_adv_deg": 3, "launch_rpm": 4850, "rev_limiter_rpm": 6200, "shift_light_rpm": 6050}],
		[["et_slick", "race_cam", "ported_heads", "perf_ignition", "ceramic_clutch", "six_speed", "limited_slip", "drag_shocks", "frame_connectors"], {"afr": 12.7, "boost_psi": 0, "final_drive": 4.5, "ignition_adv_deg": 3, "launch_rpm": 5100, "rev_limiter_rpm": 6400, "shift_light_rpm": 6250}]]},
	{"id": "vortek_deuce", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.5, "boost_psi": 0, "final_drive": 3.96, "ignition_adv_deg": 4, "launch_rpm": 5200, "rev_limiter_rpm": 6800, "shift_light_rpm": 6650}],
		[["drag_radial", "perf_ignition", "nos_single", "street_clutch", "drag_shocks", "frame_connectors"], {"afr": 12.5, "boost_psi": 0, "final_drive": 4.03, "ignition_adv_deg": 4, "launch_rpm": 4950, "rev_limiter_rpm": 6800, "shift_light_rpm": 6650}]]},
	{"id": "vortek_interceptor", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.7, "boost_psi": 0, "final_drive": 3.74, "ignition_adv_deg": 5.5, "launch_rpm": 6250, "rev_limiter_rpm": 6600, "shift_light_rpm": 6450}],
		[["drag_radial", "t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_shocks"], {"afr": 12.3, "boost_psi": 11.3, "final_drive": 3.2, "ignition_adv_deg": 4, "launch_rpm": 6350, "rev_limiter_rpm": 6600, "shift_light_rpm": 6450}]]},
	{"id": "vortek_regent", "setups": [
		[["drag_radial", "perf_ignition", "nos_single", "street_clutch", "drag_shocks"], {"afr": 12.6, "boost_psi": 0, "final_drive": 3.3, "ignition_adv_deg": 5.5, "launch_rpm": 5150, "rev_limiter_rpm": 5800, "shift_light_rpm": 5650}],
		[["drag_radial", "t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_shocks"], {"afr": 12.2, "boost_psi": 12, "final_drive": 3.3, "ignition_adv_deg": 4, "launch_rpm": 5550, "rev_limiter_rpm": 5800, "shift_light_rpm": 5650}]]},
	{"id": "vortek_warden", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.7, "boost_psi": 0, "final_drive": 3.89, "ignition_adv_deg": 4, "launch_rpm": 4850, "rev_limiter_rpm": 6700, "shift_light_rpm": 6550}],
		[["et_slick", "race_cam", "ported_heads", "perf_ignition", "ceramic_clutch", "six_speed", "limited_slip", "drag_shocks", "frame_connectors"], {"afr": 12.7, "boost_psi": 0, "final_drive": 4.15, "ignition_adv_deg": 4, "launch_rpm": 5300, "rev_limiter_rpm": 6900, "shift_light_rpm": 6750}]]},
	{"id": "vortek_ox", "setups": [
		[["drag_radial", "t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_shocks"], {"afr": 12.2, "boost_psi": 12, "final_drive": 3.2, "ignition_adv_deg": 2, "launch_rpm": 2400, "rev_limiter_rpm": 4400, "shift_light_rpm": 4250}],
		[["drag_radial", "perf_ignition", "nos_single", "street_clutch", "drag_shocks"], {"afr": 12.6, "boost_psi": 0, "final_drive": 3.72, "ignition_adv_deg": 5, "launch_rpm": 1400, "rev_limiter_rpm": 4400, "shift_light_rpm": 4100}]]},
	{"id": "vortek_spectre", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.4, "boost_psi": 0, "final_drive": 3.46, "ignition_adv_deg": 3, "launch_rpm": 3750, "rev_limiter_rpm": 7000, "shift_light_rpm": 6850}],
		[["drag_radial", "perf_ignition", "nos_single", "street_clutch", "drag_shocks"], {"afr": 12.4, "boost_psi": 0, "final_drive": 3.46, "ignition_adv_deg": 3, "launch_rpm": 3900, "rev_limiter_rpm": 7000, "shift_light_rpm": 6850}]]},
	{"id": "kanzai_gale", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.7, "boost_psi": 0, "final_drive": 4.05, "ignition_adv_deg": 5, "launch_rpm": 3650, "rev_limiter_rpm": 8500, "shift_light_rpm": 8350}],
		[["drag_radial", "t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_shocks"], {"afr": 12.3, "boost_psi": 12, "final_drive": 4.35, "ignition_adv_deg": 2, "launch_rpm": 3250, "rev_limiter_rpm": 8500, "shift_light_rpm": 8350}]]},
	{"id": "kanzai_kite", "setups": [
		[["et_slick", "k6_cams_3", "k6_heads_1", "perf_ignition", "ceramic_clutch", "six_speed", "limited_slip", "drag_shocks", "frame_connectors"], {"afr": 12.3, "boost_psi": 0, "final_drive": 4.96, "ignition_adv_deg": 5.5, "launch_rpm": 7600, "rev_limiter_rpm": 7900, "shift_light_rpm": 7750}],
		[["drag_radial", "t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_shocks", "frame_connectors"], {"afr": 11.9, "boost_psi": 12, "final_drive": 4.73, "ignition_adv_deg": 4, "launch_rpm": 5550, "rev_limiter_rpm": 7700, "shift_light_rpm": 7550}]]},
	{"id": "kanzai_raijin", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.5, "boost_psi": 0, "final_drive": 4.09, "ignition_adv_deg": 5.5, "launch_rpm": 4800, "rev_limiter_rpm": 7500, "shift_light_rpm": 7350}],
		[["drag_radial", "perf_ignition", "nos_single", "street_clutch", "drag_shocks"], {"afr": 12.5, "boost_psi": 0, "final_drive": 4.15, "ignition_adv_deg": 5.5, "launch_rpm": 4650, "rev_limiter_rpm": 7500, "shift_light_rpm": 7350}]]},
	{"id": "kanzai_shiro", "setups": [
		[["et_slick", "k6_cams_3", "k6_heads_1", "perf_ignition", "ceramic_clutch", "six_speed", "limited_slip", "drag_shocks", "frame_connectors"], {"afr": 12.7, "boost_psi": 0, "final_drive": 4.61, "ignition_adv_deg": 3, "launch_rpm": 6700, "rev_limiter_rpm": 7600, "shift_light_rpm": 7450}],
		[["drag_radial", "t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_shocks", "frame_connectors"], {"afr": 12.3, "boost_psi": 12, "final_drive": 4.4, "ignition_adv_deg": 0, "launch_rpm": 4350, "rev_limiter_rpm": 7400, "shift_light_rpm": 7250}]]},
	{"id": "kanzai_pixel", "setups": [
		[["drag_radial", "perf_ignition", "nos_single", "street_clutch", "drag_shocks"], {"afr": 12.7, "boost_psi": 0, "final_drive": 4.63, "ignition_adv_deg": 5.5, "launch_rpm": 5450, "rev_limiter_rpm": 8500, "shift_light_rpm": 8350}],
		[["drag_radial", "t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_shocks"], {"afr": 12.2, "boost_psi": 12, "final_drive": 4.54, "ignition_adv_deg": 3, "launch_rpm": 3850, "rev_limiter_rpm": 8500, "shift_light_rpm": 8350}]]},
	{"id": "kanzai_oni", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.6, "boost_psi": 0, "final_drive": 3.37, "ignition_adv_deg": 4, "launch_rpm": 5000, "rev_limiter_rpm": 7000, "shift_light_rpm": 6850}],
		[["et_slick", "k6_cams_3", "k6_heads_1", "perf_ignition", "ceramic_clutch", "six_speed", "limited_slip", "drag_shocks", "frame_connectors"], {"afr": 12.6, "boost_psi": 0, "final_drive": 4.31, "ignition_adv_deg": 4, "launch_rpm": 6350, "rev_limiter_rpm": 7200, "shift_light_rpm": 7050}]]},
	{"id": "brennwald_stark", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.3, "boost_psi": 0, "final_drive": 4, "ignition_adv_deg": 5.5, "launch_rpm": 5250, "rev_limiter_rpm": 7300, "shift_light_rpm": 7150}],
		[["et_slick", "e6_cams_3", "e6_heads_1", "perf_ignition", "ceramic_clutch", "six_speed", "limited_slip", "drag_shocks", "frame_connectors"], {"afr": 12.3, "boost_psi": 0, "final_drive": 4.5, "ignition_adv_deg": 5.5, "launch_rpm": 6600, "rev_limiter_rpm": 7500, "shift_light_rpm": 7350}]]},
	{"id": "brennwald_kurz", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.7, "boost_psi": 0, "final_drive": 3.85, "ignition_adv_deg": 3, "launch_rpm": 2950, "rev_limiter_rpm": 7200, "shift_light_rpm": 7050}],
		[["drag_radial", "perf_ignition", "nos_single", "street_clutch", "drag_shocks"], {"afr": 12.7, "boost_psi": 0, "final_drive": 3.85, "ignition_adv_deg": 3, "launch_rpm": 2950, "rev_limiter_rpm": 7200, "shift_light_rpm": 7050}]]},
	{"id": "brennwald_perle", "setups": [
		[["et_slick", "e6_cams_3", "e6_heads_1", "perf_ignition", "ceramic_clutch", "six_speed", "limited_slip", "drag_shocks", "roll_bar"], {"afr": 12.4, "boost_psi": 0, "final_drive": 4.32, "ignition_adv_deg": 3, "launch_rpm": 5100, "rev_limiter_rpm": 6300, "shift_light_rpm": 6150}],
		[["drag_radial", "t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_shocks", "frame_connectors"], {"afr": 12.1, "boost_psi": 11.3, "final_drive": 3.78, "ignition_adv_deg": 0, "launch_rpm": 5100, "rev_limiter_rpm": 6100, "shift_light_rpm": 5950}]]},
	{"id": "brennwald_sturm", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.7, "boost_psi": 0, "final_drive": 3.96, "ignition_adv_deg": 5.5, "launch_rpm": 3850, "rev_limiter_rpm": 7200, "shift_light_rpm": 7050}],
		[["drag_radial", "t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_shocks"], {"afr": 12.2, "boost_psi": 12, "final_drive": 3.96, "ignition_adv_deg": 3, "launch_rpm": 4050, "rev_limiter_rpm": 7200, "shift_light_rpm": 7050}]]},
	{"id": "corvara_lancetta", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.3, "boost_psi": 0, "final_drive": 4.35, "ignition_adv_deg": 5.5, "launch_rpm": 4700, "rev_limiter_rpm": 7000, "shift_light_rpm": 6850}],
		[["drag_radial", "perf_ignition", "nos_single", "street_clutch", "drag_shocks"], {"afr": 12.3, "boost_psi": 0, "final_drive": 4, "ignition_adv_deg": 5.5, "launch_rpm": 5150, "rev_limiter_rpm": 7000, "shift_light_rpm": 6850}]]},
	{"id": "corvara_fulmine", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.4, "boost_psi": 0, "final_drive": 4.07, "ignition_adv_deg": 3, "launch_rpm": 6000, "rev_limiter_rpm": 8400, "shift_light_rpm": 8250}],
		[["et_slick", "v12_cams_3", "v12_heads_1", "perf_ignition", "ceramic_clutch", "six_speed", "limited_slip", "drag_shocks", "frame_connectors"], {"afr": 12.4, "boost_psi": 0, "final_drive": 3.9, "ignition_adv_deg": 3, "launch_rpm": 8350, "rev_limiter_rpm": 8600, "shift_light_rpm": 8450}]]},
	{"id": "corvara_tempesta", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.6, "boost_psi": 0, "final_drive": 4.07, "ignition_adv_deg": 5, "launch_rpm": 8500, "rev_limiter_rpm": 8500, "shift_light_rpm": 8350}],
		[["drag_radial", "perf_ignition", "nos_single", "street_clutch", "drag_shocks"], {"afr": 12.6, "boost_psi": 0, "final_drive": 4.07, "ignition_adv_deg": 5, "launch_rpm": 4850, "rev_limiter_rpm": 8500, "shift_light_rpm": 8350}]]},
	{"id": "ashdown_falconer", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust", "frame_connectors"], {"afr": 12.5, "boost_psi": 0, "final_drive": 3.96, "ignition_adv_deg": 5.5, "launch_rpm": 6300, "rev_limiter_rpm": 6700, "shift_light_rpm": 6550}],
		[["et_slick", "e6_cams_3", "e6_heads_1", "perf_ignition", "ceramic_clutch", "six_speed", "limited_slip", "drag_shocks", "roll_bar"], {"afr": 12.5, "boost_psi": 0, "final_drive": 3.65, "ignition_adv_deg": 5.5, "launch_rpm": 5700, "rev_limiter_rpm": 6900, "shift_light_rpm": 6750}]]},
	{"id": "ashdown_requiem", "setups": [
		[["drag_radial", "perf_ignition", "nos_single", "street_clutch", "drag_shocks"], {"afr": 12.3, "boost_psi": 0, "final_drive": 3.63, "ignition_adv_deg": 5.5, "launch_rpm": 4650, "rev_limiter_rpm": 5700, "shift_light_rpm": 5550}],
		[["drag_radial", "t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_shocks", "frame_connectors"], {"afr": 11.8, "boost_psi": 12, "final_drive": 3.63, "ignition_adv_deg": 3, "launch_rpm": 5450, "rev_limiter_rpm": 5700, "shift_light_rpm": 5550}]]},
	{"id": "ashdown_paragon", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.6, "boost_psi": 0, "final_drive": 3.5, "ignition_adv_deg": 5.5, "launch_rpm": 4800, "rev_limiter_rpm": 7500, "shift_light_rpm": 7350}],
		[["et_slick", "v12_cams_3", "v12_heads_1", "perf_ignition", "ceramic_clutch", "six_speed", "limited_slip", "drag_shocks"], {"afr": 12.6, "boost_psi": 0, "final_drive": 3.47, "ignition_adv_deg": 5.5, "launch_rpm": 7600, "rev_limiter_rpm": 7700, "shift_light_rpm": 7550}]]},
	{"id": "nordvik_elk", "setups": [
		[["drag_radial", "perf_ignition", "sport_exhaust"], {"afr": 12.4, "boost_psi": 0, "final_drive": 4.18, "ignition_adv_deg": 5, "launch_rpm": 2400, "rev_limiter_rpm": 6400, "shift_light_rpm": 6250}],
		[["drag_radial", "t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_shocks"], {"afr": 12.1, "boost_psi": 9, "final_drive": 4.13, "ignition_adv_deg": 3, "launch_rpm": 2350, "rev_limiter_rpm": 6400, "shift_light_rpm": 6250}]]},
	{"id": "delorme_puce", "setups": [
		[["drag_radial", "perf_ignition", "nos_single", "street_clutch", "drag_shocks"], {"afr": 12.3, "boost_psi": 0, "final_drive": 3.94, "ignition_adv_deg": 3, "launch_rpm": 4300, "rev_limiter_rpm": 7000, "shift_light_rpm": 6850}],
		[["drag_radial", "t61_turbo", "high_flow_fuel", "ceramic_clutch", "drag_shocks"], {"afr": 11.8, "boost_psi": 12, "final_drive": 4.05, "ignition_adv_deg": 0, "launch_rpm": 4000, "rev_limiter_rpm": 7000, "shift_light_rpm": 6850}]]},
]

## Tests: gives the seconds since 1970 instead of the clock.
static var clock := Callable()
static var _specs := {}  ## day -> CarSpec
static var _one_at_a_time := Mutex.new()  ## a server looks at runs on another thread
static var _house := {}  ## day -> its house ghosts so far


## Our own dice: they must give the same numbers for ever.
class Dice:
	var _n: int

	func _init(seed: int) -> void:
		_n = (seed * 48271 + 11) & 0x7fffffff
		for i in 4:
			next()

	func next() -> int:
		_n = (_n * 1103515245 + 12345) & 0x7fffffff
		return _n >> 8

	func below(n: int) -> int:
		return next() % n

	func between(from: float, to: float, step: float) -> float:
		return from + below(roundi((to - from) / step) + 1) * step


# --- the date -------------------------------------------------------------------------------

static func now_s() -> int:
	return int(clock.call()) if clock.is_valid() else int(Time.get_unix_time_from_system())


static func today() -> int:
	return now_s() / DAY_S


static func seconds_left() -> int:
	return DAY_S - now_s() % DAY_S


## "17 December 2026"
static func date_text(day: int) -> String:
	var d := Time.get_date_dict_from_unix_time(day * DAY_S)
	return MONTHS[int(d.month) - 1] % [int(d.day), int(d.year)]


## Whether a server takes a run of that day now. A run may have begun just before midnight, and clocks differ a little.
static func is_open(day: int) -> bool:
	return day == today() or day == today() - 1 or (day == today() + 1 and seconds_left() <= CLOCKS_DIFFER_S)


# --- what the date gives --------------------------------------------------------------------

## {"day", "car" (model id), "parts", "tune", "venue", "finish_m", "cond"}. Every car has its turn before one comes again.
static func plan(day: int) -> Dictionary:
	var n := CARS.size()
	var order := _order(day / n)
	if order[0] == _order(day / n - 1)[n - 1]:
		order.push_front(order.pop_at(1))
	var dice := Dice.new(day)
	var car: Dictionary = CARS[order[day % n]]
	var setup: Array = car.setups[dice.below(car.setups.size())]
	var at: Array = PLACES[dice.below(PLACES.size())]
	var c := Conditions.new()
	c.air_c = dice.between(at[2], at[3], 0.5)
	c.humidity_pct = dice.between(at[4], at[5], 1.0)
	c.altitude_m = at[6]
	c.track_c = c.air_c + dice.between(0.0, 15.0, 0.5)
	c.prepped = at[7]
	return {"day": day, "car": car.id, "parts": setup[0], "tune": setup[1], "venue": at[0], "finish_m": at[1][dice.below(at[1].size())], "cond": c}


static func _order(turn: int) -> Array:
	var out := range(CARS.size())
	var dice := Dice.new(turn * 7919 + 3)
	for i in range(out.size() - 1, 0, -1):
		var k := dice.below(i + 1)
		var was: int = out[i]
		out[i] = out[k]
		out[k] = was
	return out


static func build(p: Dictionary) -> CarBuild:
	var b := CarBuild.stock(CarCatalog.get_model(p.car))
	for id in p.parts:
		b.install(PartCatalog.get_part(id))
	for f in p.tune:
		b.tune.set(f, p.tune[f])
	b.apply_clamp()
	return b


## The car as it runs that day, weather included.
static func spec(day: int) -> CarSpec:
	_one_at_a_time.lock()
	if not _specs.has(day):
		if _specs.size() > KEEP_DAYS * 2:
			_specs.clear()
		var p := plan(day)
		_specs[day] = p.cond.apply(build(p).to_spec())
	var out: CarSpec = _specs[day].duplicate(true)
	_one_at_a_time.unlock()
	return out


static func look(day: int) -> Livery:
	return CarThumb.factory_paint(plan(day).car)


# --- the house ghosts ------------------------------------------------------------------------

static func has_house(day: int) -> bool:
	return _house.has(day) and _house[day].done


## Drives one more of the three; they take a moment each, so a screen can do them one by one. True when all are there.
static func drive_one(day: int) -> bool:
	if has_house(day):
		return true
	if not _house.has(day):
		_house.clear()
		_house[day] = {"n": 0, "runs": [] as Array[Dictionary], "done": false}
	var h: Dictionary = _house[day]
	var g := NextGhost.house_run(h.n, spec(day), plan(day).finish_m, day)
	if not g.is_empty():
		g["look"] = look(day).to_dict()
		h.runs.append(g)
	h.n += 1
	if h.n >= NextGhost.HOUSE.size():
		NextGhost.in_order(h.runs)
		h.done = true
	return h.done


## Easy, good, very good.
static func house(day: int) -> Array[Dictionary]:
	while not drive_one(day):
		pass
	return _house[day].runs


# --- ghosts of the day -----------------------------------------------------------------------

## A run without what the date says anyway: how it is stored and sent.
static func bare(g: Dictionary) -> Dictionary:
	var out := g.duplicate()
	for k in ["car", "look", "house"]:
		out.erase(k)
	return out


## A stored run with that day's car again, every field checked, or {}.
static func whole(g, day: int) -> Dictionary:
	if not (g is Dictionary):
		return {}
	var out: Dictionary = g.duplicate()
	out["car"] = NetProtocol.spec_to_dict(spec(day))
	out["look"] = look(day).to_dict()
	out = Ghost.clean(out)
	return out if not out.is_empty() and samples_fit(out, plan(day).finish_m) else {}


## Whether its samples tell the same story as its time and speed.
static func samples_fit(g: Dictionary, finish_m: float) -> bool:
	if absf(Ghost.sampled_et(g, finish_m) - float(g.et)) > SAMPLES_DIFFER_S:
		return false
	for i in range(1, g.d.size()):
		var by_speed := (float(g.v[i]) + float(g.v[i - 1])) / 2.0 / Timeslip.MPS_TO_MPH / DataLog.SAMPLE_HZ
		if absf(float(g.d[i]) - float(g.d[i - 1]) - by_speed) > 0.8:
			return false
	return absf(float(g.mph) - float(g.v[-1])) < maxf(5.0, float(g.mph) * 0.08)


## Whether that is the car of the day, as it runs in that day's weather. Two machines may differ in the last digits.
static func is_the_car(d, day: int) -> bool:
	var theirs := NetProtocol.spec_from_dict(d)
	if theirs == null:
		return false
	return _same(NetProtocol.spec_to_dict(theirs), NetProtocol.spec_to_dict(spec(day)))


static func _same(a, b) -> bool:
	if a is Dictionary and b is Dictionary:
		return a.size() == b.size() and a.keys().all(func(k): return b.has(k) and _same(a[k], b[k]))
	if a is Array and b is Array:
		return a.size() == b.size() and range(a.size()).all(func(i): return _same(a[i], b[i]))
	if NetProtocol.is_number(a) and NetProtocol.is_number(b):
		return absf(float(a) - float(b)) <= 0.0001 + absf(float(b)) * 0.0001
	return typeof(a) == typeof(b) and a == b


## Why a server doesn't take that run, or "". `g` has been through Ghost.clean().
static func problem(g: Dictionary, day: int) -> String:
	if not is_the_car(g.car, day):
		return "another car"
	if not samples_fit(g, plan(day).finish_m):
		return "the samples don't fit the time"
	if float(g.et) < quickest(day):
		return "too quick"
	return ""


## No time under this is believed.
static func quickest(day: int) -> float:
	var s := spec(day)
	var p := AiProfile.new()
	p.shift_error_rpm = 0.0
	p.reaction_spread_s = 0.0
	var best := INF
	for gear in [1, 2, 3] if s.nos_hp > 0.0 else [0]:
		p.nos_from_gear = gear
		best = minf(best, AiDriver.typical_et(p, s, plan(day).finish_m))
	return best * BEST_POSSIBLE
