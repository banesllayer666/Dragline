# The mechanic path — stage 7b design

*2026-12-14. Implements spec §7.4 (dial-in brackets), §7.5 (race nights, pit decisions), §12 mechanic path and §12.1 of `2026-12-14-redline-garage-design.md`. Autonomous designer's calls.*

## Race nights use their 3 runs
- **Call-outs are best of 3:** first to two wins (the night's 3 runs). The ladder move needs the series.
- **Brackets** already take up to 3 runs (quarter-final, semi, final).
- **Test & tune nights** allow 3 passes, then the strip closes.

## Dial-in brackets (legal strips, new event)
- 8-car bracket, entry $100 × region, prizes $1,000 / $500 / $200 / $200 × region; no ladder effect.
- Each racer declares a **dial-in** (their predicted ET). The slower dial leaves first: each lane's tree starts later by (slowest dial − its dial). First to the line wins.
- **Breakout** (ET quicker than the dial) loses to any clean run; if both break out, the smaller breakout wins. Red lights lose before breakouts; no-finish loses to everything.
- AI drivers dial a little quicker than their car's typical ET (−0.03 s): running under the dial is a breakout, so you dial quick and take the rest at the stripe. The player sets theirs on the RACE tab (Predict: their car's predicted ET − 0.03 s).

## Pit stop between runs
After a run in an event that isn't over, **P / "Pit"** on the race screen opens pit-level adjustments only (spec §7.5): tyre pressure, launch rpm, boost, NOS stage-1 jet, ignition advance — and, for a driver you sent, their **plan**: short-shift (−300 rpm), NOS from gear (0 = none, 1–4), soft launch (−800 rpm launch). Changes apply to your car's tune (clamped as in the garage) and to the next run.

## Contracted drivers
- Some regional drivers are **hireable** (the weaker five of each region): weekly salary $150 + $60 × skill; they need your **reputation** ≥ 10 × skill to sign. Up to 2 contracts.
- **Reputation** 0–100: +3 for a win by any car you prepared, +10 for an event win, −2 for a DNF caused by a part breaking.
- **Loyalty** 0–100 (starts 60): +8 a win, −4 a loss, −10 when your car breaks under them. Under 20 at the weekly bills, they quit.
- Salaries are paid with the weekly bills. A driver who races for you takes **30 % of the prize money**.
- **Sending a driver:** on the RACE tab pick who drives (you or a contracted driver). They drive your car with their stats and your plan; you watch and make the pit calls. Their results count for your team on the ladder (the mechanic ranking and the driver ranking are one team ladder here — designer's call).

## Not in this stage
Separate cars per driver, staff, sponsors, multi-night qualifying, betting, pink slips.
