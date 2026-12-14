# Stage 7b — Mechanic Path Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Best-of-3 call-outs, dial-in brackets with handicap starts and breakouts, pit stops between runs, and contracted AI drivers you can send to race your car.

**Architecture:** `RaceEvent` gains a `best_of_3` format and dial-in data; `MultiRace` gets per-lane tree delays; `RaceRules.rank_dial_in` ranks handicap races. The race scene gets a pit panel (pit-level tune fields + driver plan) and a "watch" mode where an `AiDriver` with a plan drives the human lane. `Career` holds contracts, loyalty and reputation.

**Spec:** `docs/superpowers/specs/2026-12-14-mechanic-design.md`.

## Global Constraints
- Headless tests; suite green at each commit (477 at start); existing formats unchanged.
- Numbers from the spec (best of 3; dial-in entry 100, prizes 1000/500/200/200 × region; AI dial = typical ET − 0.03 (measured; +0.05 gave 88 % breakouts); plan: short-shift −300 rpm, soft launch −800 rpm; salary 150 + 60 × skill; rep need 10 × skill; max 2 contracts; rep +3/+10/−2; loyalty start 60, +8/−4/−10, quits < 20; driver share 30 %; test nights 3 passes).
- Commits as banesllayer666 ending `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus
- Dial-in timing: the lane with the bigger dial really leaves first; results by first to the line; breakout rules exact. → Task 2.
- Best-of-3 ends at 2 wins (never a 4th run); the ladder only moves on a series win. → Task 1.
- Pit changes are clamped like the garage and only pit-level fields. → Task 3.
- Contracts: salary in bills, loyalty quit, share paid once; a fired/quit driver can't be sent. → Tasks 4–5.
- Watch mode: the human lane is driven by the AI with the plan; settlement treats it as your car. → Task 5.

### Task 1: Best-of-3 call-outs (+ 3-pass test nights)
`RaceEvent.best_of_3(a, b, seed)` (format "best_of_3", `wins: Array[int]`, label "Run n of 3 (x-y)"); career call-outs use it; test nights allow 3 passes (`Session.test_passes`, race scene refuses a 4th: "The strip is closed - 3 passes a night"). Tests: series ends at 2 wins (2 or 3 runs), final_order/human_place, garage call-out builds best_of_3 and the ladder moves only on a series win, test night pass limit.

### Task 2: Dial-in brackets
`MultiRace.new(..., delays := [])` per-lane tree start offsets; `RaceRules.rank_dial_in(lanes, dials)`; `RaceEvent.dial_in := false`, `dials: Dictionary` entrant → s, `race_delays(entrants) -> Array[float]`; AI dials from `AiDriver.typical_et(profile, spec, finish_m)`; race scene and AI sim use delays and dial-in ranking; garage `start_dial_in(dial: float)` (career kind "dial_in"), `predicted_et()`. Tests: bigger dial leaves first (tree start offsets), first to the line wins, breakout loses to clean, both break out → smaller breakout wins, red light below breakout, career payout scale, AI dials ≈ their ETs.

### Task 3: Pit stop
Race scene `pit_open()`, `pit_set(field, value) -> String` (fields: tyre_pressure_psi, launch_rpm, boost_psi, nos_jet_1, ignition_adv_deg, plan_short_shift, plan_nos_from, plan_soft_launch), `pit_lines()`, only between runs of an event ("Pit stops are between runs"); applies to `Session.build.tune` with `apply_clamp()`, saves. Tests: allowed only between runs, clamped values, next run's spec uses it, non-pit fields refused.

### Task 4: Contracts
`AiProfile.hireable`, `salary` (generator); `Career.contracts` [{id, loyalty}], `reputation`; `hire(id)`, `fire(id)`, salaries in bills (and `bills_due`), quits under 20 loyalty at bills, `driver_result(id, won, broke)`, `team_result(won, event_won, broke)`; DRIVERS tab (`driver_lines()`, `hire_driver(id)`, `fire_driver(id)`). Tests: hire rules (hireable, reputation, max 2, money not needed up front), salary in bills, loyalty quit, reputation changes, save roundtrip.

### Task 5: Send a driver
RACE tab driver picker (`set_driver(id)`; "" = you); events built with your car but driven by the contracted driver (`RaceEvent.driver_id`, `plan`); race scene drives the human lane with `AiDriver` + plan (watch mode: R doesn't forfeit, HUD says "Watching <name>"); settlement pays 30 % to the driver (ledger), updates loyalty, reputation and the team ladder. Tests: watch mode lane driven by AI (no input needed to finish), plan changes shift points / NOS gear / launch rpm, share paid once, loyalty/reputation updated, can't send someone not under contract.

### Task 6: Balance and docs
`tests/unit/test_mechanic_balance.gd`, `docs/playtest/2026-12-stage7b.md`, README: dial-in margins of AI (spread of ET − dial), how often a hired driver wins call-outs vs the player bot, salary vs income.
