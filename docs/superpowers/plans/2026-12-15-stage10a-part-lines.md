# Stage 10a — part lines and junkyard parts: plan

> Executed inline (native) per the owner's standing choice; TDD, full suite per task, opus review at the end.

**Goal:** new parts come in five lines that trade price, performance and reliability; a daily junkyard sells
worn parts of random lines.

**Spec:** docs/superpowers/specs/2026-12-15-cars-pink-slips-design.md, section 10a (table values are binding).

## Global constraints
- Unknown or missing line → `standard` everywhere (old saves, old clients).
- Standard = today's behaviour exactly; all existing tests stay green unchanged.
- Career buys cost money and (fitting) hours as today; the sandbox is free.

## Task 1 — PartLine + CarBuild lines + spec effect
- `src/garage/part_line.gd`: `class_name PartLine`, `LINES: Dictionary` (id → name, price, perf, wear, fault,
  blurb), `ORDER: PackedStringArray`, `static func get_line(id) -> Dictionary`, `static func valid(id) -> bool`,
  `static func price(part: Part, id: String) -> int` (rounded to $5, 0 stays 0).
- `CarBuild.lines: Dictionary` (slot → id, standard omitted), `line_of(slot) -> String`,
  `install(part: Part, line := "standard")`: same part in another line counts as a new part (wear/faults reset).
- `effects()`/`to_spec()`: performance per slot as in the spec.
- Tests: price rounding; unknown line is standard; Apex engine torque +1 % per engine slot; tyres grip +2 %;
  gearbox shift time −2 %; NOS power +2 %; standard build spec identical to before; line change resets wear.

## Task 2 — reliability
- `FaultModel` multiplies wear per run by the line's wear factor and fault chance by its fault factor.
- Tests: Endura wears 0.6× and Rusk 1.5× of Standard on the same log; fault_chance factors.

## Task 3 — keep the line
- Session save/load (`lines`), career inventory items (`line`, cleaned), used offers, removal to storage, selling
  (price × line), online build dict validation.
- Tests: save round-trip; damaged line value → standard; removed part keeps its line in storage and refits with it.

## Task 4 — junkyard and shop UI
- `Career.junk_offers` rolled each morning with used parts: 4 items `{part, line, wear 50–90, fault?, price}`,
  price 10–35 % of new in that line, 50 % fault; saved and cleaned like used offers; `buy_junk(i)`.
- Garage: a LINE picker for new parts (shop and sandbox parts list) showing what the line trades and the price;
  JUNKYARD list in the SHOP tab.
- Tests: offers within ranges; price < new price; bought junk lands in storage with line, wear and fault;
  line picker changes the shop price and what gets fitted.

## Review focus
1. Old save (no lines) loads and plays as before.
2. A junkyard part with a hidden fault: fault found by the same diagnosis as other faults.
3. Selling a junk part for more than it cost (must be impossible).
4. Online friend with an old client or unknown line id.
5. Refitting the same part in a different line.
