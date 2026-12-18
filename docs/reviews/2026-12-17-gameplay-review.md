# Gameplay review of 0.18 (EGM), 2026-12-17

By reading the code; win chances by `Campaign._chance`, wear is an estimate. What is done about it comes in the preview 0.19, for the owner to judge.

Income a night when you win, after the entry, before wear:

| Source | Region 1 | Region 3 | Region 5 | Limit |
|---|---|---|---|---|
| Bracket | 1,350 | 2,700 | 4,725 | every dry night |
| Main event, per night | 1,600 | 3,200 | 5,600 | once a week |
| Street 8-wide | 1,140 | 2,280 | 3,990 | heat 30 |
| Dial-in | 900 | 1,800 | 3,150 | none |
| Ladder or first win | 870 | 1,740 | 3,045 | about 8 per region |
| Street again | 350 | 710 | 1,230 | heat 20 |
| Friendly | 150 | 250 | 400 | none |
| Road Week, 1st in Open, per day | | 1,150 | 2,960 | every 28 days |
| Grudge night | 2,000 at most | 2,000 | 2,000 | Thursdays |
| A day of jobs, beside racing | 500 | 900 | 1,500 | 10 h |

1. **The nightly bracket beats everything.** Purse x max(0.4, 1 - 0.2 x brackets won in the last 7 days), shown on the card. Not the main event.
2. **Bets and pink slips are priced on the wrong scale**: 1.0 of odds per second, but a tenth decides. p = 0.5 + 0.5 tanh(gap / 0.15), odds = clamp(0.9 (1 - p) / p, 0.1, 3.0), `PINK_MIN_ODDS` 0.46. Judge the car by the better of its tune and its best notebook pass.
3. **Losing hardly costs anything.** `POT_SHARE` 0.30 (Hardcore 0.45), bracket entry 300. Nobody pays more than they have.
4. **An $8,000 loan on day 1 is the best opening.** Credit $1,500 + $100 x reputation up to today's limits, 5% a week, above the limit the bank takes 30% of prizes.
5. **Parts nobody should buy**: brands do nothing in body, exhaust, cooling, driveshaft, wheels and electronics; cooling has almost no job; race fuel is dearer and weaker than E85; titanium exhaust, centrifugal, race computer and carbon wheelie bars are beaten by a cheaper neighbour; the dyno isn't worth $5,000.
6. **No reason to change cars.** Class nights: two nights a week the bracket is for a kind or class, at full purse.
7. **A new player drowns**: 22 slots, 525 choices, 7 kinds of race, 36 glossary pages at once. Show things step by step.
8. **The first win doesn't always pay best**: a friendly against somebody you haven't beaten pays $100 instead of $800.
9. **Some rewards don't grow with the region** (bets, grudge sums, challenges), and reputation is full after four wins.
10. Hardcore should ask twice before a pink slip with the last car. 11. A ruined factory engine costs too little time. 12. Most morning events have one right answer.

Not to be touched: body twist, tyre temperature, inspection, breakdowns, the rivals' times, grudge bargaining, Road Week's packing and driving, "nobody is sent home naked".
