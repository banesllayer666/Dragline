# Stage 2 — Garage & Tuning Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A garage where the player installs parts and tunes the car in depth, sees the effect on a dyno and in a per-run data log, then races the resulting car — a parts-and-tuning sandbox (no money or hours yet).

**Architecture:** A `CarBuild` (car model + installed `Part`s + `Tune`) produces an effective `CarSpec` through one pure, deterministic function `to_spec()`; the stage-1 `CarSim` races that spec unchanged except for a few new hooks (boost, clutch bite, weight transfer, per-gear NOS, wheelies). Parts are `.tres` resources loaded by a `PartCatalog`. A `Session` autoload carries the build and last run between the garage and race scenes and saves the build as versioned JSON.

**Tech Stack:** Godot 4.8, GDScript, GUT 9.6 (headless), PowerShell runner `tools/run_tests.ps1 [-Select file.gd] [-Test name]`.

**Spec:** `docs/superpowers/specs/2026-12-14-redline-garage-design.md` (§8 Garage and tuning, §7.3 data log, §7.2 wheelie, §5 visual style). Stage-1 code on `main` is the base.

## Global Constraints

- All tests headless (GUT via `tools/run_tests.ps1`); no step may require opening a window.
- Simulation stays deterministic: `to_spec()`, `Dyno`, `DataLog` use no RNG and no wall-clock.
- **Stock invariant:** the stock build's `to_spec()` must reproduce `data/cars/vortek_stinger_gt.tres` exactly, so stage-1 pins (bot 13.125 s @ 105.6 mph, 60 ft 2.11 s, RT 0.660–0.710) keep passing unchanged.
- Fictional names only for every part and brand.
- Base resolution 480×270, nearest filtering, pixel snapping on (already set).
- Content (parts, car models) is `.tres` under `data/`; no runtime modding.
- Not in this stage (later stages; do not build): money/prices enforced, install hours/tools enforced, part wear & faults, weather, track prep, used parts, multiple car models in the UI. Part fields for price, install hours, required tool, quality exist but are display-only.

## Review Focus

1. **Tune left invalid by a part change** — removing the turbo must drop boost to 0; swapping a 5-speed for a 4-speed must reset gear ratios; a lower-limit cam must pull the rev limiter, shift light and launch rpm down. → Task 3 `test_clamp_after_part_change`.
2. **Non-descending gear ratios** — a player setting 3rd numerically below 4th must not produce a gearbox where upshifts raise rpm. → Task 3 `test_gear_ratios_forced_descending`.
3. **Corrupt or old save file** — loading garbage, a missing file, an unknown part id or a future version must give the stock build, never a crash. → Task 7 `test_load_rejects_bad_files`.
4. **Incompatible part** — installing a part from another engine family or the wrong slot must be refused with a readable reason and leave the build unchanged. → Task 2 `test_install_refuses_incompatible`.
5. **Extreme builds** — max boost + triple NOS + slicks + wheelie bars must still run a finite, stable pass (no NaN, no accel blow-up). → Task 4 `test_every_part_and_extreme_build_runs_clean`.

---

## File Structure

```
src/sim/car_spec.gd           (modify) new fields: clutch_lock_rpm_s, weight_transfer_mult, nos_hp_by_gear,
                                       boost_psi, spool_rpm, afr, wheelie_bars; engine_torque_at(), boost_at(), nos_hp_for_gear()
src/sim/car_sim.gd            (modify) use the new spec fields; wheelie state
src/sim/data_log.gd           (create) DataLog: 20 Hz samples of a run
src/sim/drag_run.gd           (modify) owns a DataLog
src/garage/part.gd            (create) Part resource
src/garage/car_model.gd       (create) CarModel resource (base spec, engine family, stock parts)
src/garage/tune.gd            (create) Tune resource
src/garage/part_catalog.gd    (create) PartCatalog: loads data/parts/**
src/garage/car_build.gd       (create) CarBuild: install/remove, clamped tune, to_spec()
src/garage/dyno.gd            (create) Dyno: power/torque sweep of a spec
src/garage/garage.tscn/.gd    (create) garage screen (tabs: CAR, PARTS, TUNE, DYNO, LOG, RACE)
src/garage/graph_view.gd      (create) small line-graph Control used by DYNO and LOG
src/core/session.gd           (create) autoload: build, last run, save/load JSON
data/cars/models/vortek_stinger_gt.tres   (create) CarModel using the stage-1 CarSpec as base
data/parts/<slot>/<id>.tres   (create) the catalogue (Task 4 table)
src/race/race.gd              (modify) races Session.build; G returns to garage; stores the run in Session
project.godot                 (modify) autoload Session; input action `garage`; main scene → garage
tests/unit/test_*.gd          GUT tests per task
```

---

### Task 1: Sim hooks for tuning (boost, clutch bite, weight transfer, per-gear NOS, wheelies)

