# Repair by wear (0.18.x, branch f20-repair)

The owner, after playing: repairs should be affordable from the start, always cheaper than buying the part, priced by
the wear *and* by what the part is worth (an engine at 10 % costs more than a suspension at 10 %), and a worn car must
not be put right in one afternoon. Until now the SERVICE tab could only replace a part ($150 flat for any factory part,
0.5 h each), so a whole worn starter was new again on day 1 for about $1,950.

## What changed

- **Repair** (`src/garage/repair.gd`, static, reusable for parts off a car such as junkyard stock):
  `Repair.price(part, line, wear, model = null)`, `Repair.hours(part, wear, career = null)`, `Repair.after(wear)`,
  `Repair.restore(build)`.
- SERVICE tab: every worn part shows **Repair $x, y h** and **Replace $x, y h** side by side, plus **Repair all N
  worn parts, $x, y h** at the top. Tyres are only replaced.
- Factory parts no longer all cost the same: `Career.stock_slot_cost(model, slot)` = `stock_part_cost(model)` ×
  `Repair.SLOT_WEIGHT[slot]`. The twelve factory slots average 1.0, so a car's worth of factory parts costs what it did.
- Factory parts no longer take 0.5 h to change: `Career.fit_hours` uses `Repair.labour_hours` (the part's
  `install_hours`, or `Repair.SLOT_HOURS[slot]` for a factory part, which lists none).
- The barn find is priced by `DayEvents.barn_price(build)` (see below).
- Simulated players (`Campaign._repair`) repair parts over 50 % wear, worst first, while they have money and hours, and
  buy tyres over 55 %. Faults are still fixed with a new part.

## Formulas

Wear `w` = 0..1.

**Reference price** `new` = `Career.renew_cost(part, line, model)`, which is what Replace charges: a factory part
costs `stock_part_cost(model) × SLOT_WEIGHT[slot]`, a bought part is rebuilt for 30 % of its price (as before).

**Price** = `ceil(min(CAP × new, max(new × share(w), resale_gain)))`

- `share(w) = 0.03 + 0.17 w + 0.40 w²`. 10 %: 5 %, 50 %: 22 %, 90 %: 51 %, 100 %: 60 % of new. Convex: a little wear
  is a small job; the last half of the wear costs three times the first.
- `resale_gain` (bought parts only) = what a dealer pays more for the part once repaired:
  `line price × SELL_RATE (0.4) × (wear − wear after)`. Without it a junkyard part bought at 10 % of its price,
  repaired and sold to the dealer would make money.
- `CAP = 0.95`: a repair is always cheaper than Replace. (For bought parts at high wear the resale floor brings it
  close to the 30 % rebuild, but it stays far under buying the part: at most ≈ 36 % of its price.)

**Hours** = `labour_hours × (0.2 + 0.8 w)`, × `NO_TOOL_FACTOR` (3) without the part's tool, to the half hour (at least
0.5 h). Opening a part up takes a fifth of the job however little is wrong.

**After the repair** the part keeps 10 % of its wear (`LEFT`): 60 % → 6 %. Parts work as new below 20 % wear
(`CarAge.FRESH_WEAR`), so this is only a small mark on its value. Under 5 % wear there is nothing to repair
(`MIN_WEAR`); Repair all takes the parts over 10 % (`ALL_FROM`), so the ones just repaired stay out of it.

**Faults** are not cured by a repair: they still need a new part (or the junkyard patch).

**Time** goes through `Session.can_work(hours, money, spanning = true)` and `Career.use_hours_spanning`, the existing
carry-over: a job that is longer than what is left of today uses today's hours and carries the rest into the next
mornings, with the car in pieces (it can't race) until it is done. A job can only be *started* with hours left today,
so one long repair ends the day: a whole worn car takes days.

## Numbers

Slot weights (× $150 on a cheap car; 1.5 % of the car's price on a dear one): block 2.4, heads 1.5, gearbox 1.4, cams
1.0, tyres 1.0, clutch 0.9, differential 0.9, fuel 0.7, intake 0.6, ignition 0.5, front and rear suspension 0.55.

Slot hours (factory parts, with tools): block 8, heads 5, gearbox 5, cams 4, clutch 3, differential 3, rear suspension
2.5, front suspension 2, fuel 2, intake 1.5, ignition 1, tyres 0.5.

Vortek Stinger GT, standard line (from `test_repair.gd` test_report):

| Part | Replace | 10 % worn | 50 % worn | 90 % worn |
|---|---|---|---|---|
| Factory short block | $360, 8 h | $19, 2 h | $78, 5 h | $183, 7.5 h |
| Factory heads | $225, 5 h | $12, 1.5 h | $49, 3 h | $115, 4.5 h |
| Factory gearbox | $210, 5 h | $11, 1.5 h | $46, 3 h | $107, 4.5 h |
| Factory cams | $150, 4 h | $8, 1 h | $33, 2.5 h | $77, 3.5 h |
| Factory front suspension | $85, 2 h | $5, 0.5 h | $19, 1 h | $44, 2 h |
| Factory ignition | $75, 1 h | $4, 0.5 h | $17, 0.5 h | $39, 1 h |
| Forged 5.4 block ($4,200) | $1,260, 14 h | $152, 4 h | $756, 8.5 h | $1,197, 13 h |
| T61 turbo ($3,800) | $1,140, 12 h | $137, 3.5 h | $684, 7 h | $1,083, 11 h |
| Drag shocks ($700) | $210, 3 h | $26, 1 h | $126, 2 h | $200, 3 h |

Starters (career starts with $4,000; a day has 10 workshop hours): repairing every worn part costs the Kanzai Mame
(62 % worn) $643 and 27.5 h, the Brennwald Stark (66 %) $695 and 28.5 h: three days of work, about a sixth of the
starting money. Replacing the same parts would cost about $1,950. One part at a time, day 1 ends after a few of them.

## The economy

The rule is that repairing and selling must not make money that the market doesn't already allow.

- **Cars from the market** (classified and junkyard, inspected, at the asking price), repaired as far as it pays and sold
  to the dealer: always a loss (best of 80 offers: −$400). The dealer buys at 60 % of a car's worth and sells at
  100–120 %, which no repair can bridge.
- **Barn finds** used to be 65 % of the car's worth. Cheap repairs would have made them pay (up to 10 % of a car's price
  for 30 h). `DayEvents.barn_price` is now the higher of 65 % of its worth and what it sells for once repaired minus
  the repairs (+$1): still far under the market, never a money machine.
- **Parts**: the resale floor keeps a repaired junkyard part from selling to the dealer for more than it cost.
- **Your own car**: a repaired starter sells for more than the repairs cost (the Stark: +$613 for 20 h of the repairs
  that pay), because a car's worth counts every slot alike while factory parts are cheap. That is less than the same
  hours of customer work pay (~$40 an hour in the first region), and you only have one starter.
  `Career.car_value` was left alone (another branch works on car value): if it starts weighting slots or wins, this
  test (`test_repairing_then_selling_your_car_pays_less_than_working`) is the one to watch.

## Tests

`tests/unit/test_repair.gd`: engine > suspension at 10/50/90 %; price and hours rise with wear for every part; repair
< replace for every part, line and wear (factory parts ≤ 60 %); tyres not repaired, faults stay, a little wear stays;
a worn starter needs more than two days and less than a fifth of the starting money; one repair at a time runs out of
hours on day 1; no tool is slower; a factory block takes 8 h to change; repair-then-sell of a starter pays less than
working; market cars and barn finds can't be flipped; junk parts repaired pay less than working; the SERVICE tab shows
both prices and Repair all.
