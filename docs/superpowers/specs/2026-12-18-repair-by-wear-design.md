# Repair by wear (0.20; economy fixes after the EGM review, branch g20-econ)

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

`w` = wear / 100 (the code keeps wear in percent, 0..100).

**Reference price** `new` = `Career.renew_cost(part, line, model)`, which is what Replace charges: a factory part
costs `stock_part_cost(model) × SLOT_WEIGHT[slot]`, a bought part is rebuilt for 30 % of its price (as before).

**Price** = `ceil(new × share(w))`, for factory and bought parts alike.

- `share(w) = 0.03 + 0.17 w + 0.40 w²`. 10 %: 5 %, 50 %: 22 %, 90 %: 51 %, 100 %: 60 % of new. Convex: a little wear
  is a small job; the last half of the wear costs three times the first.
- A bought part's "new" is its 30 % rebuild, so its repair is at most 18 % of its price (a forged block at 90 %: $639
  and 13 h against Replace $1,260 and 14 h). Until the EGM review a resale floor (what a dealer pays more for the part
  repaired) made it a straight line close to Replace; that guard now sits in the junk prices (`Career.part_floor`).
- `CAP = 0.95` is only a safety net: `share` never passes 0.6.

**Hours** = `labour_hours × (0.2 + 0.8 w)`, to the half hour (at least 0.5 h); without the part's tool × `NO_TOOL_FACTOR`
(3), like fitting but without its 10 h minimum (a small job on a part that stays put doesn't take a day).
Opening it up takes a fifth of the job however little is wrong.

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
| Forged 5.4 block ($4,200) | $1,260, 14 h | $65, 4 h | $271, 8.5 h | $639, 13 h |
| T61 turbo ($3,800) | $1,140, 12 h | $59, 3.5 h | $246, 7 h | $578, 11 h |
| Drag shocks ($700) | $210, 3 h | $11, 1 h | $46, 2 h | $107, 3 h |

Starters (career starts with $4,000; a day has 10 workshop hours): repairing every worn part costs the Kanzai Mame
(62 % worn) $643 and 27.5 h, the Brennwald Stark (66 %) $695 and 28.5 h: three days of work, about a sixth of the
starting money. Replacing the same parts would cost about $1,950. One part at a time, day 1 ends after a few of them.

## The economy

The rule is that repairing and selling must not make money that the market doesn't already allow: a car or part done up
and sold, wherever, pays at most about what customer work pays for the same hours (`Career.HOUR_PAY`, $40 an hour,
region 1).

**A car's worth (`Career.car_value`)** was, until the EGM review, its model's price × (35 % + 65 % of what is left of its
parts). Every slot counted alike, so a worn-out slot took 5.4 % of the price off while its repair cost 0.3-0.9 %: a
repair added 6-8 times its cost, and the car stand (which pays the worth, not the dealer's 60 %) turned that into
$170-350 an hour on $20k-40k cars. Now (`Career.plain_value`):

```
worth = price × mileage factor + what the upgrades fetch new (each less its own repair, never below 0)
        - what putting it right costs: every worn part repaired (tyres by their wear), every known fault and missing
          part a new part, the shell welded, at the workshop's prices + HOUR_PAY for each hour (with the tools)
        never under 25 % of price × mileage (WRECK_SHARE; known faults can take it to 10 %)
      + its wins (CarWins: up to 15 % of that, so a famous wreck is still a wreck; a win with a handicap counts as
        an even race at most, and a car won from a friend brings its wins but not its fame)
```

So a repair adds about what it costs with its hours, on a $2k car as on a $165k one, and the dealer, the stand and the
market all agree. Worn cars are worth more than they were, cheap ones a little (a 60 %-worn Kanzai Mame was 61 % of its
price, now 72 %), dear ones much more (a 60 %-worn Corvara Zenit 61 %, now 94 %), since their repairs are small next to
their price. Inspection now takes off what the faults it finds take off the worth (it was 8 % each).

**Parts**: with the curve, a junkyard part repaired is worth nearly a repaired one, so junk and used parts cost at least
what they would fetch done up (at a parts shop 10 % over what buyers pay, or at the dealer), less the work at
HOUR_PAY (`Career.part_floor`). Junk now averages about 35 % of its new price (it was 10-35 %); a used part costs more
only when it is little worn and quick to work on.

**Where a car can be sold**: the dealer 60 % of its worth, the stand 82 % (`Land.STAND_RATE`, up to about 90 % asking
10 % over, `Land.best_price`). `Repair.restore` judges repairs against that best price, and `DayEvents.barn_price` is the
higher of 65 % of the worth and `best price after repairs − repairs − hours × HOUR_PAY`.

Measured by `tests/unit/test_land_economy.gd` (every catalogue car, $1,900 to $165,000, plus the market as it rolls),
before → after the fix, each car done up as far as it pays and sold at the stand at 100 % / 110 % of what buyers pay:

| Loop | Before | After |
|---|---|---|
| Junkyard car, done up | $226 / $286 an hour, the Zenit +$52k | −$114 / −$46 an hour |
| Classified car, done up | $179 / $314 an hour | −$216 / −$100 an hour |
| Car bought and put straight on the stand (110 %) | +$15k on a Zenit | always a loss (−10 %) |
| The market as it comes | $54 / $92 an hour | −$80 / −$48 an hour |
| Barn find, done up | $283 / $346 an hour | −$35 / +$31 an hour |
| Your starter, repaired first | $45 / $52 an hour | $15 / $19 an hour |
| Hot car with papers | $1,317 / $1,626 an hour (+60 %) | −20 % / −12 % |
| A famous car (18 hard wins) sold | +35 % of what it cost | +2.9 % at best |

`tests/unit/test_repair.gd` also checks that no single repair, on any model, adds more at the stand than its price
and its hours at $40.

## Tests

`tests/unit/test_repair.gd`: engine > suspension at 10/50/90 %; price and hours rise with wear for every part; repair
< replace for every part, line and wear (factory parts ≤ 60 %); tyres not repaired, faults stay, a little wear stays;
a worn starter needs more than two days and less than a fifth of the starting money; one repair at a time runs out of
hours on day 1; no tool is slower; a factory block takes 8 h to change; repair-then-sell of a starter at the stand pays
less than working; no single repair on any model pays better than working; market cars and barn finds can't be
flipped; junk parts repaired pay less than working; bought parts follow the curve; a car in pieces isn't sold; the
SERVICE tab shows both prices and Repair all. The money loops themselves (stand, shop, papers, fame) are simulated in
`tests/unit/test_land_economy.gd`.
