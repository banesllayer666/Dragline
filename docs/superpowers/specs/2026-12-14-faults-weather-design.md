# Faults & weather — stage 5 design

*2026-12-14. Implements spec §9 (faults) and §10 (weather) of `2026-12-14-redline-garage-design.md`. The owner asked to proceed autonomously, so every call here is the designer's; money and hours are tallied but only charged once the career/economy stage exists.*

## Intent
Racing nights differ (hot, humid, high or wet nights are slower; cold tracks don't hook), and the car is a machine that wears and breaks. Wear and faults show up as symptoms in a run, leave clues in the timeslip and data log, and are found and fixed in the garage with tests that cost time and money.

## Non-goals (this stage)
- Charging money or hours (career stage). Customer repair jobs (career stage, reuses this diagnosis).
- Faults on AI cars (their teams maintain them); venues and altitude per venue (venues stage — the strip is at sea level for now).
- Forecasts days ahead (career day loop); here a "night" is rolled on demand.

## Weather and conditions
- `Conditions`: air °C, humidity %, altitude m, track °C, prepped (legal strip) or not (street), wet.
- **Standard night** = 20 °C, 50 %, 0 m, track 35 °C, prepped, dry. Every factor is exactly 1.0 there, so all balance numbers so far are "standard night" numbers.
- **Air density** from temperature, pressure at altitude and humidity (moist-air formula), as a ratio to the standard night. **Power:** naturally aspirated × ratio; boosted engines feel half of it (`1 + (ratio − 1) × 0.5`); the NOS shot is unaffected.
- **Grip:** track 30–45 °C = 1.0; colder −0.6 %/°C (floor 0.85); hotter −0.4 %/°C (floor 0.88). Unprepped street × 0.88. Wet × 0.55.
- **Tyre heat (burnout):** before the pre-stage beam, holding THROTTLE + TRANSBRAKE does a burnout: tyres heat up (0 → 1 in 2 s); grip × (1 + 0.06 × heat); heat fades over 90 s. No burnout = 1.0 (as before).
- **A night** is rolled from a seed: air 5–35 °C, humidity 20–90 %, track = air + 0–15 °C, 15 % chance of rain. Legal events (heads-up, bracket) are **rained out** on a wet night; street 8-wide runs wet. The garage RACE tab shows tonight's conditions and a *Next night* button. Online, the server rolls the night for each event and sends it with every race.

## Wear and faults
- Every fitted part (stock ones too) has **wear 0–100 %**. After each of the player's runs, wear rises by the slot's base rate × run stress × quality (street ×1.5, sport ×1.0, race ×0.7). Stress grows with NOS seconds, time on the limiter, wheelspin time and power over stock.
- After each run, one new fault may appear: per slot `chance = (wear/100)² × 0.25 × quality factor` (+0.2 % hidden-defect chance per slot for street-quality parts; 2 % made a stock car fail on ~1 run in 5); at most one new fault per run. Faults are hidden until diagnosed.
- **Fault catalogue** (data, `data/faults/*.tres`): mechanical — head gasket, valve float, cracked driveshaft, slipping clutch, worn bearings; electrical — ignition coil, sensor, NOS solenoid, fuel pump relay; tyres — flat spot, heat damage; power adder — boost leak.
- **Symptoms:** power loss, misfire above an rpm, a cut-out at some point of the run (0.6 s), NOS doesn't fire, breakage (run ends: "Broke: …"), lost grip, slipping clutch, lost boost. Where a cut-out or breakage happens is rolled per car snapshot, so it's deterministic for a race.
- **Clues:** in-run events go into the data log (`events`) and as "Notes" on the timeslip ("Misfire above 5,200 rpm", "Engine cut out at 210 m", "NOS didn't fire", "Broke: driveshaft"). Power and grip faults show only as slower numbers — and on the dyno.
- **Diagnosis (new SERVICE tab):** wear per part; tests — Inspect (free, 0.5 h: tyres, driveshaft, clutch, boost leaks), Compression ($40, 1 h: head gasket, valves, bearings), Multimeter ($20, 0.5 h: ignition, NOS solenoid, fuel pump relay), Scan ($60, 0.5 h: sensors), Dyno pull ($80, 1 h: tells you power is down and by how much). **Replace** a part: costs its price (stock parts $150) and install hours; wear back to 0 and that slot's faults gone. A wrong guess costs the same. Totals of money and hours spent are kept (charged in the career stage).
- Saves keep wear, faults, what's diagnosed and the totals (save version 2; version-1 saves load with no wear).
- Online: the player's car snapshot carries its faults' effects; the protocol version goes to `rg-0.5`.
