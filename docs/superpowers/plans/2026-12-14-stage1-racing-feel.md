# Stage 1 — Racing Feel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A playable solo drag run in Godot 4: one car, one 1/4-mile strip, staging, Christmas tree (pro/full), transbrake launch, manual shifting, NOS, and a timeslip at the end.

**Architecture:** All race logic is pure GDScript `RefCounted` classes under `src/sim/` (car physics, tree, timeslip, run phase machine), stepped at a fixed 120 Hz and fully deterministic, so it is unit-tested headless with GUT. The race scene under `src/race/` only reads input, feeds `DragRun.step()`, and draws placeholder pixel visuals and HUD.

**Tech Stack:** Godot 4 (latest stable, standard build — not .NET), GDScript, GUT 9.x (Godot Unit Test), PowerShell test runner, git.

**Spec:** `docs/superpowers/specs/2026-12-14-redline-garage-design.md` (sections 3, 5, 7 apply to this stage)

## Global Constraints

- Godot 4 latest stable, standard (non-.NET) build; GDScript only.
- Base resolution **480×270**, window **1920×1080**, stretch mode `viewport`, scale mode `integer`, default texture filter **nearest**.
- Physics **120 ticks/s**; all simulation runs in `_physics_process` with `dt = 1.0 / 120.0`.
- Simulation is **deterministic**: same `CarSpec` + same seed + same per-tick inputs ⇒ bit-identical results. No `randf()` global calls in `src/sim/`; only a seeded `RandomNumberGenerator`.
- **Fictional names only** — no real makes, models or logos. Starter car: "Vortek Stinger GT".
- Distances are metres internally; displayed speeds in mph (`mps × 2.236936`).
- Stage 1 **excludes** (later stages): burnout & tyre temperature, wheelies, opponents/bracket/dial-in, data-log graph, weather, faults, garage/tuning UI. Do not build them.

## Review Focus

1. **Shift spam** — pressing shift up while already shifting, or up and down in the same tick, must be ignored (no double shift, no gear skip). → Task 3 `test_shift_ignored_while_shifting`, `test_up_and_down_same_tick_only_up`.
2. **Money-shift downshift** — a downshift that would put the engine past the limiter must be refused. → Task 3 `test_downshift_refused_over_limiter`.
3. **NOS held at the wrong time** — NOS held while on the transbrake, below `nos_min_rpm`, or during a shift must neither add torque nor drain the bottle. → Task 4 `test_nos_inactive_on_transbrake_and_shifting`, `test_nos_ignored_below_min_rpm`.
4. **Transbrake pressed mid-run** — once launched, holding the transbrake again must not stop the car. → Task 7 `test_transbrake_ignored_after_launch`.
5. **Partial (analog) throttle** — a gamepad trigger at 50% must give roughly half the engine torque, not full or none. → Task 3 `test_half_throttle_half_torque`.

---

## File Structure

```
redline-garage/
  project.godot                    # display/physics/input settings
  .gitignore
  tools/run_tests.ps1              # imports project, runs GUT headless
  addons/gut/                      # GUT (vendored)
  data/cars/vortek_stinger_gt.tres # starter CarSpec
  src/sim/car_spec.gd              # CarSpec Resource: all car numbers + torque_at()
  src/sim/run_input.gd             # RunInput: one tick of player input
  src/sim/car_sim.gd               # CarSim: engine, clutch, gears, traction, NOS, aero
  src/sim/christmas_tree.gd        # ChristmasTree: light timing, pro/full
  src/sim/timeslip.gd              # Timeslip: interpolated mark crossings, RT, ET, MPH
  src/sim/drag_run.gd              # DragRun: staging → tree → run → finish state machine
  src/race/race.tscn               # main scene (root Node2D + race.gd)
  src/race/race.gd                 # input → DragRun, owns views, restart
  src/race/track_view.gd           # draws strip, beams, distance boards, scrolling fence
  src/race/car_view.gd             # draws placeholder pixel car
  src/race/hud.gd                  # tach, gear, speed, shift light, NOS, tree, staging bulbs
  src/race/timeslip_panel.gd       # end-of-run timeslip
  tests/helpers/bot_driver.gd      # scripted driver for tests
  tests/unit/test_*.gd             # GUT tests
```

---

### Task 1: Install Godot, create the project, wire up GUT

**Files:**
- Create: `project.godot`, `.gitignore`, `tools/run_tests.ps1`, `addons/gut/**`, `tests/unit/test_sanity.gd`

