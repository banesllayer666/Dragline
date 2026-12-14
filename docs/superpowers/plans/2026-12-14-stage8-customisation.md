# Stage 8 — Customisation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Deep car and driver customisation that shows in every race, costs money and hours in a career, and travels online.

**Spec:** `docs/superpowers/specs/2026-12-14-customisation-design.md`.

## Global Constraints
- Headless tests; suite green at each commit (516 at start). Looks are visual only (no physics change: every balance pin holds).
- Option lists and costs exactly as in the spec; nickname 1–16 chars.
- Online protocol `rg-0.6`; old saves and old snapshots without looks get defaults.
- Commits as banesllayer666 ending `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus
- Bad look data (save, network) never crashes drawing: unknown options fall back to defaults. → Task 1.
- Career charges exactly once per real change (setting the same value is free). → Task 4.
- The player's car in every race mode uses their livery; AI lanes use signature looks; online peers see each other's looks. → Tasks 2, 5, 6.
- Body kit / wing / ride height change the drawn silhouette, not the car's physics. → Task 2.

### Task 1: Livery and DriverLook data
`src/style/livery.gd` (class Livery: fields per spec, `PALETTE`, option lists, `to_dict/from_dict` with fallback per field, `random_for(seed)`), `src/style/driver_look.gd` (class DriverLook). Session keeps `livery`, `driver_look`, saved in the save dict. Tests: defaults, roundtrip, bad fields fall back, random_for deterministic, save/load and old save defaults.

### Task 2: CarView draws the livery
CarView `livery: Livery`; `silhouette() -> Array[Rect2]` (body rects incl. kit/wing/scoop/ride height); draw paint zones, stripe, number, sponsors, wheels style/colour, tint, exhaust flames on NOS. Race scene applies the player's livery to their lane and keeps lane colours as the default for AI without looks. Tests: silhouette changes with kit/wing/scoop/ride height; drawing every option combination doesn't error; player lane view gets Session.livery; physics spec unchanged by looks.

### Task 3: Driver look and nickname
DriverView portrait (`src/style/driver_view.gd`); nickname replaces "You" in events, labels and the garage header; online hello defaults to the nickname. Tests: event entrant name = nickname; header shows it; invalid nickname refused.

### Task 4: STYLE tab
Garage tab "style": `style_lines()`, `set_look(field, value) -> String` (career: cost + hours per spec via can_work/charge; same value free; sandbox free), live CarView + DriverView preview. Tests: each field applies; costs and hours; refused when broke / no hours; free when unchanged; sandbox free.

### Task 5: AI signature looks
Generator writes a `livery` dict per AiProfile (deterministic from the driver id); race lanes for AI use it. Tests: every driver has a valid distinct-ish look; lane views use it.

### Task 6: Looks online
`set_car` carries `look` (livery dict); Lobby stores it; race lanes include `look`; NetRace keeps `looks`; race scene applies them; VERSION rg-0.6. Tests: look through the loopback reaches the other client's lane view; bad look → default; version.

### Task 7: Docs
README + a short "customisation" section in docs; screenshot-free.
