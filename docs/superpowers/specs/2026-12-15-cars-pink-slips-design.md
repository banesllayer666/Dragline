# Stage 10 — parts lines and junkyard, several cars, pink slips and side bets (design)

Implements spec §12 (buying/selling cars, junkyard, classifieds) and §7.4 (street races for bets or pink
slips) for the single-player career. Owner's directive: build what is suggested, no questions; rulings below.

Split in two: **10a** parts lines + junkyard parts (owner asked for it 2026-12-15: "a junkyard of parts and a new
parts catalogue ... the difference of price would be reliability, performance or both"), **10b** cars, car market,
pink slips and bets.

## 10a — new parts catalogue and junkyard parts
- Every catalogue part can be bought new in five **lines**. The line changes price, performance and reliability:

  | id | line | price | performance | wear | fault chance |
  |---|---|---|---|---|---|
  | rusk | Rusk | x0.65 | -2 % | x1.5 | x1.5 |
  | standard | Standard | x1.0 | 0 | x1.0 | x1.0 |
  | endura | Endura | x1.35 | 0 | x0.6 | x0.5 |
  | apex | Apex | x1.5 | +2 % | x1.25 | x1.25 |
  | kessler | Kessler Pro | x2.2 | +2 % | x0.6 | x0.5 |

- **Performance** acts where the slot acts: engine slots and power adder → torque (half the figure, so a full
  Apex engine is about +7 %, not +15 %) and the fuel system's line also moves how
  much power it can feed, NOS → shot power, tyres → grip, gearbox → shift time (2 % faster),
  clutch, differential, suspension, wheelie bars → weight transfer (half the figure).
- Parts already fitted, in old saves, and stock parts are Standard. The line is kept with the part when it is
  removed, stored, sold, refitted and saved. Online races send the finished car figures, so lines count there
  with no protocol change. Junk never costs less than 1.15 × its resale value, so it can't be flipped for profit.
- **Junkyard** (career, rolled each morning, 4 offers): a random part in a random line, 50–90 % worn, 50 %
  chance of a hidden fault (found when diagnosed, like other faults), at 10–35 % of its new price.
- The sandbox can fit any line free, as it can any part.
- Seen in the shop, parts list and junkyard: the line name and what it trades (reliable, fast, both, cheap).

## Goals
- Own more than one car, switch between them, sell them.
- Buy cars: **classifieds** (running used cars) and **junkyard** (cheap wrecks with heavy wear and faults).
- More than one car model, so cars differ in weight, power, gearing and aero.
- Street call-outs at illegal venues can be for **pink slips** (winner takes the other car) or a **side bet**.

## Non-goals
Pink slips between online friends (needs the friends service), car art for the new models (drawn as the
placeholder until Gemini art is made), separate cars per contracted driver.

## Car models (data)
Three new fictional models beside the Stinger GT, all built on the Vortek V8 parts family so the whole parts
catalogue fits them (in this world everyone swaps in the Vortek small-block):

| id | name | character | mass kg | price |
|---|---|---|---|---|
| vortek_stinger_gt | Vortek Stinger GT | late-60s fastback, balanced | 1400 | 6500 |
| vortek_hauler | Vortek Hauler | 70s pickup: torque, heavy, bad aero, light rear | 1750 | 3500 |
| brennwald_kurz | Brennwald Kurz | 80s light hatch: less torque, short gears | 1060 | 5000 |
| kanzai_shiro | Kanzai Shiro | 90s coupe: revs, low drag, less low-end | 1250 | 8000 |

`CarCatalog` loads `data/cars/models/*.tres`; models are written by `tools/gen_cars.gd`.

## Owning cars
- The career keeps `cars`: the stored (not active) cars, each `{id, model, parts, tune, wear, faults, livery}`.
  The active car stays in `Session.build` / `Session.livery` as today. Save version 4 (v3 loads with no stored
  cars); sandbox saves may hold any model but have no stored list.
- **Bays:** 2 at the start (1 active + 1 stored); an extra bay costs $3000 (tool "bay"), at most 2 extra.
- **Car value** = model price × condition + sell value of non-stock parts, condition = 0.35 + 0.65 × (1 −
  mean wear) − 0.05 per fault (at least 0.1). **Sell** = 60 % of value; **buy** = value × 1.0–1.2. So buying then
  selling always loses money.
- Switching cars takes no time. The last car can't be sold.

## Car market
Rolled each morning with the used parts: 2 classifieds (wear 10–45 %, 30 % chance of one hidden fault) and 2
junkyard cars (wear 55–90 %, 1–3 hidden faults, half with one random worn upgrade). Buying needs a free bay.

## Pink slips and side bets (illegal venues, call-outs only)
- A call-out can be for: **nothing** (as now), a **side bet** ($100–$2000, not more than your money), or
  **pink slips**.
- **Odds** for a bet: even money ×1.0 against the same rank, up to ×2.0 against a much better rival, down to ×0.5
  against a much weaker one. The stake is paid when the night starts; winning pays stake × (1 + odds).
- **Pink slip:** winning the call-out takes the rival's car into your garage (needs a free bay); losing it gives
  them your active car, and your next stored car becomes active. Normal careers can only offer a pink slip
  with at least 2 cars; a Hardcore career can risk its only car, and losing it ends the career.
- A rival who lost a pink slip won't race for pinks again for 14 days (they keep racing: they bought another).
- Leaving the race early counts as losing it, as for other nights.

## Online
The set_car message carries the model id; a server accepts any model it knows. Protocol rg-0.7.

## Rulings
- Cars differ by model stats, not by parts family — cost if wrong: a Kanzai engine-swap feature later needs
  its own parts.
- Stored cars aren't worked on; only the active car is.
- AI rivals keep their own car data after losing a pink slip (simplest; cost: a lost rival car isn't seen on
  them later).
