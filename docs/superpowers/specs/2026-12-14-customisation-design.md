# Customisation — stage 8 design

*2026-12-14. Implements spec §13 of `2026-12-14-redline-garage-design.md`. Autonomous designer's calls. Art is still the placeholder pixel car drawn in code; this stage makes every look option real data that the drawing uses, so the art pass (Gemini sprite layers) can later draw the same options.*

## Car look (`Livery`)
- **Paint:** 3 zones — body, stripe, roof — each from the master palette (24 paint colours).
- **Stripe style:** none, racing (over the roof), side, flames.
- **Number:** 0–99 or none, and its colour; **sponsor decals:** up to 3 from a set of fictional sponsors (Vortex Oil, Kanzai Tyres, Brennwald Bearings, Redline Garage, Stinger Fuel, Night Owl Energy).
- **Wheels:** style (five-spoke, dish, mesh, drag star) and rim colour.
- **Aero / body:** wing (none, lip, GT, drag), hood scoop (none, small, cowl), body kit (stock, widebody, drag-lite — changes the silhouette), ride height (−2..+2 px), window tint (clear, light, dark), exhaust (stock, side pipes, zoomies — flames on NOS).
- Looks are **visual only** (no physics change) — performance stays the parts' job, so tuning stays readable (anti-goal: opaque tuning).
- **Career costs** (body shop, garage hours): paint a zone $200 / 2 h, stripe $150 / 1 h, wheels $500 / 1 h, wing $400 / 2 h, scoop $300 / 2 h, body kit $800 / 6 h, tint $100 / 0.5 h, exhaust $250 / 1 h, ride height $0 / 0.5 h; number and sponsor decals free. Sandbox: free.

## Driver look (`DriverLook`)
Nickname (1–16 chars, shown on the race labels and the garage header), skin tone, hair style and colour, helmet colour, suit colour. Drawn as a small portrait on the STYLE tab and the timeslip panel.

## Where looks appear
- Your car in every race (solo, events, online); AI drivers get **signature looks** (generated per driver: their colours, number, wheels, kit), so the field is recognisable.
- Online: your look travels with your car snapshot (`set_car` → race lanes); protocol `rg-0.6`.
- Saves keep the livery and driver look (optional keys: older saves get defaults).
