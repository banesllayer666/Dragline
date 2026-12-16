# Review of 2026-12-16: logic, gameplay, security and screens

Four readers went through the code of 0.10.0 without running it: EGM reviewers for logic, gameplay and security, and one for the
screens with the ECC accessibility checklist. No blockers. The "crash when you select a car" was traced once more through every way
of choosing, driving, buying and selling a car: no cause found.

Tests that keep the fixes: `tests/unit/test_review_2026_12_16b.gd`, `test_net_hardening.gd`, `test_world_layout.gd`, `test_cockpits.gd`.

## Fixed

**Security (the friends server)**
- One impossible car could make the server count for ever. Every number of a car now has limits, and the counting always ends.
- Connections that never say who they are get dropped; 64 at once, 16 from one address. Floods are cut off.
- Names, car names and stored runs have a size, invisible characters are refused, the ladder and the stake list can't grow for ever.
- A staked car can't be swapped after the other agreed, and whoever agreed before seeing the other car is asked again.
- A result can't arrive before the time it claims has passed. "Host on this PC" needs a key of at least 6 letters.
- Docker only opens the port to this machine unless told otherwise, with memory and process limits; the firewall file takes
  Wi-Fi traffic from home addresses only; the key is no longer on the command line; crash reports hide the Windows user name.

**Logic**
- After a race you finished, the night's news (deliveries, lost jobs, bills, forced loans) was never told.
- Leaving between rounds of a bracket threw away the prize without a word: it asks now. The same for giving up with R or Start.
- One car in pieces kept all your cars at home: now only that one.
- A repaired customer's car you forgot is picked up and paid. Hired drivers and staff are paid by the day, both ways.
- Doubled and raised purses count in the finals; the finals' board lists its drivers; sixth gear and 175 hp jets can be set; the
  sandbox no longer takes the career's paint; bet odds count the lights as they were meant to.

**What the player is told**
- Moving up the ladder, a new region and winning the finals are announced, the last two on a card of their own.
- A "Next:" line in the garage; whoever is next above you is marked at the meet and has the focus first.
- The staging hint no longer leads to rolling through the beams, and holding the throttle stops at the beam by itself.
- The first five races say when to shift and how to use nitrous; hints name gamepad buttons when a gamepad is used.
- Shops say what you bought and where it is, or how much is missing. A wrong part on a customer's car is said.
- What can't be undone (sell a car, release, drop, hand back unfixed, end a day with hours left) asks first, and no window opens on it.
- The pit stop, numbers and long pages work with a gamepad; "Next car" keeps the focus; the welder opens on the welder.
- "Less flashing" in Controls and screen. Stars the font doesn't have became words.

## Open: changes to the game's balance, for the owner to choose

1. **Pink slips beat every other income** (about $18,000 a week against $1,600 from jobs), because rivals accept even when your car is
   clearly quicker. Proposal: they refuse when your bet odds are below x0.85.
2. **A wall at the end of the first region** (7-9 weeks), then little resistance. Proposal: a weaker car for Ren Takeda (about 11.4 s instead of 10.3).
3. **A race-built car costs more per run than the ladder pays** (about $1,180 of wear against $250; an estimate). Proposal: ladder
   call-outs pay $800 x region.
4. **Customer work stops mattering** after the first region. Proposal: pay x region, and $45-60 an hour for a routine service.
5. **The dyno is never worth $5,000**, as Predict answers everything for free. Proposal: in a career Predict needs the dyno.
6. **Police can be avoided for good** by taking turns between four street spots. Proposal: at least 8% on every street night.
7. **Reputation** opens everything within a week. Proposal: +1 a race won and +3 an event.
8. **Hired drivers** aren't worth it if you can drive. Proposal: they race one of your stored cars the same night.
9. **Debt** has no consequence on Normal. Proposal: above the limit the bank takes 30% of what you earn.
10. **Dead days** while a long job runs. Proposal: it takes at most 7 of a day's 10 hours.
11. **The common loop is about 33 clicks.** Proposal: "Take the job and drive it home" and "Buy and fit it".
12. **Dial-in brackets** reward driving but not on the ladder. Proposal: a win moves you up one place, never above number 2.
13. **Nothing after the finals.** Proposal: a new season with quicker rivals and bigger prizes.

Smaller, open: text boxes need a keyboard; Tune doesn't explain its settings or go back to factory ones; the server's start script and
firewall file are downloaded without a checksum.