**Interfaces:**
- Produces: `powershell -File tools/run_tests.ps1 [extra GUT args]` — exits 0 when all tests pass. Uses `$env:GODOT` if set, else `godot` on PATH.

- [ ] **Step 1: Install Godot** — `winget install --id GodotEngine.GodotEngine -e --accept-source-agreements --accept-package-agreements`. Verify with `godot --version` (prints `4.x.stable...`). If `godot` is not on PATH, find the exe under `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine*` and set a user env var `GODOT` to its full path (use the `_console.exe` variant if present, so output reaches the terminal).

- [ ] **Step 2: git init** in `<project root>`. `.gitignore`: `.godot/`, `*.tmp`, `export/`. (Commit `.import` files; ignore only `.godot/`.)

- [ ] **Step 3: Create `project.godot`** with: `config/name="Redline Garage"`, `run/main_scene="res://src/race/race.tscn"`, `display/window/size/viewport_width=480`, `viewport_height=270`, `window_width_override=1920`, `window_height_override=1080`, `display/window/stretch/mode="viewport"`, `stretch/scale_mode="integer"`, `rendering/textures/canvas_textures/default_texture_filter=0`, `physics/common/physics_ticks_per_second=120`, `physics/common/max_physics_steps_per_frame=8`. Input map actions (deadzone 0.2):
  | action | keys | gamepad |
  |---|---|---|
  | `throttle` | W, Up | right trigger (axis 5) |
  | `transbrake` | Space | button A (0) |
  | `shift_up` | E, D | RB (10) |
  | `shift_down` | Q, A | LB (9) |
  | `nos` | N, Left Shift | button X (2) |
  | `restart` | R | Start (6) |
  | `toggle_tree` | T | Back (4) |

- [ ] **Step 4: Vendor GUT** — download the latest GUT 9.x release from `github.com/bitwes/Gut` whose README lists support for the installed Godot version; copy its `addons/gut` into the project; enable the plugin in `project.godot` (`[editor_plugins] enabled=PackedStringArray("res://addons/gut/plugin.cfg")`).

- [ ] **Step 5: Write `tools/run_tests.ps1`** — resolve Godot (`$env:GODOT` or `godot`), run `& $godot --headless --path <projectRoot> --import` (registers `class_name`s; required before tests), then `& $godot --headless --path <projectRoot> -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gexit @args`; exit with Godot's exit code.

- [ ] **Step 6: Write sanity test** `tests/unit/test_sanity.gd` (`extends GutTest`): `test_math_works(): assert_eq(1 + 1, 2)`.

- [ ] **Step 7: Run** `powershell -File tools/run_tests.ps1` — Expected: exit 0, GUT summary shows 1 passing, 0 failing.

- [ ] **Step 8: Commit** everything including `docs/` (spec + this plan): `git add -A && git commit -m "Set up Godot project, GUT and test runner"`.

---

### Task 2: CarSpec resource and the starter car

**Files:**
- Create: `src/sim/car_spec.gd`, `data/cars/vortek_stinger_gt.tres`
- Test: `tests/unit/test_car_spec.gd`

**Interfaces:**
- Produces: `class_name CarSpec extends Resource` with `@export` fields (all `float` unless noted):
  `display_name: String`, `mass_kg`, `torque_curve: PackedVector2Array` (x=rpm ascending, y=N·m), `idle_rpm`, `rev_limiter_rpm`, `shift_light_rpm`, `launch_rpm`, `gear_ratios: PackedFloat32Array`, `final_drive`, `drivetrain_efficiency`, `shift_time_s`, `tyre_radius_m`, `tyre_grip`, `rear_weight_fraction`, `cg_height_m`, `wheelbase_m`, `drag_area_m2`, `rolling_resistance`, `nos_hp`, `nos_capacity_s`, `nos_min_rpm`.
  `func torque_at(rpm: float) -> float` — linear interpolation over `torque_curve`, clamped to the first/last y outside the range.
  `func gear_count() -> int`.

