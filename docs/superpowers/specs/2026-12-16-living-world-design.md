# Stage 16 - a world to move around in (0.10.0)

Asked for by the owner on 2026-12-16 after the screens were redone ("way better but still needs work"). Their words, in
short: more cars, places, art, jobs; keep tools as a gate but let the work be done without them for much more time; a
first-person view with a fitting, unique interior for every car; not tabs but **a world**: to buy a car from the junkyard you
go to the junkyard, parts are ordered on a computer and delivered, a new car means going to the place; "Race" is the meeting
point with the cars standing there, click one to challenge its driver, seeing roughly how good they are and how strong the car
is; challenges; full statistics of races and money. Then a review with the EGM reviewers.

Choices marked (mine) were made without asking, as the owner prefers.

## Places instead of tabs
The game opens in your garage. A place is a picture with things in it; pointing at one says what it is, clicking does it.

| Place | What you do there |
|---|---|
| Town map | Go anywhere. The race meets, the garage and the five businesses are buildings on it. |
| Your garage | Your car stands there: its sheet, fit parts (bench), service (toolbox), tune, paint, dyno if you own one, storage (shelves), the cars you keep, the door to the office and to town. |
| Office | The computer: parts store (ordered, delivered tomorrow), bank, statistics, run log, messages. The phone: friends. |
| Junkyard | The wrecks stand in the yard; junk parts are in the piles. |
| Used car lot | Today's used cars, standing in a row. |
| Dealership | The turntable: look at any new car, buy it. |
| Speed shop | The tools stand on the floor; parts over the counter, today, at list price. |
| Diner | The notice board has customers' jobs and the challenges; drivers, staff and sponsors are met here. |
| The meet | A race venue tonight: rivals and their cars, yours, and the board with tonight's events. |

- Going around is free (mine): hours are for work. A keyboard or gamepad steps through the things in a place.
- What was a tab is now a window opened from a thing; closing it leaves you in the place. (The windows are the screens redone
  in stage 15; the code still calls them tabs.)

## Parts: computer or counter
Ordered on the computer: 10 % cheaper, delivered to storage the next morning. At the speed shop: list price, in your hands now.

## Tools
Every part can be fitted without its tool. With it: the listed hours. Without: three times as long and never under a full day
(10 h); the work runs into the next days as long work already did. Fitting says both times before you agree.

## The meet
Everyone who races in the region stands at the meet with their car. Pointing at one shows name, face, car, skill in words
(rookie .. legend) and about how much power; clicking opens their card: record against you, stakes, and the challenge.
- Street: a grudge race, with or without a stake. Strip: a call-out if they are one or two places above you on the ladder,
  otherwise a friendly run (no entry, $100 to the winner, no ladder place) (mine).
- The board: bracket, dial-in, 8-wide, test passes, qualifying, main event.

## Challenges
Three at a time, each with a reward (money, reputation or a part) and a deadline in days. Examples: a reaction under 0.1 s, win
in a car with over 100,000 km, win without nitrous, beat someone two stars better, win three nights, only perfect shifts, take
a junkyard wreck to a win, earn $600 from customers. They are checked when a night or a job ends; a finished one is paid at
once and replaced the next morning.

## Jobs
Besides finding faults: routine service, fitting a part the customer brings, towing a wreck in, and restorations that take
days. Four offers each morning instead of two. Missing tools cost time, as above.

## Statistics
Kept from now on (old careers start counting at the update): every race (day, place, kind, rival, result, time, speed, reaction,
car, money), money by day and by what it was for. Pages: races, money, records.

## Cars
Twelve more (47): Corvara Lancetta, Vortek Marshal, Ashdown Drover, Kanzai Mame, Kanzai Arashi, Kanzai Tabi, Vortek Deuce,
Corvara Cuneo, Nordvik Volt, Vortek Starliner, Brennwald Kasten, Ashdown Meteor.

## First person
V (or the gamepad's D-pad up) changes between the side view and the driver's seat. Every car has its own interior: dashboard,
wheel, dials, pillars and bonnet follow its kind and age, right-hand drive for the Japanese and British cars, with working
rev counter, speedometer, boost and nitrous gauges and shift light. The road, the lights, the rival and the finish are drawn
in perspective. Interiors are drawn by `tools/draw_cockpits.gd` into `art/cockpits/<model>/`, so painted ones can replace them.

## Not in this stage
Walking a character around; traffic; more venues (the free picture budget of the day went to the places and cars).
