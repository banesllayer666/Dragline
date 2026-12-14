class_name BotDriver
extends RefCounted
## Scripted driver for tests: full throttle, shifts at the shift light, optional NOS.

const DT := 1.0 / 120.0
const QUARTER_M := 402.336
const SIXTY_FT_M := 18.288
const TRAP_M := 20.1168

var nos_from_gear: int


func _init(p_nos_from_gear := 0) -> void:
	nos_from_gear = p_nos_from_gear


func input_for(car: CarSim) -> RunInput:
	var up := car.engine_rpm >= car.spec.shift_light_rpm and not car.is_shifting \
		and car.gear < car.spec.gear_count()
	var nos := nos_from_gear > 0 and car.gear >= nos_from_gear
	return RunInput.make(1.0, false, up, false, nos)


## Revs on the transbrake for 1 s, releases, drives with `driver` to the 1/4 mile (or 30 s).
## Returns {"et", "sixty_ft", "mph", "spun"}; times are seconds since release.
static func run_quarter(car: CarSim, driver: BotDriver) -> Dictionary:
	for i in 120:
		car.step(RunInput.make(1.0, true), DT)
	var t := 0.0
	var sixty := -1.0
	var trap_start := -1.0
	var et := -1.0
	var spun := false
	while et < 0.0 and t < 30.0:
		var d0 := car.distance_m
		car.step(driver.input_for(car), DT)
		var d1 := car.distance_m
		spun = spun or car.wheelspin
		if sixty < 0.0 and d1 >= SIXTY_FT_M:
			sixty = _cross(t, d0, d1, SIXTY_FT_M)
		if trap_start < 0.0 and d1 >= QUARTER_M - TRAP_M:
			trap_start = _cross(t, d0, d1, QUARTER_M - TRAP_M)
		if d1 >= QUARTER_M:
			et = _cross(t, d0, d1, QUARTER_M)
		t += DT
	var mph := -1.0
	if et > 0.0:
		mph = TRAP_M / (et - trap_start) * 2.236936
	return {"et": et, "sixty_ft": sixty, "mph": mph, "spun": spun}


static func _cross(t_prev: float, d0: float, d1: float, mark: float) -> float:
	return t_prev + (mark - d0) / (d1 - d0) * DT
