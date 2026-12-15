# Stage 12 — friends ladder, ghosts, stakes between friends (design)

Implements spec §14 and §14.1. The server stays the game itself run headless (stage 4), not FastAPI. Protocol rg-0.7.

## Ladder (12a)
- While connected, every complete quarter-mile you drive yourself (solo, career or friends race) is offered to the
  server, which keeps each player's best per **class**.
- Class = (peak hp + NOS hp) per tonne: **Street** < 350 (every factory car), **Sport** < 500, **Open** above. The server works it out.
- Sanity check, not anti-cheat: the car must be valid and the ET no more than 10 % quicker than a steady AI driver's in it.
- Kept in `user://hall.json` on the server (the hosting player's PC or baneserver). The FRIENDS tab shows the top 5 a class.

## Ghosts (12a)
- A best run carries distance and speed samples (20 a second), reaction, ET, car name and look.
- **Race a ghost** from the ladder, or **your own best** (kept locally in `user://ghosts.json`, works offline). It runs in
  a second lane of a solo pass (a test night in a career), leaves on its recorded reaction and can't be touched.
- After the pass the screen says who won and by how much.

## Stakes between friends (12b)
- A heads-up room can be for a **bet** ($100–$2000, even money) or **pink slips**. Careers only; both players see the other's
  car, its value and class, and press **Accept**. Changing car takes the acceptance back. No AI opponents.
- The host starts once both accepted. The server gives the stake an id and asks both games to hold it: each checks it is
  still the same career, car and money, locks the car, puts the bet aside, saves and answers. Only then does the race
  start; a refusal, 10 s of silence or a dropout before that calls it off.
- The server stores the result by id. The winner gets the loser's car (or twice the bet); the loser's car leaves their save.
- Leaving or losing the connection mid-race loses. If both cars break down nobody wins and it is called off.
- A stake remembers which server runs it (each has a lasting id); only that server is asked, every few seconds while
  connected, until it answers. If it doesn't know the stake (it restarted mid-race), it is void.
- If the server never comes back, "Give up the stake" (two clicks, not while connected to it) counts as a loss.
- Careers and the server's file are written beside the old file and then moved, so a crash can't damage them.
- The same rules as on the street: a free garage place, and in a Normal career a second car.

## Rulings
- Weather counts towards ladder times as it is (a good night is part of racing).
- A hosting player who closes the game mid-race voids the stake; among friends that is acceptable.
