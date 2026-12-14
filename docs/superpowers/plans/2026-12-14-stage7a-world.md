# Stage 7a — The World Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Five regions with legal strips and street spots (1/8 and 1/4 mile), regional weather and driver rosters, a ranking ladder per region that unlocks the next and the finals, and heat/raids on the street.

**Architecture:** `Timeslip`/`DragRun`/`MultiRace` take a finish distance (default 1/4, so nothing changes). World content is data (`Region`, `Venue` resources from `tools/gen_world.gd`; regional `AiProfile`s under `data/drivers/<region>/`). The career gains a `World` state (region, unlocked, ladders, heat, impound). The RACE tab picks a venue; events carry the venue's distance and conditions.

**Tech Stack:** Godot 4.8, GDScript, GUT 9.6.1.

**Spec:** `docs/superpowers/specs/2026-12-14-world-design.md`.

## Global Constraints
- Headless tests; suite green at every commit (428 at start). Quarter-mile behaviour unchanged (all balance pins hold).
- `AiProfile.all()` keeps returning exactly today's 8 region-1 drivers (old tests and the online server rely on it); regional drivers come from `AiProfile.for_region(id)`.
- Numbers from the spec: 1/8 = 201.168 m; travel $300 × region number; heat +20 heads-up / +30 wide, −5/day, raid chance heat/200; fine $400 × region; run: 60 % escape, else fine × 2 + impound 2 days; bracket win +2 places; call-out up to 2 places above.
- Online keeps the quarter mile; protocol unchanged.
- Commits as banesllayer666, ending `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus
- 1/8-mile races: results, AI release, timeslip panel, track finish line and coasting all use the venue distance. → Task 1.
- Ladder moves never duplicate or drop a driver; the player is always exactly once on the ladder. → Task 4.
- A raid always ends the night exactly once (entry kept, fine paid or impound), never leaves a paid night pending. → Task 6.
- Old career saves (no world state) load into region 1 at #9. → Task 4.
- Impounded car can't race but the garage still works. → Task 6.

---

### Task 1: Finish distance
**Files:** Modify `src/sim/timeslip.gd`, `drag_run.gd`, `multi_race.gd`, `race_rules.gd`, `src/race/timeslip_panel.gd`, `track_view.gd`, `race.gd`, `race_event.gd`, `ai_driver.gd` (simulate), `src/net/*` (use `et_s()`/`mph()`); Test `tests/unit/test_distance.gd`
**Produces:** `Timeslip.new(ref, green, finish_m := QUARTER_M)`; `finish_m`, `et_s()`, `mph()` (at finish), `is_complete()` at finish; `DragRun.finish_m` (set before arming; passed to its timeslip); `MultiRace.new(specs, tree, seed, finish_m := QUARTER_M)`; `RaceRules` totals use `et_s()`; `RaceEvent.finish_m` (default quarter) used by AI sims and the race scene; timeslip panel prints only marks up to the finish ("1/8 ET/MPH" final lines on an eighth); `TrackView.finish_m`.
- [ ] Tests: eighth run completes at 201 m with ET ≈ quarter run's 1/8 ET; quarter unchanged; RaceRules on eighth; MultiRace eighth all finish; panel lines for eighth have no 1/4 lines; race scene event with eighth distance finishes and shows results.

### Task 2: Regions and venues (data)
**Files:** Create `src/world/region.gd`, `src/world/venue.gd`, `src/world/world_data.gd`, `tools/gen_world.gd`, `data/world/*.tres`; Modify `src/sim/conditions.gd` (`roll_for(rng, profile: Dictionary)`); Test `tests/unit/test_world_data.gd`
**Produces:** `Venue` (id, display_name, region, legal: bool, finish_m, prepped); `Region` (id, number, display_name, feel, air_min/max, humidity_min/max, altitude_m, rain_chance, venues: PackedStringArray); `WorldData.regions() -> Array[Region]` (by number), `region(id)`, `venue(id)`, `venues_in(region_id) -> Array[Venue]`; `Conditions.roll_for(rng, region, venue)` (ranges from the region; street = not prepped).
- [ ] Tests: 5 regions in order with the table's venues and distances; every venue's region exists; roll_for respects ranges/altitude/prep; finals has no street spot.

### Task 3: Regional drivers
**Files:** Modify `tools/gen_drivers.gd`, `src/race/ai_profile.gd`; Create `data/drivers/{sundown,minato,alpenfeld}/*.tres`; Test `tests/unit/test_regional_drivers.gd`
**Produces:** `AiProfile.region` (""=harlan), `personality`; `AiProfile.for_region(id) -> Array[AiProfile]` (harlan = `all()`); `AiProfile.finals_field() -> Array[AiProfile]`; 8 drivers per new region, stronger each region (quicker cars, sharper reactions).
- [ ] Tests: all() unchanged (8); each region 8 unique ids/names; median bot ET per region strictly improves region to region; finals field = 7 drivers incl. each region's strongest.

### Task 4: World state in the career (ladders, travel, unlocks)
**Files:** Create `src/world/world_state.gd`; Modify `src/career/career.gd` (holds it, saves it), `src/core/session.gd`; Test `tests/unit/test_world_state.gd`
**Produces:** `WorldState`: `region := "harlan"`, `unlocked: Array[String]`, `ladders: Dictionary` region → Array[String] (driver ids + "YOU"), `heat: Dictionary` venue → float, `impound_until := 0`, `won := false`; `rank_of_player(region) -> int` (1-based); `callout_targets(region) -> Array[String]` (1–2 above); `apply_callout_win(region, driver_id)`, `apply_bracket_win(region)` (+2 places, unlock next region at #1), `travel(region_id) -> String`, `decay_heat()`, `to_dict/from_dict`. Career: `world`, travel spends money and ends the day; old saves → fresh world.
- [ ] Tests: start ladder (player #9); call-out swap; bracket +2 capped at #1; #1 unlocks next; Alpenfeld #1 unlocks finals; travel rules (locked, money, day ends); heat decay; save roundtrip; old career save → region 1.

### Task 5: RACE tab venues and events
**Files:** Modify `src/garage/garage.gd`, `src/race/race_event.gd`, `src/career/career.gd`; Test `tests/unit/test_venues_ui.gd`
**Produces:** RACE tab venue picker (`select_venue(id)`, `venue_lines()`); legal strip: test night, call-out heads-up (`start_callout(driver_id)`), region bracket; street spot: heads-up grudge vs a random region driver, 8-wide; events get the venue's distance and `Conditions.roll_for` (career: tonight's conditions are rolled for the current region each morning); entry/purse scale with region number (×1, ×1.5, ×2, ×3, finals ×5); settlement updates the ladder (call-out or bracket win) and heat; finals bracket when unlocked; winning it sets `won`.
- [ ] Tests: venue list for region; call-out targets only; callout win moves ladder via settlement; bracket at street refused; street event distance 1/8 at Mill Road; purse scaling; finals win → won + title shows "Number 1".

### Task 6: Heat and raids
**Files:** Modify `src/career/career.gd`, `src/world/world_state.gd`, `src/garage/garage.gd`; Test `tests/unit/test_raids.gd`
**Produces:** on starting a street night: heat raid roll (`world.raid_roll(rng, venue) -> bool`); a raid stops the start and sets `pending_raid` {venue}; garage shows the choice: `raid_pay_fine()` / `raid_run()`; both end the night (day ends), fine/escape/impound per spec; `impounded()` blocks every race start ("Your car is impounded until day N"); heat added after a street night; RACE tab shows heat.
- [ ] Tests: zero heat never raids; heat 100 raids ~half (seeded); fine paid; run escape vs caught (seeded) incl. impound 2 days; impound blocks races not garage work; heat add & decay.

### Task 7: Balance and docs
**Files:** `tests/unit/test_world_balance.gd`, `docs/playtest/2026-12-stage7a.md`, `README.md`
- [ ] Measure region rosters (bot ET ranges per region), eighth vs quarter times, raid odds over a season of street nights; pin sensible orderings; write the log.