Starter car values (`vortek_stinger_gt.tres`):
`display_name="Vortek Stinger GT"`, `mass_kg=1400`, `torque_curve=[(1000,250),(2000,320),(3000,380),(4000,410),(5000,400),(6000,360),(6800,320),(7000,300)]`, `idle_rpm=900`, `rev_limiter_rpm=7000`, `shift_light_rpm=6600`, `launch_rpm=4500`, `gear_ratios=[3.35,1.99,1.33,1.00,0.68]`, `final_drive=3.73`, `drivetrain_efficiency=0.85`, `shift_time_s=0.25`, `tyre_radius_m=0.32`, `tyre_grip=1.1`, `rear_weight_fraction=0.48`, `cg_height_m=0.5`, `wheelbase_m=2.5`, `drag_area_m2=0.7`, `rolling_resistance=0.015`, `nos_hp=75`, `nos_capacity_s=10`, `nos_min_rpm=3000`.

- [ ] **Step 1: Write failing tests** in `tests/unit/test_car_spec.gd`, loading `res://data/cars/vortek_stinger_gt.tres`:
```gdscript
func test_torque_interpolates():
    assert_almost_eq(spec.torque_at(1500.0), 285.0, 0.001)
    assert_almost_eq(spec.torque_at(4000.0), 410.0, 0.001)
func test_torque_clamps_outside_curve():
    assert_almost_eq(spec.torque_at(500.0), 250.0, 0.001)
    assert_almost_eq(spec.torque_at(9000.0), 300.0, 0.001)
func test_starter_car_loads():
    assert_eq(spec.display_name, "Vortek Stinger GT")
    assert_eq(spec.gear_count(), 5)
```
- [ ] **Step 2: Run** `powershell -File tools/run_tests.ps1 -gselect=test_car_spec.gd` — Expected: FAIL (CarSpec / resource missing).
- [ ] **Step 3: Implement** `src/sim/car_spec.gd` and write the `.tres` with the values above.
- [ ] **Step 4: Run** the same command — Expected: 3 passing.
- [ ] **Step 5: Commit** `git add src/sim/car_spec.gd data/cars tests/unit/test_car_spec.gd && git commit -m "Add CarSpec and starter car"`.

---

### Task 3: CarSim — engine, launch, traction, gears

**Files:**
- Create: `src/sim/run_input.gd`, `src/sim/car_sim.gd`, `tests/helpers/bot_driver.gd`
- Test: `tests/unit/test_car_sim.gd`

**Interfaces:**
- Consumes: `CarSpec` (Task 2).
- Produces:
  - `class_name RunInput extends RefCounted`: `var throttle: float = 0.0` (0..1), `var transbrake: bool`, `var shift_up: bool` (pressed this tick), `var shift_down: bool` (pressed this tick), `var nos: bool`. `static func make(throttle: float, transbrake: bool, shift_up := false, shift_down := false, nos := false) -> RunInput`.
  - `class_name CarSim extends RefCounted`: `func _init(car_spec: CarSpec)`; `func step(input: RunInput, dt: float) -> void`.
    State (read-only to others): `spec: CarSpec`, `time_s`, `speed_mps`, `wheel_speed_mps`, `distance_m`, `accel_mps2`, `engine_rpm`, `gear: int` (1-based, starts 1), `is_shifting: bool`, `wheelspin: bool`, `limiter_hit: bool` (since last gear change), `nos_active: bool`, `nos_remaining_s` (starts `spec.nos_capacity_s`), `shift_log: Array[Dictionary]` — entries `{"time_s": float, "from_gear": int, "to_gear": int, "rpm": float, "quality": String}` where quality ∈ `"early"|"perfect"|"late"|"over_rev"|"down"`.
    `func shift_light_on() -> bool` — `engine_rpm >= spec.shift_light_rpm - 250`.
  - `class_name BotDriver extends RefCounted` (tests only): `func _init(nos_from_gear := 0)` (0 = never); `func input_for(car: CarSim) -> RunInput` — full throttle, `shift_up` true when `engine_rpm >= spec.shift_light_rpm` and not shifting and not top gear, `nos` true when `nos_from_gear > 0 and car.gear >= nos_from_gear`.
    `static func run_quarter(car: CarSim, driver: BotDriver) -> Dictionary` — step `RunInput.make(1.0, true)` for 1.0 s, then `driver.input_for(car)` until `distance_m >= 402.336` or 30 s; returns `{"et": seconds since release, "sixty_ft": seconds to 18.288 m, "mph": average speed over the last 20.1168 m × 2.236936}`.

