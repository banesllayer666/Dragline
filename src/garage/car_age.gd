class_name CarAge
extends RefCounted
## What use does to a car. Worn parts lose performance until they are replaced; mileage tires the whole car for good:
## it wears faster, breaks more often, makes a little less power and is worth less. Anything at NEUTRAL_KM is exactly
## as the catalogue says (old saves, rivals, the car a career starts with).

const NEUTRAL_KM := 40000
const OLD_KM := 240000
const MAX_KM := 400000
## A pass, the burnout and the drive back.
const KM_PER_RUN := 2

## Parts work as new up to this much wear.
const FRESH_WEAR := 20.0
## Share of the engine's torque that goes with each worn-out engine part (10 % in all).
const ENGINE_LOSS := {"short_block": 0.04, "heads": 0.02, "cams": 0.015, "ignition": 0.01, "fuel_system": 0.01, "intake": 0.005}
const TYRE_LOSS := 0.12
const SHIFT_LOSS := 0.20
const CLUTCH_LOSS := 0.20
const NOS_LOSS := 0.10
const DIFF_LOSS := 0.02
const SUSPENSION_LOSS := 0.03
## Torque an old engine has lost for good at OLD_KM.
const OLD_ENGINE_LOSS := 0.04


## 0 (as new) .. 1 (worn out).
static func tired(wear: float) -> float:
	return clampf((wear - FRESH_WEAR) / (100.0 - FRESH_WEAR), 0.0, 1.0)


## 0 up to NEUTRAL_KM .. 1 from OLD_KM.
static func old(km: int) -> float:
	return clampf(float(km - NEUTRAL_KM) / (OLD_KM - NEUTRAL_KM), 0.0, 1.0)


## 1 at 0 km .. 0 from NEUTRAL_KM.
static func young(km: int) -> float:
	return clampf(1.0 - float(km) / NEUTRAL_KM, 0.0, 1.0)


## × wear per run and × fault chance: 0.8 new, 1 neutral, 1.6 old.
static func wear_factor(km: int) -> float:
	return 1.0 - 0.2 * young(km) + 0.6 * old(km)


## × what the car is worth: 1.1 new, 1 neutral, 0.75 old.
static func value_factor(km: int) -> float:
	return 1.0 + 0.1 * young(km) - 0.25 * old(km)


## The torque this build still makes, as a share of what it made with fresh parts.
static func engine_factor(b: CarBuild) -> float:
	var lost := OLD_ENGINE_LOSS * old(b.km)
	for slot in ENGINE_LOSS:
		if b.parts.has(slot):
			lost += float(ENGINE_LOSS[slot]) * tired(float(b.wear.get(slot, 0.0)))
	return 1.0 - lost


## Puts the car's age and wear into its spec.
static func apply(b: CarBuild, s: CarSpec) -> void:
	CarBuild._scale_curve(s, engine_factor(b))
	var t := func(slot: String) -> float: return tired(float(b.wear.get(slot, 0.0))) if b.parts.has(slot) else 0.0
	s.tyre_grip *= 1.0 - TYRE_LOSS * t.call("tyres")
	s.shift_time_s *= 1.0 + SHIFT_LOSS * t.call("gearbox")
	s.clutch_lock_rpm_s *= 1.0 - CLUTCH_LOSS * t.call("clutch")
	s.drivetrain_efficiency -= DIFF_LOSS * t.call("differential")
	for slot in ["suspension_front", "suspension_rear"]:
		s.weight_transfer_mult *= 1.0 - SUSPENSION_LOSS * t.call(slot)
	var shot: float = 1.0 - NOS_LOSS * t.call("nos")
	s.nos_hp *= shot
	for i in s.nos_hp_by_gear.size():
		s.nos_hp_by_gear[i] *= shot


## "12,400 km" for the lists.
static func km_text(km: int) -> String:
	return Career.fmt_money(km).substr(1) + " km"


## What age does to this car, for the CAR tab.
static func summary(b: CarBuild) -> String:
	var lost := roundi((1.0 - engine_factor(b)) * 100.0)
	var more := roundi((wear_factor(b.km) - 1.0) * 100.0)
	return "%s, %s%s" % [km_text(b.km), "full power" if lost == 0 else "engine down %d%%" % lost,
		"" if more == 0 else ", wears %d%% %s" % [absi(more), "slower" if more < 0 else "faster"]]
