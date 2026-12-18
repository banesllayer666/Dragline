# The land next door: car stand and parts shop (design, 18/12/2026)

The owner asked: "player can also be able to buy land next to his garage to build a stand to sell their cars to other players
or AI, and a parts shop that he can buy from junkyard and repair or remove from car, repair or not, and put up for sale".

Code: `src/career/land.gd` (rules, `Career.land`), `src/garage/land_page.gd` (screens), tests `tests/unit/test_land.gd` and
`tests/unit/test_land_economy.gd`, pictures `tools/preview.ps1 land <folder> [pt]`.

## Where it is

The garage picture's window looks out on the lot: a thing "Next door" (career only) with a sign drawn over the window, "FOR SALE"
before it is bought, then what is open ("STAND", "SHOP", "CARS + PARTS"; "SOLD" while nothing is built). It opens the window
"Next door" with three pages: Your land, Car stand, Parts shop. The office computer has a card for it too. The first visit shows a hint.

## The land

| What | Price | Upkeep a week | Takes |
|---|---|---|---|
| Land | $6,000 | $25 | at once |
| Car stand | $3,000 | $60 | opens 3 days later |
| Parts shop | $2,500 | $45 | opens 2 days later |

* Bought once, built once each; nothing is built without the land; not on Road Week.
* Upkeep is paid with the Sunday bills (`Career._pay_bills`, line "Upkeep of your land") and counted in `bills_due()`.
* All $11,500 is a mid-game goal: region 1 pays $350 a street win, $1,500 a bracket, and bills are about $410 a week; a dyno is
  $5,000 and a third bay $3,000. The stand pays back after a few car sales: a car sold at its worth brings about 1.7× what the
  dealer pays (60 %).
* New Game+ leaves the land behind, like the stored cars.

## Car stand

* 3 places. Only stored cars (`Career.cars`) go on it, never the one you drive, so a car entered tonight, at stake against a
  friend or away on Road Week can't be listed. Not a car in pieces, not a car without papers ("hot", Undermarket).
* A listed car leaves the garage (it frees a bay; taking it back needs a free bay). A car is always in exactly one list.
* Asking price: starts at what the car is worth (`Career.car_value`, so wins add to it once that lands); ±5 % buttons; $50 to
  $2,000,000.
* Buyers come in the morning (`Land.morning`, from `Career._start_day`), with their own dice (`own_dice("land")`) so the
  career's random days stay as they were.

Chance a day that a buyer comes for a car:

```
p = 0.22 × demand × condition × people × price_factor(asking / worth, top 1.25), at most 0.9
price_factor(r, top) = clamp((top - r) / (top - 1), 0, 2)      1 at its worth, 0 at 125 %, up to 2 when cheap
demand    = clamp(sqrt(6000 / model price), 0.45, 1)          cheap cars have more buyers than supercars
condition = 0.6 + 0.4 × (1 - mean wear of its parts)
people    = (1.3 on Saturday and Sunday) × (1 + reputation / 200)
```

* When a buyer comes and the asking price is over 95 % of its worth, 45 % of them haggle: they offer 85-98 % of its worth (never
  more than asking - $50). The morning news says so ("A buyer offers $X for your <car> at the stand") and the stand page shows it; take it or say no. It is gone the next
  morning. Otherwise the buyer pays the asking price.
* Asking 125 % or more: nobody pays, but now and then (a quarter as often as a buyer would come) somebody offers 78-90 %.
* No haggling while you are away on Road Week (buyers just pay or go).
* Measured (test): a cheap car at its worth finds a buyer in about 4 days, at 90 % in 3, at 120 % in 24.
* Sold: money in ("Sold at your stand: <car>", group "Your car stand" in Statistics), "Sold lately" on the land page.
* Losing the car you drive with no other car at home brings the first car on the stand back rather than ending a hardcore career.

## Parts shop

* 8 shelves. Parts come from storage (`Career.inventory`): bought new, used or at the junkyard, from a tow, or taken off your car.
  Factory parts (price 0) can't be listed: nobody pays for them.