**Constants** (in `car_sim.gd`): `G=9.81`, `AIR_DENSITY=1.2`, `REV_UP_RPM_S=9000`, `REV_DOWN_RPM_S=6000`, `CLUTCH_SLIP_EPS_RPM=30`, `CLUTCH_LOCK_RPM_S=3500`, `SLIP_PEAK_MPS=1.0`, `SPIN_GRIP_FACTOR=0.8`, `WHEEL_EQUIV_MASS_KG=150`, `HP_TO_W=745.7`, `SHIFT_WINDOW_RPM=250`.

**`step()` algorithm** (order matters; NOS terms come in Task 4 — leave `nos_torque = 0.0` here):
```
time_s += dt; thr = clamp(input.throttle, 0, 1)
if input.transbrake:                       # held on the line
    target = idle + thr * (launch_rpm - idle)
    engine_rpm = move_toward(engine_rpm, target, (REV_UP if target > engine_rpm else REV_DOWN) * dt)
    speed = wheel_speed = accel = 0; return
# shifting (one request per tick; up wins over down; ignored while shifting)
if is_shifting: shift_timer -= dt; if shift_timer <= 0: gear = pending_gear; is_shifting = false; limiter_hit = false
elif input.shift_up and gear < gear_count: log quality(engine_rpm, limiter_hit); begin shift to gear+1
elif input.shift_down and gear > 1 and rpm_for(gear-1) < rev_limiter: log "down"; begin shift to gear-1
ratio = gear_ratios[gear-1] * final_drive
wheel_equiv_rpm = wheel_speed / tyre_radius * 60 / TAU * ratio
eng_t = thr * torque_at(engine_rpm) + nos_torque
if engine_rpm >= rev_limiter: eng_t = 0; limiter_hit = true
if is_shifting:      drive_t = 0; engine_rpm = move_toward(engine_rpm, max(rpm_for(pending_gear), idle), REV_DOWN*dt)
elif engine_rpm > wheel_equiv_rpm + CLUTCH_SLIP_EPS:     # clutch slipping (launch)
                     drive_t = eng_t * ratio * eff; engine_rpm = max(wheel_equiv_rpm, engine_rpm - CLUTCH_LOCK*dt)
else:                drive_t = eng_t * ratio * eff; engine_rpm = max(wheel_equiv_rpm, idle)
drive_f = drive_t / tyre_radius
rear_load = mass*G*rear_weight_fraction + mass*accel*cg_height/wheelbase
max_tr = tyre_grip * max(rear_load, 0)
slip = wheel_speed - speed
traction = max_tr*clamp(slip/SLIP_PEAK, -1, 1) if slip <= SLIP_PEAK else max_tr*SPIN_GRIP_FACTOR
wheelspin = slip > SLIP_PEAK
resist = 0.5*AIR_DENSITY*drag_area*speed² + (rolling*mass*G if speed > 0 else 0)
accel = (traction - resist)/mass
speed = max(0, speed + accel*dt)
wheel_speed = max(0, wheel_speed + (drive_f - traction)/WHEEL_EQUIV_MASS*dt)
distance += speed*dt
```
`rpm_for(g)` = `wheel_speed / tyre_radius * 60 / TAU * gear_ratios[g-1] * final_drive`. Upshift quality: `limiter_hit` → `"over_rev"`; `rpm < shift_light - 250` → `"early"`; `rpm > shift_light + 250` → `"late"`; else `"perfect"`.

