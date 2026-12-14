# The world: regions, venues, rankings, heat — stage 7a design

*2026-12-14. Implements spec §11 and the region/ranking parts of §12 of `2026-12-14-redline-garage-design.md` for the driver path. The mechanic path (contracts, loyalty, pit calls, 3 runs per night) and dial-in brackets follow in stage 7b. The owner asked to proceed autonomously: all calls here are the designer's.*

## Regions and venues
Five regions, unlocked in order. Each has one legal strip (prepped, quarter mile) and two illegal street spots (not prepped, some 1/8 mile), its own weather profile and its own 8 drivers.

| # | Region | Feel | Weather | Legal strip | Street spots |
|---|---|---|---|---|---|
| 1 | Harlan County | small US town | mild, 0–200 m | Harlan Dragway (1/4) | Mill Road (1/8), Truck-stop lot (1/8) |
| 2 | Sundown Basin | desert | hot 24–42 °C, dry, 900 m | Sundown Speedway (1/4) | Dry Lake (1/4), Route 9 Overpass (1/8) |
| 3 | Minato Bay | Japanese-style port | humid 60–95 %, 12–30 °C, sea level | Bayside Drag Park (1/4) | Wangan Stretch (1/4), Container Yard (1/8) |
| 4 | Alpenfeld | European airfield / mountain pass | cold 2–20 °C, 1,400 m | Alpenfeld Airfield (1/4) | Pass Road (1/8), Old Runway (1/4) |
| 5 | Grand Finals | invitation only | mild | Finals Raceway (1/4) | — |

- Region 1's drivers are the 8 drivers that exist today. Regions 2–4 get 8 new drivers each, stronger region by region; the finals field is the top drivers of every region.
- **Distances:** a venue races 1/8 (201.168 m) or 1/4 mile; the timeslip, results, AI and the track's finish line follow the venue. 1/8-mile timeslips stop at the 1/8 lines.
- **Travel:** moving to an unlocked region costs $300 × its number and uses the day (career). Sandbox: pick any venue freely.

## Rankings
- Each region has a **ladder** of its 8 drivers (strongest on top) and you, who start at the bottom (#9).
- **Call-out** (legal strip, heads-up, entry and purse as today): race the driver one or two places above you; win → you take their place and they drop one.
- **Region bracket** (legal strip): you + the region's 7 strongest; winning it moves you up 2 places.
- Street wins pay cash but don't move you on the ladder.
- **#1 in a region unlocks the next.** #1 in Alpenfeld unlocks the Grand Finals: a bracket of you + the #1 driver of each region + the strongest remaining. Winning it makes you **Number 1** — the career is won (the title shows it; you can keep playing).

## Heat and raids (street spots)
- Each street spot has **heat 0–100**: +20 per heads-up night there, +30 per 8-wide; −5 a day everywhere.
- When you arrive for a street night: **raid chance = heat / 200**. A raid ends the night before any race (entry already paid). You choose: **pay the fine** ($400 × region number), or **run**: 60 % you get away (no fine), 40 % caught → fine doubled and the car **impounded for 2 days** (no racing; garage work still possible).
- Legal strips never get raided. Heat shows on the RACE tab.

## Not in this stage
Contracted AI drivers, pit decisions, 3 runs per night, dial-in brackets/breakouts, betting, pink slips (later stages).
