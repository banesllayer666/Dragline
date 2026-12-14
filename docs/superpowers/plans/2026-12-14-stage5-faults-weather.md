# Stage 5 — Faults & Weather Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Nights have weather that changes power and grip, burnouts warm the tyres, parts wear and develop faults that show symptoms and clues in a run, and a SERVICE tab diagnoses and fixes them.

**Architecture:** `Conditions` turns a night into spec changes (`apply(spec)`), so the sim stays one deterministic CarSim. Fault effects are either static (applied in `CarBuild.to_spec()`) or in-run (new CarSpec fields read by CarSim: misfire, cut-out, breakage, NOS fail) that log events into the DataLog. `FaultModel` adds wear and rolls faults after each of the player's runs. The SERVICE tab runs tests that reveal faults and replaces parts.

**Tech Stack:** Godot 4.8, GDScript, GUT 9.6.1.

**Spec:** `docs/superpowers/specs/2026-12-14-faults-weather-design.md` (values below are copied from it).

## Global Constraints

- All tests headless (`tools/run_tests.ps1`); suite green at every commit (270 at start).
- **A standard night and a fresh car change nothing:** every existing balance pin (stock 13.125 s @ 105.6 mph etc.) still holds with default `Conditions` and no wear/faults/burnout.
- Standard night: 20 °C, 50 %, 0 m, track 35 °C, prepped, dry. Boost feels half the density change. Grip: 30–45 °C = 1.0, colder −0.006/°C (floor 0.85), hotter −0.004/°C (floor 0.88), street × 0.88, wet × 0.55. Tyre heat grip × (1 + 0.06 × heat), +0.5/s burning, −1/90 per s otherwise.
- Night roll: air 5–35 °C, humidity 20–90 %, track = air + 0–15 °C, rain 15 %.
- Quality factors: 1 (street) ×1.5, 2 ×1.0, 3 (race) ×0.7. Fault chance per slot per run `(wear/100)² × 0.25 × qf` (+0.02 for quality 1), at most one new fault per run.
- Test costs: inspect $0 0.5 h, compression $40 1 h, multimeter $20 0.5 h, scan $60 0.5 h, dyno pull $80 1 h. Replace: part price (stock/0 price → $150) and its install hours (min 0.5 h).
- Save version 2 (version 1 loads with no wear). `NetProtocol.VERSION := "rg-0.5"`.
- Commits as banesllayer666 (repo config) ending `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

- Old (version 1) saves and saves with unknown fault ids or bad wear values: load safely. → Task 4.
- A broken car (breakage fault) in an event or online race: it's a DNF with the reason shown, never a hang. → Task 5.
- Rained-out night with an offline legal event: refused with a message, nothing half-started. → Task 8.
- Faults on the player's car online: the snapshot carries them and the other side sees the same run. → Task 9.
- Wear numbers stay within 0–100 and fault rolls are deterministic for a seed. → Task 6.

---

### Task 1: Conditions

**Files:** Create `src/sim/conditions.gd`; Modify `src/sim/car_spec.gd` (`@export var air_density := 1.2`), `src/sim/car_sim.gd` (aero uses `spec.air_density`), `src/net/net_protocol.gd` (field list); Test `tests/unit/test_conditions.gd`

**Produces:** `class_name Conditions extends RefCounted`: `air_c, humidity_pct, altitude_m, track_c: float`, `prepped := true`, `wet := false`; `static func standard() -> Conditions`; `static func roll(rng: RandomNumberGenerator) -> Conditions`; `func air_density_ratio() -> float`; `func power_factor(boost_psi: float) -> float`; `func grip_factor() -> float`; `func street() -> Conditions` (copy, prepped false); `func apply(spec: CarSpec) -> CarSpec` (duplicate: torque × power factor, tyre_grip × grip factor, air_density × ratio; returns the same values when standard); `to_dict()/static from_dict(d) -> Conditions` (null if bad); `func summary() -> String` ("24°C 60% 0m, track 31°C, prepped, dry").

- [ ] Tests: `test_standard_is_neutral` (factors 1.0 ± 1e-9; applied stock ET identical), `test_hot_humid_high_less_power` (35 °C 90 % 1500 m ratio < 0.85; NA factor < boosted factor < 1), `test_cold_dense_more_power`, `test_grip_rules` (25 °C → 0.97, 10 °C → 0.85 floor, 60 °C → 0.94, street 0.88, wet × 0.55), `test_roll_ranges_and_determinism` (1000 rolls in ranges, ~15 % wet ±5 %; same seed same night), `test_dict_roundtrip_and_bad`, `test_hot_night_slower_quarter` (BotDriver ET on applied spec > standard ET).
- [ ] RED → implement → GREEN → full suite → commit "Add weather conditions".

### Task 2: Tyre heat and burnout

**Files:** Modify `src/sim/car_sim.gd`, `src/sim/drag_run.gd`, `src/race/hud.gd`; Test `tests/unit/test_burnout.gd`

**Produces:** `CarSim.tyre_heat` (0..1), `CarSim.burnout(dt)` (rpm toward launch rpm, wheels spin, heat +0.5/s); grip uses `tyre_grip × (1 + 0.06 × tyre_heat)`; heat decays 1/90 per s in `step`. `DragRun`: in STAGING with `front_m < PRE_STAGE_M`, throttle > 0.5 and transbrake → `car.burnout(dt)`, `var burnout_s` accumulates. HUD hint in STAGING: "Burnout: THROTTLE + TRANSBRAKE · then creep in".

- [ ] Tests: `test_burnout_heats_tyres` (2 s → heat 1.0), `test_heat_fades`, `test_warm_tyres_better_sixty_ft` (heat 1 vs 0 on a spin-prone build: 60 ft quicker), `test_no_burnout_unchanged` (stock pins), `test_burnout_only_before_beams` (staged + both pedals = rev, no heat).
- [ ] RED → GREEN → full suite → commit "Add burnout and tyre heat".

### Task 3: Fault catalogue

**Files:** Create `src/garage/fault.gd`, `src/garage/fault_catalog.gd`, `tools/gen_faults.gd`, `data/faults/*.tres` (generated); Test `tests/unit/test_fault_catalog.gd`

**Produces:** `class_name Fault extends Resource`: `id, display_name, category ("mechanical"|"electrical"|"tyres"), slot, test ("inspect"|"compression"|"multimeter"|"scan"), effects: Dictionary` — keys `power_mult, grip_mult, efficiency_add, clutch_lock_mult, boost_mult, misfire_frac (of rev limiter), cutout (bool), break_part (String), nos_fail (bool)`, `clue: String` (shown when diagnosed). `FaultCatalog.all() -> Array[Fault]`, `get_fault(id) -> Fault`, `for_slot(slot) -> Array[Fault]`.
The 12 faults: head_gasket (heads, compression, power 0.88), valve_float (cams, compression, misfire 0.85), driveshaft_crack (differential, inspect, break "driveshaft"), clutch_slip (clutch, inspect, clutch_lock 0.4, efficiency −0.05), worn_bearings (short_block, compression, power 0.94), ignition_coil (ignition, multimeter, misfire 0.7), sensor_fault (fuel_system, scan, power 0.92), nos_solenoid (nos, multimeter, nos_fail), fuel_pump_relay (fuel_system, multimeter, cutout), flat_spot (tyres, inspect, grip 0.94), heat_damage (tyres, inspect, grip 0.9), boost_leak (power_adder, inspect, boost 0.6).

- [ ] Tests: `test_twelve_faults_load`, `test_fields_valid` (slot in Part.SLOTS, test in the four, effects keys known, category known), `test_for_slot`.
- [ ] RED → generate → GREEN → commit "Add fault catalogue".

### Task 4: Wear and faults on the build; save v2

**Files:** Modify `src/garage/car_build.gd`, `src/core/session.gd`, `src/sim/car_spec.gd`; Test `tests/unit/test_build_faults.gd`

**Produces:** `CarBuild.wear: Dictionary` slot → 0..100; `CarBuild.faults: Array[Dictionary]` `{"id", "diagnosed": bool, "at_m": float}`; `add_fault(id, at_m)`, `has_fault(id)`, `replace_part(slot)` (wear 0, faults of that slot removed); `to_spec(with_faults := true)` applies fault effects: torque × power_mult, tyre_grip × grip_mult, efficiency + efficiency_add, clutch_lock × clutch_lock_mult, boost_psi × boost_mult, `misfire_rpm = rev_limiter × misfire_frac` (lowest wins), `cutout_at_m`/`break_at_m` = the fault's `at_m`, `break_reason`, `nos_disabled`. New CarSpec fields `misfire_rpm := 0.0, cutout_at_m := -1.0, break_at_m := -1.0, break_reason := "", nos_disabled := false`. Session save v2 adds `wear`, `faults`, `workshop: {money, hours}`; v1 loads with none; unknown fault ids dropped; wear clamped 0–100; `Session.workshop_money`, `workshop_hours`.

- [ ] Tests: `test_power_fault_lowers_torque`, `test_grip_and_boost_faults`, `test_misfire_and_cutout_fields`, `test_with_faults_false_ignores`, `test_replace_part_clears`, `test_save_v2_roundtrip`, `test_v1_save_loads`, `test_bad_fault_and_wear_values_sanitised`, `test_fresh_build_spec_unchanged` (stock spec == model base spec as before).
- [ ] RED → GREEN → full suite → commit "Track wear and faults on the build".

### Task 5: In-run fault behaviour and clues

**Files:** Modify `src/sim/car_sim.gd`, `src/sim/drag_run.gd`, `src/sim/data_log.gd`, `src/race/timeslip_panel.gd`, `src/net/net_protocol.gd`; Test `tests/unit/test_fault_symptoms.gd`

**Produces:** `CarSim.events: Array[Dictionary]` `{t, text}` (each kind once per run): misfire (torque × 0.3 for 0.04 s of every 0.12 s at or above `misfire_rpm`) → "Misfire above N rpm"; cut-out (0.6 s no power from `cutout_at_m`) → "Engine cut out at N m"; NOS asked for but `nos_disabled` → "NOS didn't fire"; breakage at `break_at_m` → `car.broken`, "Broke: <reason>", and `DragRun` disqualifies with "Broke: <reason>". `DataLog.events` (same array; in `to_dict`/`from_dict`, optional). Timeslip panel adds "Notes: …" lines. Protocol carries the new spec fields.

- [ ] Tests: `test_misfire_slows_and_logs`, `test_cutout_logs_and_costs_time`, `test_nos_fail_logs`, `test_break_ends_run_dnf` (reason "Broke: driveshaft", RaceRules dnf), `test_events_in_log_dict_roundtrip`, `test_notes_on_timeslip`, `test_spec_fault_fields_over_wire`.
- [ ] RED → GREEN → full suite → commit "Fault symptoms and clues in a run".

### Task 6: Wear and fault rolls after runs

**Files:** Create `src/garage/fault_model.gd`; Modify `src/race/race.gd`, `src/core/session.gd`; Test `tests/unit/test_fault_model.gd`

**Produces:** `FaultModel.SLOT_WEAR` (per-run %: tyres 3.0, clutch 2.0, nos 1.0, power_adder 1.0, gearbox 0.8, differential 0.8, ignition 0.8, fuel_system 0.8, short_block 0.6, heads 0.6, cams 0.6, intake 0.3, suspension_front 0.3, suspension_rear 0.3, wheelie_bars 0.3); `static func stress(log: DataLog, spec: CarSpec, stock_hp: float) -> float` (= 1 + nos_s/4 + limiter_s×2 + spin_s/2 + max(0, hp/stock_hp − 1)); `static func after_run(build: CarBuild, log: DataLog, rng: RandomNumberGenerator) -> String` (adds wear; may add one hidden fault with `at_m` rolled 40–380 m; returns its id or ""). `Session.after_run(run: DragRun)` calls it with a seeded rng and saves; race scene calls it once when the human's run finishes (solo, event, online). Not called for runs that never launched.

- [ ] Tests: `test_wear_added_by_slot_and_quality`, `test_stress_grows_with_nos_and_spin`, `test_wear_capped_at_100`, `test_fault_chance_follows_wear` (0 wear → no faults in 500 runs for quality ≥2; 90 % wear → some), `test_one_fault_per_run_max`, `test_deterministic_for_seed`, `test_race_scene_applies_wear_once`.
- [ ] RED → GREEN → full suite → commit "Wear and faults after each run".

### Task 7: SERVICE tab

**Files:** Modify `src/garage/garage.gd`, `src/core/session.gd`; Test `tests/unit/test_service_tab.gd`

**Produces:** tab `"service"`; `run_test(kind: String) -> Array[String]` (kind in inspect/compression/multimeter/scan/dyno; marks matching faults diagnosed; returns result lines, e.g. "Compression: cylinder 3 low — Head gasket leaking" or "Compression: all good"; dyno: "Dyno: 291 hp, expected 331 hp (−12%)"); `replace_part(slot) -> String`; `service_lines() -> Array[String]` (wear per fitted slot, diagnosed faults, totals); each action adds its cost/hours to `Session.workshop_money/hours` and saves.

- [ ] Tests: `test_service_tab_exists`, `test_test_reveals_matching_fault_only`, `test_dyno_reports_power_loss`, `test_replace_fixes_and_costs`, `test_wrong_replace_costs_but_doesnt_fix`, `test_totals_saved`.
- [ ] RED → GREEN → full suite → commit "Add SERVICE tab: diagnose and replace".

### Task 8: Weather in offline races

**Files:** Modify `src/core/session.gd`, `src/garage/garage.gd`, `src/race/race_event.gd`, `src/race/race.gd`, `src/garage/dyno.gd` callers; Test `tests/unit/test_weather_races.gd`

**Produces:** `Session.conditions: Conditions` (standard by default; saved); garage `next_night()` (rolls with a time seed), RACE tab shows `Session.conditions.summary()`; heads-up/bracket on a wet night → no race, garage message "Rained out — legal events need a dry night"; street 8-wide uses `conditions.street()`; `RaceEvent.conditions` (null = standard) and `RaceEvent.race_spec(i)` = conditions applied to `entrant_spec(i)`, used by the AI sim; race scene applies the event's/session's conditions to every lane incl. the human's. Dyno tab shows standard hp and "tonight" hp.

- [ ] Tests: `test_standard_by_default`, `test_next_night_changes_and_saves`, `test_wet_refuses_legal_events`, `test_wide_runs_on_street_conditions`, `test_event_ai_sim_uses_conditions` (hot night: AI ET slower than standard), `test_race_scene_applies_conditions`, `test_dyno_tonight_line`.
- [ ] RED → GREEN → full suite → commit "Weather in races".

### Task 9: Weather online

**Files:** Modify `src/net/net_room.gd`, `src/net/net_race.gd`, `src/net/net_protocol.gd` (VERSION rg-0.5); Test `tests/unit/test_net_weather.gd`

**Produces:** `NetRoom.start` rolls a night (`Conditions.roll(lobby.rng)`; legal formats forced dry, wide → `street()`); `race` message gains `cond` (dict); server AI sim and `NetRace` lanes use it; race scene shows it in the label line.

- [ ] Tests: `test_race_message_carries_conditions`, `test_net_race_applies_conditions`, `test_legal_online_events_are_dry`, `test_faulty_car_snapshot_runs_same_on_both_sides` (snapshot with misfire through the wire: own vs remote-simulated ET identical).
- [ ] RED → GREEN → full suite → commit "Weather online".

### Task 10: Balance check and docs

**Files:** Create `tests/unit/test_weather_balance.gd`, `docs/playtest/2026-12-stage5.md`; Modify `README.md`.
- [ ] Measure headless: stock and turbo-street ET on standard, hot-humid, cold, street, wet nights; burnout vs none; each fault's ET/mph cost. Pin sensible ranges (hot night slower 1–4 %, wet street much slower, turbo less affected than NA). Record the table. Commit "Stage 5 balance check".