- [ ] **Step 1: Write failing tests** in `tests/unit/test_car_sim.gd`:
```gdscript
func test_transbrake_revs_to_launch_rpm_without_moving():  # 2 s at throttle 1 on transbrake
    assert_almost_eq(car.engine_rpm, 4500.0, 1.0); assert_eq(car.speed_mps, 0.0)
func test_full_quarter_with_bot_is_plausible():
    var r := BotDriver.run_quarter(car, BotDriver.new())
    assert_between(r.et, 12.0, 15.5); assert_gte(car.gear, 4)
func test_deterministic():  # two fresh sims, same 2000 bot ticks
    assert_eq(a.distance_m, b.distance_m); assert_eq(a.speed_mps, b.speed_mps); assert_eq(a.engine_rpm, b.engine_rpm)
func test_rev_limiter_holds():  # launch, full throttle in 1st for 5 s, never shift
    assert_lte(max_rpm_seen, 7000.0 + 120.0); assert_true(car.limiter_hit)
func test_shift_cuts_drive_for_shift_time():  # at 6600 rpm in 1st press shift_up
    # every tick before 0.25 s has passed: gear == 1; from the 5th tick after the press until then: accel_mps2 <= 1e-3
    # (the first ticks may still carry tyre slip); first tick after 0.25 s: gear == 2
func test_shift_ignored_while_shifting():  # shift_up on two consecutive ticks
    # after shift completes: gear == 2, shift_log.size() == 1
func test_up_and_down_same_tick_only_up():  # in 2nd gear, shift_up and shift_down both true
    # after shift completes: gear == 3
func test_downshift_refused_over_limiter():  # in 2nd at 6600 rpm press shift_down
    assert_eq(car.gear, 2); assert_eq(car.shift_log.size(), 1)  # only the earlier 1→2
func test_shift_quality_labels():  # shift at 5000 → "early"; at 6600 → "perfect"; after hitting limiter → "over_rev"
func test_half_throttle_half_torque():  # two sims driven identically into 3rd gear at ~4000 rpm, then 0.5 s at throttle 0.5 vs 1.0
    assert_between(speed_gain_half / speed_gain_full, 0.35, 0.65)   # drag/rolling push it a little under 0.5
func test_low_grip_high_launch_spins():  # spec.duplicate() with tyre_grip 0.6 + launch_rpm 7000 vs default spec, both via run_quarter
    assert_true(spun_at_some_tick); assert_gt(low.sixty_ft, default.sixty_ft)
```
(60 ft = 18.288 m of `distance_m` after release.)
- [ ] **Step 2: Run** `powershell -File tools/run_tests.ps1 -gselect=test_car_sim.gd` — Expected: FAIL (classes missing).
- [ ] **Step 3: Implement** `run_input.gd`, `car_sim.gd`, `tests/helpers/bot_driver.gd` per the interfaces and algorithm above.
- [ ] **Step 4: Run** — Expected: all pass. If only `test_full_quarter_with_bot_is_plausible` misses the range, tune `tyre_grip`/`drag_area_m2` in the `.tres` (not the test range) and note the change in the commit message.
- [ ] **Step 5: Commit** `git commit -m "Add CarSim longitudinal physics, clutch, gears and traction"` (add the files above).

---

### Task 4: NOS

**Files:**
- Modify: `src/sim/car_sim.gd`
- Test: `tests/unit/test_car_sim_nos.gd`

**Interfaces:**
- Consumes/produces: same `CarSim` API; `nos_active`, `nos_remaining_s` now live.

Rule (replaces `nos_torque = 0.0`, computed before `eng_t`): `nos_active = input.nos and nos_remaining_s > 0 and thr >= 0.9 and engine_rpm >= nos_min_rpm and not is_shifting` (always false on transbrake). `nos_torque = nos_hp * HP_TO_W / (engine_rpm * TAU / 60)` when active, else 0; when active `nos_remaining_s = max(0, nos_remaining_s - dt)`.

- [ ] **Step 1: Write failing tests:**
```gdscript
func test_nos_raises_trap_speed():   # BotDriver.run_quarter with BotDriver.new(2) vs BotDriver.new(0), fresh sims
    assert_gt(nos.mph, plain.mph + 3.0); assert_lt(nos.et, plain.et)
func test_nos_drains_and_stops():    # hold nos in 4th >3000 rpm for 12 s
    assert_eq(car.nos_remaining_s, 0.0); assert_false(car.nos_active)
func test_nos_ignored_below_min_rpm():  # engine_rpm < 3000, nos held
    assert_false(car.nos_active); assert_eq(car.nos_remaining_s, 10.0)
func test_nos_inactive_on_transbrake_and_shifting():
    # on transbrake with nos held 1 s → remaining 10.0; during a shift → nos_active false
```
- [ ] **Step 2: Run** `... -gselect=test_car_sim_nos.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** the rule in `car_sim.gd`.
- [ ] **Step 4: Run** NOS tests and the full suite — Expected: all pass.
- [ ] **Step 5: Commit** `git commit -m "Add NOS to CarSim"`.

---

### Task 5: Christmas tree

**Files:**
- Create: `src/sim/christmas_tree.gd`
- Test: `tests/unit/test_christmas_tree.gd`

**Interfaces:**
- Produces: `class_name ChristmasTree extends RefCounted`; `enum TreeType { PRO, FULL }`; `func _init(type: TreeType, start_time_s: float)`; `var type: TreeType`; `var start_time_s: float`;
  `func green_time_s() -> float` (PRO: start+0.4; FULL: start+1.5);
  `func reference_time_s() -> float` (PRO: start; FULL: start+1.0 — the last amber);
  `func lit_lights(t: float) -> Array[String]` from `"amber1","amber2","amber3","green"`: PRO → all three ambers in [start, start+0.4), `["green"]` from 0.4; FULL → amber1 [0,0.5), amber2 [0.5,1.0), amber3 [1.0,1.5), green from 1.5; empty before start.

- [ ] **Step 1: Write failing tests:**
```gdscript
func test_pro_tree():   # start 2.0
    assert_almost_eq(tree.green_time_s(), 2.4, 1e-6); assert_almost_eq(tree.reference_time_s(), 2.0, 1e-6)
    assert_eq(tree.lit_lights(2.1), ["amber1","amber2","amber3"]); assert_eq(tree.lit_lights(2.5), ["green"])
    assert_eq(tree.lit_lights(1.9), [])
