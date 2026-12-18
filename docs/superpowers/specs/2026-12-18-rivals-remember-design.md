# Rivals who remember you, and reactions a human can match (0.20.1, branch g20-ai)

From the EGM review of 0.20 (`docs/reviews/2026-12-18-egm-0.20-review.md`, section "AI skill", M15, M16).

## The problem

Since 0.18.1 green comes after a random wait, so nobody can count the lights, and rivals let go
`AiDriver.LIGHT_REACTION_S` (0.17 s) + their `reaction_mean_s` after green. From Harlan rank 1-2 on, that was 0.19-0.25 s:
quicker than a real player in a browser (0.25 s good, 0.30 s decent, 0.40 s casual). Late ladders were decided by
reflexes, not by the garage. Legend (New Game+) needed a 0.19-0.205 s start to win at all. The odds and the grudge gap
assumed a 0.24 s player (`YOUR_REACTION` 0.07).

## Reactions (seconds after green, mean)

| Who | Before | Now |
| --- | --- | --- |
| Harlan rookie (Rusty) | 0.42 | 0.39 |
| Harlan regular / wildcard | 0.29 / 0.25 | 0.32 / 0.30 |
| Harlan sharp / hothead | 0.22 / 0.19 | 0.27 / 0.27 |
| Harlan veteran / pro / champ | 0.21 / 0.20 / 0.195 | 0.265 / 0.255 / 0.245 |
| Sundown rank 0 → champion | 0.27 → 0.205 | 0.29 → 0.235 |
| Minato | 0.23 → 0.195 | 0.27 → 0.225 |
| Alpenfeld | 0.21 → 0.19 | 0.255 → 0.22 |
| Puerto | 0.205 → 0.19 | 0.245 → 0.215 |
| Karsk | 0.20 → 0.188 | 0.235 → 0.21 |
| Undermarket (Moth → Mister Night) | 0.20 → 0.188 | 0.235 → 0.205 |

- Order within every ladder is kept; each region starts a little slower than the last one ended, and nobody is quicker
  than 0.205 s. Spreads are as they were, except the Harlan eight; the wildcard and the hothead keep a wide spread, so
  they still jump the light about 12 % of the time (a negative draw is a red light, as before).
- ETs are untouched: ET is timed from the stage beam, so `tweak` (the ET calibration) needs no new run of
  `tools/gen_drivers.gd`. The table there and the `.tres` files carry the same numbers.
- The player in the simulator (`Campaign.PLAYERS`) lets go as people in a browser do: new 0.40 s (spread 0.08),
  decent 0.30 (0.05), good 0.25 (0.03), perfect 0.21 (0.01).
- **Legend**: the rival's total is your car's best ET + their margin + `HUMAN_FLOOR_S` (0.06) after their own release.
  The hardest pairing (finals, later rounds) is beaten by a perfect pass and a 0.25 s start; the first rounds by 0.265 s and up.
- **Odds**: `RivalMemory.your_reaction` (measured, else 0.13 = 0.30 s) replaces `YOUR_REACTION` 0.07 in the betting odds
  and in the grudge gap. The odds also see the rival as they turn up tonight (memory and catch-up).

## Rivals who remember you (`src/career/rival_memory.gd`, saved as `Career.rivals`)

Per rival: `{won, lost, streak, dyno 0..3, practice 0..0.03 s, day, told_dyno, told_practice}`. Updated once per
one-against-one night (heads-up, ladder call-out best of 3, friendly, grudge), from `Career.finish_night`.

- **You beat them:** streak +1, practice +0.008 s (cap 0.03 s). At a streak of 2, 4 and 6 in a row: a dyno level
  (cap 3). Winning their pink slip sends them to the dyno too.
- **They beat you:** streak 0, practice −0.004 s.
- **Not met for 14 days:** practice halves (every 14 days). The dyno stays: their cars never get worse.
- **On the night:** reaction mean − practice, never below 0.03 (0.20 s after green, or their own if already lower);
  car power × 1.015 per dyno level (about 0.5 % ET, half a rank in the later regions; 3 levels ≈ 1.5 ranks).
- **Shown:** on the rival's card: "Against Rusty: 3 won, 1 lost. Rusty fitted more power since you last met." /
  "Rusty's car has been to the dyno (2)." / "Rusty has been practising starts."
- **Not in:** the Grand Finals, the Undermarket and the underground meet, New Game+ (it has its own rivals), brackets
  and 8-wide events, races your hired driver drives (they still count for the rival, not for your own numbers).

