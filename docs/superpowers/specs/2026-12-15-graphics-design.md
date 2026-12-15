# Stage 14 — all the graphics (design)

Owner, 2026-12-15: "continue creating more cars, tracks, parts, UI and basically all graphics, don't add sound
for now". Everything here is picture work plus the data needed to make new cars and tracks playable. The other
calls are the designer's.

## Stages (each committed on its own)
- **14a Cars:** 31 new models (35 in all), playable and buyable. Rivals drive different bodies (look only: their
  performance stays the tuned Stinger spec, so the balance doesn't move).
- **14b Tracks:** 8 new street venues, two per region, and a surface per venue (asphalt, verge and fence colours).
- **14c Parts:** a picture for every part, in PARTS and SHOP.
- **14d UI:** title picture, garage workshop picture, one pixel skin for buttons, panels and lists, tab icons, HUD.
- **14e Drivers:** a portrait for each rival.

## Cars
Owner, same day: "at least 30 cars between modern, classic, supercars, hypercars, hot hatches, track". There are 35
in nine categories (`tools/gen_cars.gd` has the table; `CarCatalog.CATEGORIES` the order). Dear cars are rare on the
market in proportion to their price. Rivals' cars cost under $20,000, so a pink slip isn't a jackpot.

## Parts and what they fit
Owner: "certain parts only fit certain cars … at least 4/5 parts for each type". Every car has at least five choices
in every slot (142 parts):
- **Engine family:** block, cams, heads and intake fit one of Vortek V8, Kanzai straight-six, European six, exotic V12.
- **Rear axle:** traction bars, ladder bar and four-link need a live axle (classics, muscle, trucks); bushings, arms
  and the drag IRS kit need independent suspension.
- **Everything else fits every car** (fuel, ignition, turbos and blowers, nitrous, gearbox, diff, clutch, front
  suspension, wheelie bars, tyres).
- Cars saved before this get their own family's part nearest in the range (`PartCatalog.equivalent`).
- Used and junkyard parts fit one of the cars you own.

## Rules
- Pictures are fictional: no real badges, logos or brand names.
- A missing picture is never an error: each view keeps a drawn fallback.
- Car art stays 1:1 (art pixels = size), about 80–140 long.
- Checks are headless tests plus composed preview sheets.

## Not in this stage
Sound, day and dusk versions of the venues.
