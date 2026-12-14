# Stage 6 — Career & Economy Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A career mode with days and hours, money in (customer jobs, races, selling) and out (parts, tools, bills, loans, entries), Normal/Hardcore difficulty, next to the existing free sandbox garage.

**Architecture:** A pure `Career` model (money, ledger, day/hours, bills, loans, inventory, tools, difficulty, job and market offers) owned by `Session.career` (null = sandbox). Garage actions ask the career first (`Session.can_work(hours, money)` / `Session.charge`), so the sandbox keeps working unchanged. A title scene picks the mode. Customer jobs reuse the stage-5 diagnosis on a second `CarBuild`.

**Tech Stack:** Godot 4.8, GDScript, GUT 9.6.1.

**Spec:** `docs/superpowers/specs/2026-12-14-career-economy-design.md`.

## Global Constraints

- All tests headless; suite green at each commit (347 at start). Sandbox behaviour unchanged (all existing tests pass untouched).
- Numbers (from the spec): 10 h/day; bills every 7th day: rent 350 + utilities 60 + loan payment; loan step 500, limit 8000 Normal / 4000 Hardcore, interest 2 %/week, payment max(50, 10 % of balance) (or the rest); start $4000, day 1 Monday; tools lift 2500, welder 1500, engine_hoist 1000, dyno 5000; used offers 4/day at 45–65 % price, 30–70 % wear, 25 % hidden fault; sell 40 % × (1 − wear/100), stock parts $20; jobs 3/day, pay 80–250, due in 2 days, max 2 accepted; entries: test 40, heads-up 50 (win 250), bracket 150 (1500/700/300/300), street 300 buy-in (pot 8 × 300: 60/25/15 %).
- Career save `user://career.json` (Session save version 3 adds `career`); sandbox save unchanged path.
- Every random roll uses a seeded RNG stored in the career (`rng_state`) so a day replays identically from a save.
- Commits as banesllayer666, ending `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus
- Money and hours never go negative through a refused action; every spend is in the ledger. → Tasks 1, 2.
- Normal never ends; Hardcore ends exactly when bills can't be covered. → Task 1.
- Parts are never duplicated or lost moving between car and inventory (fit, remove, sell, job replacement). → Task 4.
- A race event started in a career always ends the night once, paid by the human's real result, even if abandoned. → Task 7.
- Old saves (v1/v2 sandbox) still load; a corrupt career save doesn't crash the title. → Tasks 2, 3.

---

### Task 1: Career model
**Files:** Create `src/career/career.gd`; Test `tests/unit/test_career.gd`
**Produces:** `class_name Career extends RefCounted`; consts above; `difficulty` ("normal"|"hardcore"), `money: int`, `day: int` (1-based), `hours_left: float`, `loan: int`, `over := false`, `ledger: Array[Dictionary]` `{day, text, amount}`, `tools: Array[String]`, `inventory: Array[Dictionary]` `{part, wear, fault}`, `rng: RandomNumberGenerator`; `static func create(difficulty, seed) -> Career`; `weekday() -> String`; `days_to_bills() -> int`; `bills_due() -> int`; `can_afford(amount) -> bool`; `spend(amount, text) -> bool` (refuses if money < amount); `earn(amount, text)`; `use_hours(h) -> bool`; `borrow(amount) -> String` ("" ok / reason), `repay(amount) -> String`; `end_day() -> void` (advances day, resets hours; on day % 7 == 0 pays bills: interest then payment, then normal buyout / hardcore over); `has_tool(t)`; `loan_limit()`; `to_dict()` / `static from_dict(d) -> Career` (null if bad).
- [ ] Tests: create defaults; spend/earn/ledger; refusing spend; hours; weekday names; bills on day 7 (exact numbers with and without loan); interest & payment; borrow limit and steps; repay; normal buyout when broke (never over); hardcore over when can't cover; hardcore survives when loan room covers; dict roundtrip; bad dict → null.

### Task 2: Session career mode and save v3
**Files:** Modify `src/core/session.gd`; Test `tests/unit/test_session_career.gd`
**Produces:** `Session.career: Career` (null = sandbox); `CAREER_SAVE := "user://career.json"`; `start_career(difficulty, seed := -1)` (stock build, career save path, saves); `load_career() -> bool`; `career_exists() -> bool`; `enter_sandbox()` (career null, sandbox path, load build); `can_work(hours, money := 0) -> String` ("" or reason: "Not enough hours left today" / "Not enough money"); `charge(money, hours)` now spends career money/hours in a career (sandbox: tallies as before); save version 3 writes `career` when present.
- [ ] Tests: start/save/load career roundtrip; sandbox untouched; charge spends in career; can_work reasons; v2 save loads in sandbox; corrupt career file → load_career false (no crash).

### Task 3: Title screen
**Files:** Create `src/menu/title.gd`, `src/menu/title.tscn`; Modify `project.godot` (main scene); Test `tests/unit/test_title.gd`
**Produces:** buttons Continue (disabled without a live career; "Career over" text when over), New career Normal / Hardcore, Sandbox garage, Quit; API `continue_career()`, `new_career(difficulty)`, `sandbox()`; `scene_changer` seam → garage. Garage shows a header line in a career: "Day 3 Wed  $4,120  7.5 h left".
- [ ] Tests: buttons states; new career → garage + Session.career set; sandbox → career null; continue loads; over career can't continue; header text.

### Task 4: Owning and fitting parts
**Files:** Modify `src/garage/garage.gd`, `src/career/career.gd`; Test `tests/unit/test_career_parts.gd`
**Produces:** in a career, `install_part_id(id)` fits only an owned inventory part (else "You don't own one - buy it in the SHOP"), needs its tool ("Needs a lift"), spends install hours; the old part goes to inventory with its wear and its slot's fault; the fitted item's wear/fault go onto the build. `remove_slot` (optional slots) → inventory, half hours. Sandbox unchanged.
- [ ] Tests: refuse unowned; refuse without tool; fit moves item and spends hours; old part to inventory with wear + fault; used part's fault arrives hidden on the car; no duplicates after fit/fit back; sandbox install still free.

### Task 5: SHOP tab
**Files:** Modify `src/garage/garage.gd`, `src/career/career.gd`; Test `tests/unit/test_shop.gd`
**Produces:** tab `"shop"` (career only; sandbox shows "Career only"); `buy_new(id) -> String`; `buy_used(index) -> String`; `buy_tool(id) -> String`; `sell(index) -> String`; `Career.roll_used_offers()` (4/day, at day start); `Career.sell_value(item)`; dyno tab / dyno pull need the dyno tool in a career.
- [ ] Tests: buy new → inventory, money down; refuse when broke; used offers ranges and determinism; buy used → item with wear/fault; tools; sell values (new, worn, stock scrap); dyno needs tool in career only.

### Task 6: Customer jobs
**Files:** Create `src/career/job.gd`; Modify `src/career/career.gd`, `src/garage/garage.gd`; Test `tests/unit/test_jobs.gd`
**Produces:** `Job` dict `{id, customer, complaint, fault, pay, due_day, build (CarBuild in memory; saved as faults+wear), accepted}`; `Career.roll_jobs()` (3/day), `accept_job(i)`, `job_test(i, kind) -> Array[String]` (hours only), `job_replace(i, slot) -> String` (hours + $ part), `deliver(i) -> String` (paid pay + right part refunded if fixed, else nothing), expiry at end_day; complaints by fault category/effect; tab `"jobs"`.
- [ ] Tests: offers; accept limit 2; test reveals on customer car only; replace right part fixes; deliver pays pay+part; wrong part costs and doesn't fix; unfixed delivery pays 0; expiry; save/load keeps accepted jobs.

### Task 7: Race nights in a career
**Files:** Modify `src/garage/garage.gd`, `src/race/race.gd`, `src/race/race_event.gd`, `src/career/career.gd`; Test `tests/unit/test_career_races.gd`
**Produces:** in a career starting a race charges its entry (refused if broke) and marks `Career.night` = {"kind", "paid": false}; `Career.finish_night(event, human_index)` pays by result once and calls `end_day()`; garage on open: if a career night is pending → finish it (event done or abandoned); test-and-tune night $40; `Career.payout(kind, place, field_size) -> int`; RACE tab shows entry fees; *Rest* button on CAREER tab ends the day.
- [ ] Tests: entry charged / refused; bracket champion paid 1500 once; abandoned event pays 0 but ends the day; street pot split; heads-up win 250; test night 40; finishing night twice is a no-op.

### Task 8: CAREER tab
**Files:** Modify `src/garage/garage.gd`; Test `tests/unit/test_career_tab.gd`
**Produces:** tab `"career"`: `career_lines()` (day, money, hours, bills countdown and amount, loan, last 8 ledger entries), `rest()`, `borrow(amount)`, `repay(amount)`; career-over state shows "Career over" and disables actions.
- [ ] Tests: lines content; rest advances the day and rolls new offers/weather; borrow/repay via tab; over state.

### Task 9: Career balance simulation
**Files:** Create `tests/unit/test_career_balance.gd`, `docs/playtest/2026-12-stage6.md`
- [ ] Headless "jobs-only" bot for 8 weeks on Normal (accepts jobs, runs the matching test then replaces the right slot — a competent mechanic — delivers): money after 8 weeks > start and every bill paid without buyout. A careless bot (random part) still never ends on Normal. Bracket win ≥ 4 days of job income; full race build cost ≥ 6 weeks of job income. Record the table.