## Catch-up (`Career.adapt`)

- **Measured:** every start you make yourself on a tree (not a flag, not a red light) in a career, from
  `Session.record_race`: `launch_time − green − 0.17`, clamped 0..0.4, averaged over the first starts, then followed
  at 0.15 a start (`rt`). Counts from 5 starts on.
- **Help:** rivals are `clamp(0.5 × (rt − 0.07) + bias, 0, 0.08)` s later off the line. A 0.40 s player gets the whole
  0.08; a 0.30 s player 0.03; a 0.24 s player nothing. Half only: being slow on purpose never pays.
- **Win share guardrail:** after each one-against-one night you drive, `win += 0.1 × (won − win)`. Above 65 % the bias goes
  −0.005, below 55 % +0.005 (bias −0.08..+0.05). So the help fades to nothing for a player who wins anyway, and grows
  for one who keeps losing (enough to cancel what rivals practised). It never makes rivals quicker than they are, and it
  is capped at 0.08 s whatever happens: a car far too slow still loses (the garage decides).
- **Where:** every career race against the computer that you drive yourself on Normal (not your hired driver), finals and Undermarket included (it is the player's
  setting, like breakdowns). Off on Hardcore, in New Game+, without a career, and switched off in Settings → Races
  ("Rivals ease off when I struggle", on by default; the line under it says what it does for you now).
- **Never online:** rooms build their AI entrants with `RaceEvent.ai_entrant` and never see a career: all clients run
  the same AI by seed. Future multiplayer modes must do the same.

## Checked (headless)

`tests/unit/test_rival_memory.gd`: reactions per tier and 2,000-start draws per tier (reaction and red-light bands),
Legend beatable at 0.25 s, caps after 20 straight wins, streak and complacency, fading, pink slip, where memory is off,
what the card says, catch-up from 0.40 s starts within 10 starts, no help for a quick or winning player, off on
Hardcore / Legend / switched off / no career, an online room unchanged with memory and help on, 300 simulated series
per kind of player settling in the band, save round trip, old and broken saves, the setting saved.

`tests/unit/test_rival_campaign.gd` (only with `RG_CAMPAIGN=new,decent,good,perfect`): whole careers by `Campaign`.
Results are in the section below.

## Results

Careers played by `Campaign` on Normal (day the Grand Finals are won). The simulated player only races when it likes its
chances (over 30-50 %), so it wins most of its one-against-one nights and the catch-up mostly fades away.

| Player | Before (0.20.0) | Now | Now, catch-up off | One-against-one nights won (now) | Mean catch-up |
| --- | --- | --- | --- | --- | --- |
| new (0.40 s) | 175, 187 | 8 seeds: 137-223, mean 187 | 8 seeds: 156-200, mean 171 | 66-86 % | 0.01-0.04 s |
| decent (0.30 s) | 107, 132 | seeds 1-4: 103, 132, 126, 91 | | 88-96 % | 0.001-0.003 s |
| good (0.25 s) | 90, 100 | 88, 117 | | 100 % | 0 |
| perfect (0.21 s) | 106, 100 | 93, 91 | | 98-100 % | 0 |

(decent, good and perfect were played with a bias floor of −0.05, before it became −0.08; their help was already
nearly 0.) Seeds swing a career by ±30 days; no player is far from where they were, and no wait without moving up is
longer than before (new: 41 days at worst, was 34; decent 14; good 7; perfect 5). Rivals who went to the dyno by the
end: new 5-14, decent 1-3, good and perfect 0-1.

The synthetic test (300 best-of-3 series against the Harlan eight, cars of your level, memory and catch-up on), last 150
series: casual 0.40 s player 59 %, decent 57 %, good with a slightly slower car 54 %; a car far too slow 17 % (help at
its 0.08 s cap), a sharp player in a quicker car 81 % with no help at all.

Every rival still runs their ladder time within 0.004 s (`PACE` in `tools/gen_drivers.gd`).

## Not done

- The review's "Fair / Full" setting: one switch, on or off.
- Anticipation as a personality: a negative draw is still a red light (the wildcard and the hothead jump about 12 %).
- `tweak` from one seed-7 run, not five.

`test_new_game_plus.gd` plays seed 2 of a decent player in its own test: day 100 on 0.20.0, 132 now (the same seed
played after other careers in one run: 132 on 0.20.0, 132 now). Its limit is now 140 days. The decent player there
reacts 0.30 s, as a real one does, instead of 0.24 s, and wins most of its chosen nights, so it gets no catch-up.