func test_full_tree():  # start 0.0
    assert_eq(tree.lit_lights(0.2), ["amber1"]); assert_eq(tree.lit_lights(0.7), ["amber2"])
    assert_eq(tree.lit_lights(1.2), ["amber3"]); assert_eq(tree.lit_lights(1.6), ["green"])
    assert_almost_eq(tree.green_time_s(), 1.5, 1e-6); assert_almost_eq(tree.reference_time_s(), 1.0, 1e-6)
```
- [ ] **Step 2: Run** `... -gselect=test_christmas_tree.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** `christmas_tree.gd`.
- [ ] **Step 4: Run** — Expected: pass.
- [ ] **Step 5: Commit** `git commit -m "Add Christmas tree timing"`.

---

### Task 6: Timeslip

**Files:**
- Create: `src/sim/timeslip.gd`
- Test: `tests/unit/test_timeslip.gd`

**Interfaces:**
- Produces: `class_name Timeslip extends RefCounted`;
  constants (metres from the start line): `ROLLOUT_M=0.292`, `FT60_M=18.288`, `FT330_M=100.584`, `EIGHTH_M=201.168`, `FT1000_M=304.8`, `QUARTER_M=402.336`, `TRAP_M=20.1168`;
  `func _init(reference_time_s: float, green_time_s: float)`;
  `func record(t_prev: float, front_prev: float, t_now: float, front_now: float) -> void` — for every mark (the above plus `EIGHTH_M-TRAP_M` and `QUARTER_M-TRAP_M`) first crossed in `(front_prev, front_now]`, store the linearly interpolated crossing time;
  getters returning **-1.0 when not reached**: `reaction_time_s()` (leave − reference, where leave = crossing of `ROLLOUT_M`), `red_light() -> bool` (leave < green), `sixty_ft_s()`, `three_thirty_ft_s()`, `eighth_et_s()`, `eighth_mph()`, `thousand_ft_s()`, `quarter_et_s()`, `quarter_mph()` — ETs are crossing − leave; MPH = `TRAP_M / (t(mark) − t(mark − TRAP_M)) × 2.236936`; `is_complete() -> bool` (quarter reached).

