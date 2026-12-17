# Nights to remember (0.18)

Approved by the owner on 2026-12-17: lane choice, no-time grudge nights, Road Week. (The run notebook moved to 0.16.)
Why: races should differ from each other, and the strongest car shouldn't always be the right answer.

## Lane choice

Every night the two lanes of a strip or a street differ a little: grip from 0.97 to 1.02 on the launch, sometimes a bump (a short loss of grip at a
place), rolled once a night and the same for everybody. You don't get the number. You see the track ("the left lane looks darker, more rubber"), you
see earlier runs, and after your own run you know more.

- Who chooses: in a call-out the quicker of the last round, in the first round whoever was called out; on the street a coin.
- The choice is a card before the race: left or right, what you have seen of each, and "let them choose" (a little reputation with your rival).
- Rivals choose the better lane more often the better they are. In 8-wide there is no choice.
- Solo and test drives are in the right-hand lane. `Conditions` carries both lanes' factors, so friends' races and the server agree.

## Grudge night: no times

Once a week, on the street, with the clocks off.

- No timeslip, no times on the boards, for nobody. You see who was first and by how much it looked ("half a car", "two cars").
- Rivals bring cars nobody has numbers for: the meet shows what people say about them (true in about two of three cases), not their power.
- Before the race you settle the terms with the other driver in up to three offers: the sum, a head start in metres for the slower car, or "the break"
  (they may leave first, you follow when they move). They accept, refuse or ask for more, by how they judge your car.
- What others know about your car counts: a car that won a lot here gets worse terms. Test runs and lost races hide it. Sandbagging costs
  you the races you throw.
- The winner takes the pot. Word gets round: reputation here grows faster than on the strip.

## Road Week

Once in a season of 28 days, from the second region on. Five days, five tracks, one car.

- You sign up with one car, and whatever spare parts and tools fit in its boot (a weight limit; more parts make it heavier on the road, not
  on the strip).
- Every day: the road to the next track (2 to 4 hours, kilometres on the car, heat, weather, a breakdown if it is worn), then as many passes as the
  afternoon allows. The best one counts. Then the night's work, with only what you brought: no shop, no workshop tools.
- The result is the average of the five best times, by class (Street, Sport, Open). A day without a time ends it, with a consolation for getting that far.
- Seven others take part, with their own luck. A table every evening.
- Prizes by place and class, a trophy in the garage, and a line on the car's sheet for ever: "Finished Road Week, day 5".
- Decisions that matter: soft tune and arrive, or hard tune and hope; which parts to carry; whether to help a stranded rival (hours lost, a favour
  won: they help you later or lend a part).

## Order

Lane choice first (small, changes every race), then the grudge night, then Road Week. Everything through `Career.start_night` and the settling that exists, so
stakes, sponsors, statistics and challenges count as always. `Campaign` learns to ignore the new events (they are optional) and must still take as
long as before.