**Files:** Modify `src/sim/car_spec.gd`, `src/sim/car_sim.gd`, `tests/helpers/bot_driver.gd`. Test `tests/unit/test_sim_hooks.gd`.

**Interfaces — Produces** (new `CarSpec` exports, defaults keep stage-1 behaviour):
`clutch_lock_rpm_s: float = 3500.0`, `weight_transfer_mult: float = 1.0`, `nos_hp_by_gear: PackedFloat32Array = []` (empty → `nos_hp` in every gear), `boost_psi: float = 0.0`, `spool_rpm: float = 0.0`, `afr: float = 12.8` (display/log only), `wheelie_bars: bool = false`.
`func boost_at(rpm: float) -> float` = `boost_psi * clampf((rpm - spool_rpm + 1000.0) / 1000.0, 0.0, 1.0)` (spool_rpm 0 = supercharger, full boost at any rpm).
`func engine_torque_at(rpm: float) -> float` = `torque_at(rpm) * (1.0 + boost_at(rpm) / 14.7 * 0.7)`.
`func nos_hp_for_gear(g: int) -> float` = `nos_hp_by_gear[g-1]` if `g-1 < size` else `nos_hp` (when array empty).
`CarSim`: uses `spec.engine_torque_at`, `spec.clutch_lock_rpm_s` (replaces the constant), `spec.nos_hp_for_gear(gear)` (NOS active only when that value > 0), `spec.weight_transfer_mult` on the transfer term; new state `var wheelie: bool`.
Wheelie rule (inside `_integrate_traction`): `raw_rear = weight*rear_frac + m*accel*cg/wheelbase*weight_transfer_mult`; `wheelie = raw_rear > weight and not spec.wheelie_bars`; when `wheelie`, traction is multiplied by `WHEELIE_TRACTION_FACTOR = 0.75` (driver pedals it); rear load still clamped to `weight`. Constant `CLUTCH_LOCK_RPM_S` is deleted.
`BotDriver.input_for` holds NOS whenever `nos_from_gear > 0 and gear >= nos_from_gear` (unchanged) — per-gear amounts come from the spec.

- [ ] **Step 1: Write failing tests** (`test_sim_hooks.gd`, load the stage-1 spec):
```gdscript
func test_defaults_keep_stage1_numbers():  # BotDriver.run_quarter on the unmodified spec
    assert_almost_eq(r.et, 13.125, 0.05); assert_almost_eq(r.mph, 105.6, 0.5)
func test_boost_spools_in():  # boost_psi 10, spool_rpm 4000
    assert_eq(spec.boost_at(2500.0), 0.0); assert_almost_eq(spec.boost_at(3500.0), 5.0, 1e-6); assert_almost_eq(spec.boost_at(5000.0), 10.0, 1e-6)
    assert_almost_eq(spec.engine_torque_at(5000.0), spec.torque_at(5000.0) * (1.0 + 10.0 / 14.7 * 0.7), 1e-3)
func test_boost_makes_it_faster():  # boost 8, spool 3500 → trap mph > stock + 5
func test_harder_clutch_bites_harder():  # clutch_lock_rpm_s 6000 vs 3500, grip 1.36 → spins for longer (count wheelspin ticks)
func test_weight_transfer_mult_adds_grip():  # grip 1.36: weight_transfer_mult 1.3 → 60 ft quicker than 1.0
func test_nos_per_gear():  # nos_hp_by_gear [0, 0, 100, 150, 150]; holding NOS in 2nd → nos_active false; in 3rd → true
    assert_eq(spec.nos_hp_for_gear(4), 150.0)
func test_wheelie_without_bars_and_not_with():  # grip 2.0, cg_height 0.9, boost 15: one run spec.wheelie_bars=false, one true
    assert_true(saw_wheelie_no_bars); assert_false(saw_wheelie_bars); assert_lt(et_bars, et_no_bars)
```
- [ ] **Step 2: Run** `tools/run_tests.ps1 -Select test_sim_hooks.gd` — Expected: FAIL (fields/methods missing).
- [ ] **Step 3: Implement** the fields, methods and `CarSim` changes above.
- [ ] **Step 4: Run** the full suite — Expected: all pass (stage-1 pins untouched).
- [ ] **Step 5: Commit** `Add sim hooks: boost, clutch bite, weight transfer, per-gear NOS, wheelies`.

---

### Task 2: Parts, car model, catalogue and build (install / remove / compatibility)

**Files:** Create `src/garage/part.gd`, `car_model.gd`, `tune.gd`, `part_catalog.gd`, `car_build.gd`, `data/cars/models/vortek_stinger_gt.tres`, the **stock** parts (Task 4 table rows marked *stock*). Test `tests/unit/test_car_build.gd`.

