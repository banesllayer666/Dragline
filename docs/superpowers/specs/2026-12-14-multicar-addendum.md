# Addendum — mouse play, 8-car races, AI and online friends

*2026-12-14. Extends `2026-12-14-redline-garage-design.md`. Owner decisions marked (owner); the rest are designer's calls.*

## Owner decisions
- The game must be fully playable with a **mouse** as well as keyboard and gamepad. (owner)
- Races take **up to 8 racers, players or AI**. (owner)
- **Both formats** (owner):
  - **Bracket:** up to 8 entrants, elimination ladder of heads-up 2-lane races (quarter-finals → semis → final; byes when the field isn't a power of two).
  - **8-wide:** up to 8 cars launch together on one wide strip; finishing order wins. Used for illegal street events.
- Human players are **online friends first**; AI fills empty slots. Same-PC hot-seat is not planned. (owner)

## Designer's calls
- **Mouse mapping in a race:** left button throttle, right button transbrake, wheel up/down shift, middle button NOS; on-screen buttons for restart / tree / garage. Garage is already mouse-driven.
- **Build order changes:** the old stage 7 (multiplayer) is pulled forward. New order:
  - Stage 3 — multi-car racing + AI drivers + mouse (offline, vs AI).
  - Stage 4 — online friends (lobby, live races, AI fill).
  - Then faults & weather, career & economy, venues & driver roster, customisation, art pass.
- **Friends server: Godot headless instead of Python** (changes spec §3/§14). Python isn't available on the dev machine, and a Godot server shares the game's code and is tested headless with the same suite. It still runs on baneserver (Linux export / Docker). How friends reach baneserver is still open (default recommendation: Tailscale).
- **Race model:** one race engine runs N lanes (2–8) from one shared Christmas tree; every lane is a deterministic `DragRun`-style car. Each human's car is simulated on their own PC; others' cars are shown from their reported state, and finishing order comes from timeslips, so latency can't change results (unchanged from spec §14).
- **AI drivers:** stats reaction (mean, spread), shift accuracy (rpm error), launch (rpm choice), NOS timing, consistency; seeded RNG so a given race replays identically. These are the same stats spec §11 gives the regional drivers, so stage-5 rosters reuse them.
- **Who wins:**
  - Heads-up and bracket rounds: first to the line, i.e. lowest reaction time + ET.
  - A red light loses. If both red-light, the one who left earlier (the bigger foul) loses.
  - A car that doesn't finish (rolled through the beams, stopped) loses to any finisher.
  - 8-wide: finishers ranked by reaction + ET, then red-lighters ranked by foul size (smallest first), then non-finishers.
- **AI-only pairs in a bracket** are simulated instantly (no need to watch); the player's own rounds are raced live.
