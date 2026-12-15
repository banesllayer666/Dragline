# Stage 14 — all the graphics (design)

Owner, 2026-12-15: "continue creating more cars, tracks, parts, UI and basically all graphics, don't add sound
for now". Everything here is picture work plus the data needed to make new cars and tracks playable. The other
calls are the designer's.

## Stages (each committed on its own)
- **14a Cars:** 8 new models (12 in all), playable and buyable. Rivals drive different bodies (look only: their
  performance stays the tuned Stinger spec, so the balance doesn't move).
- **14b Tracks:** 4 new street venues, one per region, and a surface per venue (asphalt, verge and fence colours).
- **14c Parts:** a picture for each of the 40 parts, in PARTS and SHOP.
- **14d UI:** title picture, garage workshop picture, one pixel skin for buttons, panels and lists, tab icons, HUD.
- **14e Drivers:** a portrait for each rival.

## New cars
All use the Vortek V8 parts family, as before. Fictional makes only.

| id | name | character |
|---|---|---|
| vortek_regent | Vortek Regent | 70s full-size two-door: huge, torquey, cheap |
| kanzai_kite | Kanzai Kite | 80s light boxy coupe: little power, little weight |
| vortek_hopper | Vortek Hopper | 50s gasser: nose high, light, bad aero |
| vortek_rattler | Vortek Rattler | 30s hot rod: very light, worst aero |
| brennwald_stark | Brennwald Stark | late-80s boxy sport saloon coupe: revs |
| vortek_warden | Vortek Warden | 2000s muscle: heavy, strong |
| kanzai_raijin | Kanzai Raijin | 90s grand tourer: strong, low drag |
| brennwald_heck | Brennwald Heck | rear-engined sports car: best launch |

## Rules
- Pictures are fictional: no real badges, logos or brand names.
- A missing picture is never an error: each view keeps a drawn fallback.
- Car art stays 1:1 (art pixels = size), about 85–128 long.
- Checks are headless tests plus composed preview sheets.

## Not in this stage
Sound, day and dusk versions of the venues, new parts families.
