# Wheels, people, time of day, places one by one, and the Undermarket (0.13.0)

What the owner asked for on 2026-12-17: tyres and rims on every car that look like tyres and rims; places that open only when
everybody at the one before is beaten; rivals parked left and right in a parking lot with people round the cars; better people;
morning, day, evening and night that change the scenery; racing only from midnight; two more locations; and a hidden one with
special things, special races and a black market.

## Decisions

- **Wheels** (`WheelArt`, `tools/import_wheels.gd`): sixteen painted rims, seven kinds of tyre, a brake disc behind the spokes. Every
  model has its own factory wheels. Fitted slicks show as slicks. Fast wheels are a blur. Rivals' rims come in metal colours.
- **People** (`People`, `tools/import_people.gd`): a standing figure for every driver, sixteen onlookers, the people of the Undermarket, and
  eight drivers to be, whose suit and helmet take your colours. They stand at the meet, along the track, in the shops and in your garage.
- **The meet** (`MeetGround`): five rows of bays on each side of a lane, noses to the lane. You in front on the left, who is still to be
  beaten next to you. Bays left over have onlookers' cars.
- **"Locations"** are read as both: the places to race inside a region and the regions. A region's eight drivers are spread over its places
  (`WorldData.crew`), weakest at the first. Beating all of a place's people one against one (any kind of race, friendly ones too) opens the next
  place; beating all eight opens the next region. The ladder and its call-outs stay, but no longer open the road. The first win over
  somebody pays like a call-out, wherever it is.
- **Old saves** keep their progress: who stands under you on a ladder counts as beaten.
- **The clock**: the day starts at 8:00 and a full day's work ends at 22:00. Waiting gives up the hours left. At midnight the shops are
  closed and the races start. The diner and your garage are always open.
- **Regions**: Puerto Sol (hot, humid island) and Karsk (down to -20 °C) between Alpenfeld and the finals, eight drivers and four places each. The
  later regions' times were spread again from 11.2 s to 8.4 s so the climb stays even.
- **The Undermarket** (`Under`): under the town of every region, only at night. It shows up after six street wins once the second region is open
  (a black card in the morning). Parts better than any shop's that wear twice as fast and that no strip allows; cars at 42 % of their value without
  papers; a Fixer (police heat, impounded car, papers). Five drivers of its own in two places, the Storm Drain (1/8 mile) and the Long Tunnel (1/2 mile).
  Races start with a flag: no lights to count down to. One special a night in turn: Shark tank (four at once), Cash days (eight, winner takes all),
  Speed run (top speed over half a mile). Beat all five and the Nocturne, which no shop has, is yours.

## Not done

Venues have no daytime picture: nobody is there before midnight. The three other cars on the sheet `cars7.png` are not in the game.

## Checked with `Campaign` (careers played by the program, by the real rules, without the Undermarket)

Average player: number one on day 79 and 95. Good player: day 77. A beginner who never tunes: day 125, 164 and 173, never more than 19 days without a
win. To get there, customers pay more in the later regions, a rebuild costs 30 % of a part (was 35 %) and a repeated street win pays $350 (was $250).