**Interfaces — Produces:**
- `class_name Part extends Resource`: `@export var id: String`, `display_name: String`, `slot: String` (one of `Part.SLOTS`), `engine_families: PackedStringArray` (empty = fits all), `effects: Dictionary`, `price: int`, `install_hours: float`, `required_tool: String` ("" | "lift" | "welder" | "engine_hoist"), `quality: int` (1–3), `weight_kg: float` (display; mass changes go through `effects.mass_kg`).
  `const SLOTS: PackedStringArray = ["short_block","cams","heads","intake","fuel_system","ignition","power_adder","nos","gearbox","differential","clutch","suspension_front","suspension_rear","wheelie_bars","tyres"]`.
  `const EFFECT_KEYS: PackedStringArray = ["torque_mult","rpm_shift","rev_limiter_max","mass_kg","drag_area_m2","fuel_support_hp","boost_max_psi","spool_rpm","nos_stages","nos_max_jet_hp","nos_capacity_s","gear_ratios","shift_time_s","final_drive_default","final_drive_min","final_drive_max","efficiency_add","clutch_lock_rpm_s","weight_transfer_add","wheelie_bars","tyre_grip","tyre_radius_m","tyre_opt_psi"]`.
  `func invalid_effect_keys() -> PackedStringArray`.