- [ ] **Step 1: Write failing tests** — feed a constant 10 m/s car from front 0.0 at t=1.0 in 1/120 s ticks, reference 0.6, green 1.0:
```gdscript
func test_constant_speed_splits():
    assert_almost_eq(slip.reaction_time_s(), 0.4 + 0.0292, 1e-4); assert_false(slip.red_light())
    assert_almost_eq(slip.sixty_ft_s(), (18.288 - 0.292) / 10.0, 1e-4)
    assert_almost_eq(slip.quarter_et_s(), (402.336 - 0.292) / 10.0, 1e-4)
    assert_almost_eq(slip.eighth_mph(), 22.36936, 1e-3); assert_true(slip.is_complete())
func test_red_light_when_leaving_before_green():  # same feed, green 1.5
    assert_true(slip.red_light())
func test_unreached_marks_are_minus_one():  # stop feeding at 50 m
    assert_eq(slip.quarter_et_s(), -1.0); assert_false(slip.is_complete())
```
- [ ] **Step 2: Run** `... -gselect=test_timeslip.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** `timeslip.gd`.
- [ ] **Step 4: Run** — Expected: pass.
- [ ] **Step 5: Commit** `git commit -m "Add timeslip with interpolated splits and trap speeds"`.

---

### Task 7: DragRun — staging, tree, launch, finish

**Files:**
- Create: `src/sim/drag_run.gd`
- Test: `tests/unit/test_drag_run.gd`

**Interfaces:**
- Consumes: `CarSpec`, `RunInput`, `CarSim`, `ChristmasTree`, `Timeslip`, `BotDriver` (tests).
- Produces: `class_name DragRun extends RefCounted`;
  `enum Phase { STAGING, STAGED, TREE, RUNNING, FINISHED }`;
  constants `START_FRONT_M=-1.5`, `PRE_STAGE_M=-0.178`, `STAGE_M=0.0`, `DEEP_LIMIT_M=0.30`, `CREEP_SPEED_MPS=0.5`, `TREE_DELAY_MIN_S=0.6`, `TREE_DELAY_MAX_S=1.2`;
  `func _init(car_spec: CarSpec, tree_type: ChristmasTree.TreeType, seed: int)`;
  `func step(input: RunInput, dt: float) -> void`;
  state: `phase: Phase`, `time_s`, `front_m` (starts `START_FRONT_M`), `car: CarSim`, `tree: ChristmasTree` (null until the tree is armed), `timeslip: Timeslip` (null until then), `disqualified_reason: String` (empty if none);
  `func pre_stage_lit() -> bool` (`front_m >= PRE_STAGE_M`), `func stage_lit() -> bool` (`front_m >= STAGE_M`).

Rules:
- **STAGING / STAGED:** always call `car.step` with `transbrake=true` (engine revs, car held). If `throttle > 0.1` and not `transbrake`, `front_m += CREEP_SPEED_MPS*dt`. Phase becomes STAGED when `stage_lit()`. If `front_m > DEEP_LIMIT_M` → FINISHED, `disqualified_reason = "Rolled through the beams"`.
- **Arming:** in STAGED with `transbrake` held → `tree = ChristmasTree.new(type, time_s + rng.randf_range(0.6, 1.2))`, `timeslip = Timeslip.new(tree.reference_time_s(), tree.green_time_s())`, phase TREE. `rng` is a `RandomNumberGenerator` with `seed = seed`.
- **TREE:** `car.step(input)`; when `transbrake` is released the phase becomes RUNNING (even before green — the timeslip flags the red light).
- **RUNNING:** `car.step` with `transbrake` forced false. `front_m = launch_front + car.distance_m`. Every tick in TREE/RUNNING call `timeslip.record(prev_time, prev_front, time_s, front_m)`. When `timeslip.is_complete()` → FINISHED.

- [ ] **Step 1: Write failing tests** (helper: `stage(run)` creeps with throttle until STAGED):
```gdscript
func test_creeping_lights_prestage_then_stage():
    # creep: pre_stage_lit() true before stage_lit(); phase STAGED when stage_lit()
func test_rolling_through_disqualifies():  # creep without stopping
    assert_eq(run.phase, DragRun.Phase.FINISHED); assert_eq(run.disqualified_reason, "Rolled through the beams")
func test_tree_delay_is_seeded():  # same seed ⇒ same tree.start_time_s; delay within [0.6, 1.2] for seeds 1..20
func test_perfect_launch_reaction_time():  # PRO tree; release transbrake on the first tick where time_s >= green
    assert_between(run.timeslip.reaction_time_s(), 0.400, 0.500); assert_false(run.timeslip.red_light())
func test_early_release_is_red_light():  # release 0.2 s before green
    assert_true(run.timeslip.red_light())
func test_bot_run_finishes_with_full_slip():  # BotDriver after release
    assert_eq(run.phase, DragRun.Phase.FINISHED); assert_between(run.timeslip.quarter_et_s(), 12.0, 15.5)
    assert_gt(run.timeslip.quarter_mph(), 0.0); assert_gt(run.timeslip.sixty_ft_s(), 0.0)
func test_transbrake_ignored_after_launch():  # hold transbrake again 2 s after launch
    assert_gt(run.car.speed_mps, speed_before)
func test_whole_run_deterministic():  # two runs, same seed and inputs ⇒ equal quarter_et_s and quarter_mph
```
- [ ] **Step 2: Run** `... -gselect=test_drag_run.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** `drag_run.gd`.
- [ ] **Step 4: Run** the full suite — Expected: all pass.
- [ ] **Step 5: Commit** `git commit -m "Add DragRun phase machine: staging, tree, launch, finish"`.

---

### Task 8: Race scene — playable