* What buyers pay: new price in its line × 0.65 × (1 - wear), × 0.4 with a fault (they look). Every part sells by itself:

```
p = 0.18 × people × price_factor(asking / that, top 1.15), at most 0.9
```

* The top of 1.15 keeps a new part from ever selling for more than a supplier's sale day costs (0.65 × 1.15 = 0.75): checked for
  every part and line in the test.
* **Rebuild** on the shop's bench (storage parts): wear down to 5 %, every fault found and fixed.
  Cost: new price in its line × (0.4 × wear + 0.05), at least $10; hours: fitting hours × 1.5 × wear, at least 0.5 h, today's hours.
  `TODO(repair)`: switch to the shared repair price (`Repair.price`) once that branch is merged, then re-run test_land_economy.
* **Take off your car**: any upgrade on the car you drive (not the frame, which is welded in). It goes to storage with its wear,
  line and faults. Where the car can't be without a part, a new factory part goes in and is paid (`Career.stock_part_cost`).
  Hours as fitting (half for a part that may be left off); long work runs into tomorrow and leaves the car in pieces.

## Not a money printer (test_land_economy, 25 days of market offers)

| Loop | Result |
|---|---|
| Junk bought, rebuilt, sold at what buyers pay | +$145 a part, 8 % of the money in, 5.8 h, 5.6 days on the shelf, about $25 an hour |
| The same at 110 % | +$334 a part, 19 %, 16.6 days on the shelf, about $58 an hour |
| Junk as found, straight on a shelf | -24 % |
| Used parts as found / rebuilt | -46 % / -24 % |
| New parts | never sell above what they cost on a sale day |
| Market cars straight onto the stand | -11 % (they cost 100-120 % of their worth) |
| Market cars with their worn factory parts renewed, at their worth | -3 % |
| The same at 110 % | +7 % (about $580 a car), 2.2 h of work and about 11 days on the stand (haggling ignored: real takings are lower) |

The stand's real gain is cars you already have (won on pink slips, worn out, replaced) at their worth instead of the dealer's 60 %;
the shop's is parts you no longer need at 65 % instead of 40 %, and junk rebuilt for a wage like customer work.

## Saves

`Career.land` (`{}` = not yours). `Land.clean` keeps only known cars and parts, prices within $50-$2,000,000, offers within the
price, unique listing ids (a repeated id is dropped, so nothing is ever there twice), at most 3 cars and 8 parts, nothing on a
building that isn't there, `next` above every id in use. Old saves load with no land.

## Selling to other players (designed, not built)

What exists: pink slips and bets between friends go through the friends server room (`Session.begin_friend_stake` /
`settle_friend_stake`): the car is locked and saved before the race, the server says who won, the winner's game adds the car.
The browser version also has the players service (`server/players`), which keeps each player's career save but trusts the game for
its contents.

A friend market needs, at the least:

1. **Escrow, so a car can't be sold twice.** A car listed for friends leaves the save first (like a stake: locked, then saved), and
   only one place holds it: the players service, which keeps listings `{id, seller, car, price}` and does the sale atomically
   (`POST /redline/api/stand` to list, `GET` to look, `POST .../buy` takes the buyer's money claim and hands over the car once,
   `POST .../back` returns an unsold car, payouts claimed by the seller's game on its next load). An AI sale must skip a car held
   there (a listing state "with friends").
2. **The buyer's side**: a free bay and the money checked and set aside before the request (refunded when void), the car added
   with `Career.clean_car`, saved at once.
3. **Desktop players** have no players service, only rooms on the friends server: there it could only work while both are
   online (offer, accept, hand over, like a stake), or not at all.
4. Protocol messages, server tests, screens (a "Friends" list on the stand page) and limits (prices, how many listings).

The saves are the player's own files, so a cheat could always make money; the escrow only makes sure an honest game never
duplicates or loses a car. That is several days of work across the game, the friends server and the players service, so this
version has the AI buyers only. `Land._sold_car` is the single way a car leaves the stand sold, ready for a second kind of buyer.