- `class_name CarModel extends Resource`: `id`, `display_name`, `engine_family: String`, `base_spec: CarSpec`, `stock_parts: Dictionary` (slot → part id; slots `power_adder`, `wheelie_bars` absent = empty).
- `class_name Tune extends Resource`: `afr := 12.8`, `ignition_adv_deg := 0.0`, `boost_psi := 0.0`, `nos_jets_hp: PackedFloat32Array`, `nos_stage_from_gear: PackedInt32Array`, `gear_ratios: PackedFloat32Array` (empty = gearbox default), `final_drive := 0.0` (0 = diff default), `launch_rpm := 5500.0`, `rev_limiter_rpm := 7000.0`, `shift_light_rpm := 6600.0`, `tyre_pressure_psi := 0.0` (0 = tyre optimum), `ballast_kg := 0.0`, `front_shock := 5`, `rear_shock := 5` (0–10). `func copy() -> Tune`.
- `class_name PartCatalog extends RefCounted`: `static func all() -> Array[Part]` (scans `res://data/parts` recursively, accepts `*.tres` and `*.tres.remap` — load the path without `.remap`; cached), `static func get_part(id: String) -> Part` (null if unknown), `static func for_slot(slot: String, engine_family: String) -> Array[Part]` (sorted by `price`).
- `class_name CarBuild extends RefCounted`: `var model: CarModel`, `var parts: Dictionary` (slot → Part), `var tune: Tune`;
  `static func stock(model: CarModel) -> CarBuild`; `func install(part: Part) -> String` ("" on success, else a reason: `"Doesn't fit the <family> engine"` / `"Unknown slot <slot>"`); `func remove(slot: String) -> String` (refuses slots that can't be empty: everything except `power_adder`, `nos`, `wheelie_bars` → `"<slot> can't be left empty"`); `func to_spec() -> CarSpec`; `func clamped_tune() -> Tune` (Task 3; until then return `tune.copy()`).
  `to_spec()` part effects (Task 3 adds tune): start from `model.base_spec.duplicate(true)`; product of `torque_mult`; sum of `rpm_shift` (shift every torque-curve x); sum `mass_kg`, `drag_area_m2`, `efficiency_add`, `weight_transfer_add`; `rev_limiter_max` = min over parts (caps the limiter); last-writer by slot for the rest (`gear_ratios`, `shift_time_s`, `clutch_lock_rpm_s`, tyre keys, power adder keys, NOS keys, final-drive keys, `wheelie_bars`).
  Stock model: base spec = `data/cars/vortek_stinger_gt.tres`, engine family `vortek_v8`.

- [ ] **Step 1: Write failing tests:**
```gdscript
func test_stock_build_reproduces_base_spec():  # every exported CarSpec property equal (loop over get_property_list, PROPERTY_USAGE_STORAGE)
func test_catalog_loads_and_effect_keys_valid():  # PartCatalog.all() non-empty; every part.invalid_effect_keys().is_empty(); ids unique; slot in SLOTS
func test_install_and_remove_turbo():  # Task 2 needs one non-stock part: data/parts/power_adder/t61_turbo.tres
    assert_eq(build.install(PartCatalog.get_part("t61_turbo")), ""); assert_eq(build.parts["power_adder"].id, "t61_turbo")
    assert_eq(build.remove("power_adder"), ""); assert_false(build.parts.has("power_adder"))
func test_install_refuses_incompatible():  # data/parts/intake/kanzai_i6_manifold.tres (engine_families ["kanzai_i6"])
    assert_eq(build.install(p), "Doesn't fit the vortek_v8 engine"); assert_eq(build.parts["intake"].id, "stock_intake")
func test_cannot_remove_required_slot():
    assert_eq(build.remove("gearbox"), "gearbox can't be left empty")
```
- [ ] **Step 2: Run** `-Select test_car_build.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** the classes, the model `.tres`, all *stock* parts plus `t61_turbo` and `kanzai_i6_manifold` from the Task 4 table.
- [ ] **Step 4: Run** full suite — Expected: all pass.
- [ ] **Step 5: Commit** `Add parts, car model, catalogue and CarBuild`.

---

### Task 3: Tune — applying and clamping

**Files:** Modify `src/garage/car_build.gd`. Test `tests/unit/test_tune.gd`.

**Interfaces — Produces:** `CarBuild.clamped_tune() -> Tune` and the tune half of `to_spec()`. `to_spec()` always uses `clamped_tune()`; the stored `tune` is never mutated by `to_spec`. `func apply_clamp() -> void` replaces `tune` with `clamped_tune()` and is called at the end of `install()`/`remove()`.

Clamping rules (limits come from installed parts):
| field | range |
|---|---|
| `afr` | 10.5 – 15.0 |
| `ignition_adv_deg` | −6 – +6 |
| `boost_psi` | 0 – `boost_max_psi` (0 without power adder) |
| `nos_jets_hp` | size = `nos_stages` (0 without kit; missing entries 0); each 0 – `nos_max_jet_hp` |
| `nos_stage_from_gear` | size = `nos_stages`; each 1 – gear count; default `[1, 2, 3][i]` |
| `gear_ratios` | size = gearbox gear count (empty or wrong size → gearbox default); each 0.5 – 4.5; forced strictly descending: `r[i] = min(r[i], r[i-1] - 0.05)` |
| `final_drive` | `final_drive_min` – `final_drive_max` (0 → `final_drive_default`) |
| `rev_limiter_rpm` | 4000 – `rev_limiter_max` |
| `shift_light_rpm` | 3000 – `rev_limiter_rpm` |
| `launch_rpm` | `idle_rpm + 500` – `rev_limiter_rpm` |
| `tyre_pressure_psi` | 0 → `tyre_opt_psi`; else 8 – 40 |
| `ballast_kg` | 0 – 150 |
| `front_shock`, `rear_shock` | 0 – 10 |

Applying (`to_spec`, after part effects):
- torque factor `= afr_f * ign_f * fuel_f`; `afr_f = (1 - 0.04*(afr-12.5)²) / (1 - 0.04*0.09)`; `ign_f = 1 + 0.006*adv - 0.0006*adv²`; `fuel_f = min(1, fuel_support_hp / peak_hp)` where `peak_hp` is the max over the curve of `engine_torque_at(rpm)*rpm/7120.9` with the tuned boost (stock `fuel_support_hp` 380 ≥ stock peak, so stock is unaffected).
- `spec.afr = afr`; `boost_psi`, `spool_rpm` from tune/part; `rev_limiter_rpm`, `shift_light_rpm`, `launch_rpm`, `gear_ratios`, `final_drive` from tune.
- tyres: `tyre_grip = part grip * (1 - 0.0025*(p - opt)²)`; `tyre_radius_m = part radius * (1 + 0.002*(p - opt))`.
- ballast (rear): `rear_weight_fraction = (m*f + ballast)/(m + ballast)`; `mass_kg += ballast`.
- `weight_transfer_mult = (1 + weight_transfer_add) * (0.9 + 0.01*(front_shock + rear_shock))` (=1.0 for stock 5/5).
- NOS: `nos_hp_by_gear[g-1] = Σ jets[i] where stage_from_gear[i] <= g`; `nos_hp` = last element; `nos_capacity_s` from kit.

- [ ] **Step 1: Write failing tests:**
```gdscript
func test_stock_tune_is_neutral():  # stock build to_spec equals base spec (same check as Task 2) AND afr_f/ign_f == 1
func test_afr_best_power_at_12_5():  # torque_at(5000) with afr 12.5 > with 12.8 > with 14.5
func test_clamp_after_part_change():
    # tune.boost_psi = 12 with t61 installed → kept; remove power_adder → build.tune.boost_psi == 0
    # install race_cam (rev_limiter_max 7800) then stock cam: limiter 7600 → 7000, shift light & launch pulled ≤ 7000
    # install drag_4spd then stock_5spd: tune.gear_ratios.size() == 5
func test_gear_ratios_forced_descending():  # tune [3.0, 2.0, 2.2, 1.0, 0.7] → strictly descending, r[2] <= 1.95
func test_tyre_pressure_off_optimum_loses_grip():  # pressure 30 vs 0 (opt 18): grip lower, radius larger
func test_ballast_moves_weight_rear():  # 100 kg → mass 1500, rear fraction (1400*0.48+100)/1500
func test_nos_stages_per_gear():  # nos_dual kit, jets [100, 125], from [1, 3] → nos_hp_by_gear == [100,100,225,225,225]
func test_fuel_system_caps_power():  # t76 at 22 psi on stock fuel: peak dyno hp (engine_torque_at*rpm/7120.9 max) <= 380.5
```
- [ ] **Step 2: Run** `-Select test_tune.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** clamping and application.
- [ ] **Step 4: Run** full suite — Expected: all pass.
- [ ] **Step 5: Commit** `Apply and clamp tune in CarBuild`.

---

### Task 4: The parts catalogue

**Files:** Create every remaining row below as `data/parts/<slot>/<id>.tres`. Test `tests/unit/test_catalog_content.gd`.

All parts `engine_families = ["vortek_v8"]` unless noted. Effects not listed are absent. Prices/hours/tools are display-only this stage.

| slot | id | display_name | effects | price | hours | tool | q |
|---|---|---|---|---|---|---|---|
| short_block | stock_short_block *stock* | Vortek 5.0 block | rev_limiter_max 7200 | 0 | 0 | | 1 |
| short_block | forged_54 | Forged 5.4 stroker | torque_mult 1.06, mass_kg 5, rev_limiter_max 7600 | 4200 | 14 | engine_hoist | 2 |
| short_block | stroker_58 | Brute 5.8 stroker | torque_mult 1.14, rpm_shift -200, mass_kg 8, rev_limiter_max 7000 | 6900 | 16 | engine_hoist | 3 |
| cams | stock_cams *stock* | Stock cams | rev_limiter_max 7000 | 0 | 0 | | 1 |
| cams | street_cam | Street grind | torque_mult 1.03, rpm_shift 300, rev_limiter_max 7300 | 450 | 5 | | 2 |
| cams | race_cam | Race grind | torque_mult 1.06, rpm_shift 700, rev_limiter_max 7800 | 900 | 6 | | 3 |
| heads | stock_heads *stock* | Stock heads | — | 0 | 0 | | 1 |
| heads | ported_heads | Ported heads | torque_mult 1.05, rpm_shift 200 | 1500 | 8 | | 2 |
| heads | race_heads | Alloy race heads | torque_mult 1.09, rpm_shift 400, mass_kg -6 | 3200 | 9 | | 3 |
| intake | stock_intake *stock* | Stock intake | — | 0 | 0 | | 1 |
| intake | long_runner | Long-runner intake | torque_mult 1.03, rpm_shift -100 | 600 | 3 | | 2 |
| intake | single_plane | Single-plane intake | torque_mult 1.05, rpm_shift 400 | 850 | 3 | | 3 |
| intake | kanzai_i6_manifold | Kanzai I6 manifold (`engine_families ["kanzai_i6"]`) | torque_mult 1.04 | 700 | 3 | | 2 |
| fuel_system | stock_fuel *stock* | Stock fuel | fuel_support_hp 380 | 0 | 0 | | 1 |
| fuel_system | high_flow_fuel | High-flow pump & injectors | fuel_support_hp 550 | 800 | 4 | lift | 2 |
| fuel_system | race_fuel | Race fuel system | fuel_support_hp 900 | 2100 | 6 | lift | 3 |
| ignition | stock_ignition *stock* | Stock ignition | — | 0 | 0 | | 1 |
| ignition | perf_ignition | Performance ignition | torque_mult 1.02 | 350 | 2 | | 2 |
| power_adder | t61_turbo | Spoolfast T61 turbo | boost_max_psi 12, spool_rpm 3800, mass_kg 20 | 3800 | 12 | lift | 2 |
| power_adder | t76_turbo | Spoolfast T76 turbo | boost_max_psi 22, spool_rpm 4600, mass_kg 26 | 5600 | 14 | lift | 3 |
| power_adder | roots_blower | Brennwald roots blower | boost_max_psi 8, spool_rpm 0, mass_kg 30, drag_area_m2 0.03 | 4500 | 10 | engine_hoist | 2 |
| nos | nos_single *stock* | Single-stage nitrous | nos_stages 1, nos_max_jet_hp 100, nos_capacity_s 10 | 700 | 3 | | 1 |
| nos | nos_dual | Dual-stage nitrous | nos_stages 2, nos_max_jet_hp 125, nos_capacity_s 12 | 1400 | 4 | | 2 |
| nos | nos_triple | Triple-stage nitrous | nos_stages 3, nos_max_jet_hp 150, nos_capacity_s 15 | 2600 | 5 | | 3 |
| gearbox | stock_5spd *stock* | Stock 5-speed | gear_ratios [3.35,1.99,1.33,1.0,0.68], shift_time_s 0.25 | 0 | 0 | | 1 |
| gearbox | close_ratio_5 | Close-ratio 5-speed | gear_ratios [2.95,1.94,1.34,1.0,0.80], shift_time_s 0.18, mass_kg -3 | 2400 | 8 | lift | 2 |
| gearbox | drag_4spd | Dog-box 4-speed | gear_ratios [2.60,1.75,1.29,1.0], shift_time_s 0.12, mass_kg -8 | 5200 | 9 | lift | 3 |
| differential | stock_diff *stock* | Stock diff | final_drive_default 3.73, final_drive_min 3.27, final_drive_max 4.10 | 0 | 0 | | 1 |
| differential | spool_diff | Spool rear end | final_drive_default 3.73, final_drive_min 3.27, final_drive_max 4.56, efficiency_add 0.01 | 1600 | 6 | lift | 3 |
| clutch | stock_clutch *stock* | Stock clutch | clutch_lock_rpm_s 3500 | 0 | 0 | | 1 |
| clutch | twin_disc | Twin-disc clutch | clutch_lock_rpm_s 5500 | 1100 | 5 | lift | 2 |
| suspension_front | stock_front *stock* | Stock front | — | 0 | 0 | | 1 |
| suspension_front | drag_struts | Drag front struts | weight_transfer_add 0.10 | 900 | 4 | | 2 |
| suspension_rear | stock_rear *stock* | Stock rear | — | 0 | 0 | | 1 |
| suspension_rear | drag_shocks | Drag rear shocks | weight_transfer_add 0.15 | 700 | 3 | | 2 |
| suspension_rear | ladder_bar | Ladder-bar rear | weight_transfer_add 0.25, mass_kg 10 | 2200 | 10 | welder | 3 |
| wheelie_bars | wheelie_bars | Wheelie bars | wheelie_bars true, mass_kg 6 | 500 | 3 | welder | 2 |
| tyres | street_radial *stock* | Street radials | tyre_grip 1.45, tyre_radius_m 0.32, tyre_opt_psi 18 | 0 | 0 | | 1 |
| tyres | drag_radial | Drag radials | tyre_grip 1.70, tyre_radius_m 0.325, tyre_opt_psi 20 | 900 | 1 | | 2 |
| tyres | et_slick | ET slicks | tyre_grip 2.0, tyre_radius_m 0.34, tyre_opt_psi 12 | 1300 | 1 | | 3 |

Stock model `stock_parts`: every *stock* row. Stock tune: defaults of `Tune` with `nos_jets_hp [75]`, `nos_stage_from_gear [1]`.

- [ ] **Step 1: Write failing tests:**
```gdscript
func test_catalog_complete():  # 40 parts; every SLOTS entry has ≥1 part; ids match file names
func test_each_upgrade_alone_is_not_slower_than_stock():
    # for each non-stock vortek part except gearbox/clutch/tyres-pressure-sensitive ones: install on stock, BotDriver.run_quarter
    # assert et <= stock_et + 0.05 (gearboxes/clutch/wheelie bars/suspension may trade; listed separately with assert finite)
func test_every_part_and_extreme_build_runs_clean():
    # each part alone: finite et & mph, no NaN in car state
    # extreme: stroker_58, race_cam, race_heads, single_plane, race_fuel, t76 @22 psi, nos_triple jets [150,150,150] from [1,2,3],
    #          drag_4spd, spool_diff, twin_disc, ladder_bar, drag_struts, wheelie_bars, et_slick
    # → run finishes (< 30 s), every tick accel in [-60, 60], et < 11.5
func test_part_descriptions_display_fields():  # every part has display_name, price >= 0, quality in 1..3
```
- [ ] **Step 2: Run** `-Select test_catalog_content.gd` — Expected: FAIL (missing parts).
- [ ] **Step 3: Author** the `.tres` files.
- [ ] **Step 4: Run** full suite — Expected: all pass. If an upgrade is slower than stock, adjust *its* numbers (not the test) and note it in the commit message.
- [ ] **Step 5: Commit** `Add the parts catalogue`.

---

### Task 5: Dyno

**Files:** Create `src/garage/dyno.gd`. Test `tests/unit/test_dyno.gd`.

**Interfaces — Produces:** `class_name Dyno extends RefCounted`; `const STEP_RPM := 100.0`; `static func run(spec: CarSpec, with_nos := false) -> Dictionary` → `{"rpm": PackedFloat32Array, "torque_nm": PackedFloat32Array, "power_hp": PackedFloat32Array, "boost_psi": PackedFloat32Array, "peak_hp": float, "peak_hp_rpm": float, "peak_torque_nm": float, "peak_torque_rpm": float}` sweeping `idle_rpm` → `rev_limiter_rpm` in `STEP_RPM` steps; engine (flywheel) numbers: `torque = engine_torque_at(rpm)` plus, when `with_nos` and rpm ≥ `nos_min_rpm`, `max(nos_hp_by_gear or nos_hp) * 7120.9 / rpm`; `hp = torque * rpm / 7120.9`.

- [ ] **Step 1: Write failing tests:**
```gdscript
func test_stock_dyno():  # peak_torque_nm == 410 @ 4000; peak_hp ≈ 410*4000/7120.9 vs 360*6000/7120.9 → peak at 6800-ish: assert_between(peak_hp, 300, 320)
func test_turbo_adds_power_above_spool():  # t61 @ 12 psi: power at 3000 rpm within 1% of stock; at 6000 > stock*1.4
func test_nos_on_dyno():  # with_nos: power at 5000 rpm = stock + 75 (±0.5)
func test_sweep_bounds():  # first rpm == idle, last <= limiter, arrays equal length
```
- [ ] **Step 2: Run** `-Select test_dyno.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** `dyno.gd`.
- [ ] **Step 4: Run** full suite — Expected: pass.
- [ ] **Step 5: Commit** `Add dyno`.

---

### Task 6: Data log

**Files:** Create `src/sim/data_log.gd`; modify `src/sim/drag_run.gd`. Test `tests/unit/test_data_log.gd`.

**Interfaces — Produces:** `class_name DataLog extends RefCounted`; `const SAMPLE_HZ := 20.0`; arrays `t_s`, `rpm`, `speed_mph`, `boost_psi`, `afr`, `distance_m: PackedFloat32Array`; `gear: PackedInt32Array`; `wheelspin`, `nos`, `wheelie: Array[bool]`; `func record(t_since_launch: float, car: CarSim) -> void` (appends when `t_since_launch >= size() / SAMPLE_HZ`); `func size() -> int`; `func to_dict() -> Dictionary` / `static func from_dict(d: Dictionary) -> DataLog` (for Session saving of the last run). `DragRun.data_log: DataLog` recorded every RUNNING tick with `time_s - launch_time`; shift points come from `car.shift_log`.

- [ ] **Step 1: Write failing tests:**
```gdscript
func test_log_covers_the_run():  # full bot run (helper like stage-1 _full_run): size within ET*20 ± 3; t_s strictly increasing
func test_log_matches_car():  # rpm[k] equals car.engine_rpm at the tick it was taken (record via a spy run that copies car state)
func test_log_flags_nos_and_boost():  # spec with boost 8/spool 3500 + NOS from 3rd: some boost_psi > 7; nos true only when gear >= 3
func test_log_round_trips_dict():  # from_dict(to_dict()) equal arrays
```
- [ ] **Step 2: Run** `-Select test_data_log.gd` — Expected: FAIL.
- [ ] **Step 3: Implement**.
- [ ] **Step 4: Run** full suite — Expected: pass.
- [ ] **Step 5: Commit** `Add per-run data log`.

---

### Task 7: Session autoload and saving the build

**Files:** Create `src/core/session.gd`; modify `project.godot` (`[autoload] Session="*res://src/core/session.gd"`). Test `tests/unit/test_session.gd`.

**Interfaces — Produces:** autoload `Session` (`extends Node`): `const SAVE_VERSION := 1`, `const DEFAULT_SAVE := "user://build.json"`, `const MODEL_PATH := "res://data/cars/models/vortek_stinger_gt.tres"`; `var build: CarBuild` (stock on `_ready`), `var last_log: DataLog`, `var last_slip_lines: Array[String]`; `func reset_to_stock()`; `func save_build(path := DEFAULT_SAVE) -> Error`; `func load_build(path := DEFAULT_SAVE) -> bool` (true = loaded; false = file missing/invalid → stock build, no error dialog); `func build_to_dict() -> Dictionary` / `func build_from_dict(d: Dictionary) -> bool`.
JSON: `{"version": 1, "model": "vortek_stinger_gt", "parts": {slot: id}, "tune": {field: value}}`; arrays as JSON arrays. Unknown part id, wrong slot, incompatible part, unknown model, version ≠ 1, non-dict → reject whole file (stock). Loaded tune passes through `apply_clamp()`.

- [ ] **Step 1: Write failing tests** (use `user://test_build_*.json` paths, delete in `after_each`):
```gdscript
func test_round_trip():  # install t61 + drag_radial, tune boost 10, gear ratios custom → save → reset_to_stock → load → equal dicts and equal to_spec torque_at(6000)
func test_load_rejects_bad_files():
    # missing file → false, stock; "garbage{" → false; {"version": 99} → false; unknown part id → false; kanzai part in intake → false
    # after each: Session.build.parts["intake"].id == "stock_intake"
func test_loaded_tune_is_clamped():  # file with boost 50 and t61 → loads, boost == 12
```
- [ ] **Step 2: Run** `-Select test_session.gd` — Expected: FAIL.
- [ ] **Step 3: Implement**.
- [ ] **Step 4: Run** full suite — Expected: pass.
- [ ] **Step 5: Commit** `Add Session autoload with versioned build saves`.

---

### Task 8: Garage screen and race integration

**Files:** Create `src/garage/garage.tscn`, `src/garage/garage.gd`, `src/garage/graph_view.gd`; modify `src/race/race.gd`, `project.godot` (main scene `res://src/garage/garage.tscn`; action `garage`: G key, gamepad Y button 3). Test `tests/unit/test_garage_scene.gd`.

**Interfaces — Produces:**
- `garage.gd` (`extends Control`, built in code, 480×270): `var tab: String`; `func select_tab(name: String)` with tabs `["car","parts","tune","dyno","log"]` plus `func start_race()`; `func install_part_id(id: String) -> String` (wraps `Session.build.install`, saves, refreshes); `func remove_slot(slot: String) -> String`; `func set_tune(field: String, value) -> void` (sets, `apply_clamp()`, saves, refreshes); `func summary_lines() -> Array[String]` (CAR tab text: model name, peak hp @ rpm, peak torque, weight kg, rear %, tyre, power adder, NOS total, gearbox); `func dyno_result() -> Dictionary` (last `Dyno.run(Session.build.to_spec())`).
- Layout: left column of tab buttons (CAR, PARTS, TUNE, DYNO, LOG, RACE); right panel per tab. PARTS: `OptionButton` of slots + `ItemList` of `PartCatalog.for_slot(slot, family)` showing name, price, quality stars; Install / Remove buttons; reason label for refusals. TUNE: one `SpinBox` per tune field with the clamping table's min/max/step (step 0.1 for afr, 1 for degrees, 0.5 psi, 0.01 ratios, 100 rpm, 0.5 psi pressure, 5 kg, 1 shock). DYNO: `GraphView` with power (orange) and torque (blue) vs rpm + peak labels; "with NOS" checkbox. LOG: `GraphView` of `Session.last_log` rpm and speed vs time, shift markers, NOS/spin bands; "No run yet" when null. RACE: `get_tree().change_scene_to_file("res://src/race/race.tscn")`.
- `graph_view.gd` (`class_name GraphView extends Control`): `func set_series(series: Array[Dictionary])` where each `{"x": PackedFloat32Array, "y": PackedFloat32Array, "color": Color, "label": String}`; `func series_count() -> int`; draws axes, lines (scaled per series max), labels.
- `race.gd`: spec from `Session.build.to_spec()`; on FINISHED stores `Session.last_log = run.data_log` and `Session.last_slip_lines = timeslip_panel.lines()`; action `garage` → `change_scene_to_file("res://src/garage/garage.tscn")`. Timeslip footer becomes `"R - again  T - tree  G - garage"`.

- [ ] **Step 1: Write failing tests:**
```gdscript
func test_garage_opens_on_car_tab():  # instantiate garage.tscn; tab == "car"; summary_lines()[0] == "Vortek Stinger GT"
func test_install_from_garage_changes_summary_and_saves():  # install_part_id("t61_turbo"), set_tune("boost_psi", 10.0): peak hp in summary_lines rises; Session.load_build() round-trips
func test_refused_install_shows_reason():  # install_part_id("kanzai_i6_manifold") == "Doesn't fit the vortek_v8 engine"
func test_tune_spinbox_respects_clamp():  # set_tune("boost_psi", 40.0) with t61 → Session.build.tune.boost_psi == 12
func test_dyno_and_log_tabs():  # select_tab("dyno") → graph series_count() == 2; select_tab("log") with no run → shows "No run yet"; after Session.last_log = a bot-run log → series_count() >= 2
func test_race_uses_session_build():  # install et_slick, instantiate race.tscn → scene.run.car.spec.tyre_grip == 2.0 (pressure at optimum)
func test_garage_action_returns_from_race():  # in race scene press "garage" → after 2 frames the current scene file is garage.tscn
```
Tests save to a temp path: `Session.save_path` override (`var save_path := DEFAULT_SAVE`, tests set `user://test_garage.json` and delete it).
- [ ] **Step 2: Run** `-Select test_garage_scene.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** the garage, graph and race changes.
- [ ] **Step 4: Run** full suite — Expected: all pass (stage-1 race-scene tests still pass with the stock Session build).
- [ ] **Step 5: Commit** `Add garage screen and race integration`.

---

### Task 9: Balance pass and pins

**Files:** Modify part `.tres` numbers only if needed; create `tests/unit/test_balance.gd`; append to `docs/playtest/2026-12-stage1.md` → new `docs/playtest/2026-12-stage2.md`.

- [ ] **Step 1: Write the balance tests** (they encode the design intent, measured with `BotDriver`):
```gdscript
func test_stock_unchanged():  # 13.125 ± 0.05
func test_bolt_on_street_build():  # street_cam, ported_heads, long_runner, perf_ignition, drag_radial → et in [12.3, 12.9]
func test_turbo_street_build():  # + t61 @ 12 psi + high_flow_fuel + drag_shocks → et in [11.3, 12.2]
func test_full_race_build():  # Task 4 extreme build → et in [9.5, 11.0], no NaN
func test_slicks_need_pressure():  # et_slick at 12 psi quicker than at 30 psi
func test_gearing_matters():  # final drive 4.10 vs 3.27 on stock: 60 ft differ by > 0.05
```
- [ ] **Step 2: Run** `-Select test_balance.gd`; where a range fails, tune part numbers (not ranges) until it passes; record every change (old → new, why) and the resulting ET table in `docs/playtest/2026-12-stage2.md`.
- [ ] **Step 3: Run** full suite — Expected: all pass.
- [ ] **Step 4: Commit** `Stage 2 balance pass`.