**Files:**
- Create: `src/race/race.tscn`, `src/race/race.gd`, `src/race/track_view.gd`, `src/race/car_view.gd`, `src/race/hud.gd`, `src/race/timeslip_panel.gd`
- Test: `tests/unit/test_race_scene.gd`

**Interfaces:**
- Consumes: `DragRun`, `RunInput`, `ChristmasTree.TreeType`, `res://data/cars/vortek_stinger_gt.tres`.
- Produces: `race.gd` (`extends Node2D`): `var run: DragRun`; `var tree_type: ChristmasTree.TreeType` (default PRO); `func start_new_run(seed: int) -> void`; `func read_input() -> RunInput` (from the input map: `throttle` via `Input.get_action_strength`, shift/nos/transbrake via `is_action_pressed` / `is_action_just_pressed`); `_physics_process(delta)` calls `run.step(read_input(), 1.0 / 120.0)`. `restart` → `start_new_run(Time.get_ticks_usec())`; `toggle_tree` switches PRO/FULL and restarts.

Rendering decisions (placeholder art, palette-consistent, replaced in stage 8):
- **Scale:** 24 px per metre. Camera2D follows the car, car at ~1/3 from the left.
- **track_view.gd** (`_draw`): asphalt band, lane line, start line, pre-stage/stage beam posts, distance boards at 60 ft, 330 ft, 1/8, 1000 ft, 1/4 (labelled), finish line, fence posts every 8 m (gives the speed sensation).
- **car_view.gd** (`_draw`): ~108×36 px side-on red coupe from rectangles with a 1-px dark outline, light-blue window, two wheels that rotate a visible spoke with `wheel_speed_mps`; a 2-px rear-wheel smoke puff while `car.wheelspin`; a blue exhaust flame while `car.nos_active`.
- **hud.gd** (CanvasLayer): pre-stage/stage bulbs, tree lights from `tree.lit_lights(time_s)` plus a red bulb if `timeslip.red_light()`, tach bar 0–7000 rpm with redline from 6600, shift light, gear, mph, NOS bottle %, last shift quality text.
- **timeslip_panel.gd**: shown at FINISHED — RT, 60', 330', 1/8 ET @ MPH, 1000', 1/4 ET @ MPH, red light / DQ reason, shift log (gear, rpm, quality); "R — run again".
- After FINISHED the car keeps rolling visually and slows at 8 m/s² (parachute); this is view-only, not in the sim.

- [ ] **Step 1: Write failing smoke test** `tests/unit/test_race_scene.gd`:
```gdscript
func test_scene_runs_physics_frames():
    var scene = add_child_autofree(load("res://src/race/race.tscn").instantiate())
    await wait_physics_frames(30)
    assert_not_null(scene.run); assert_eq(scene.run.phase, DragRun.Phase.STAGING)
func test_restart_resets_run():
    # scene.start_new_run(7) twice ⇒ new DragRun instance, phase STAGING, front_m == -1.5
```
- [ ] **Step 2: Run** `... -gselect=test_race_scene.gd` — Expected: FAIL (scene missing).
- [ ] **Step 3: Implement** the scene and views per the decisions above.
- [ ] **Step 4: Run** the full suite — Expected: all pass, no script errors in output.
- [ ] **Step 5: Launch the game** `& $env:GODOT --path .` (or `godot --path .`) and complete one run with the keyboard: creep in, stage, hold Space + W, release on green, shift with E, NOS with N. Expected: timeslip panel appears with all values filled; R restarts; T switches tree.
- [ ] **Step 6: Commit** `git commit -m "Add playable race scene with HUD and timeslip"`.

---

### Task 9: Playtest and tune with the owner

**Files:**
- Modify: `data/cars/vortek_stinger_gt.tres`, constants in `src/sim/car_sim.gd` (only if feel requires)
- Create: `docs/playtest/2026-12-stage1.md`

- [ ] **Step 1:** Owner plays at least 5 runs with keyboard (and gamepad if available) and reports on: launch (bog vs spin vs hook), shift timing readability, NOS impact, sense of speed, tree timing, timeslip clarity.
- [ ] **Step 2:** Record feedback and every constant changed (old → new) in `docs/playtest/2026-12-stage1.md`.
- [ ] **Step 3:** Apply tuning; run `powershell -File tools/run_tests.ps1` — Expected: all pass (if a plausibility range fails after tuning, discuss with the owner before changing the test).
- [ ] **Step 4: Commit** `git commit -m "Stage 1 tuning from playtest"`.
