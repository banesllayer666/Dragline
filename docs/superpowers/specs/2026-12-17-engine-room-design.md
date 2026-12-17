# The engine room (0.16)

More to build, more to set, and an engine that answers. Approved by the owner on 2026-12-17. Their aim: choices that make the player
think, reasons to change, immersion. Never "buy the dearest part".

## Rules for everything here

- **Nothing changes by itself.** A car without the new parts, with the default settings and a cool engine, runs as in 0.15: same
  times, same wear. The 60 cars, the rivals and the career's length depend on it.
- **Two sides.** Every part has a reason not to buy it: weight, money, noise, a rule, a worse car for another job.
- **In `CarSpec` or in `CarBuild.to_spec()`**, so the parts card, the tuner, the odds and the friends' server see it by themselves.
- **Said in words** where the player looks: the part's text (`PartText`), what it does to your car (`CarStats.gains`), and one line when
  something goes wrong. Short, plain English. The Portuguese comes at the end, for all of it at once.
- **Beginners aren't buried.** The Tune page shows what it showed in 0.15. New settings are on an "Advanced" page, only those the
  fitted parts allow, each with a sensible default and one line that says what it does.
- The race simulation is deterministic, steps at 1/120 s and is the same on every machine: no random numbers in `CarSim`.

The slots, parts, effect keys, `Tune` and `CarSpec` fields and the protocol limits exist already (first commit of this branch). They do
nothing yet. Change names or numbers of parts in `tools/gen_parts.gd` where needed, then generate them again.

## A. Between engine and road

**Automatic gearboxes** (`automatic`, `stall_min`, `stall_max`, `converter_mult`; setting `stall_rpm`). They replace the clutch: what the clutch
part holds doesn't matter, and the clutch doesn't wear. At the launch the engine can't go over the stall speed against the
transbrake. While the converter slips it multiplies torque, from `converter_mult` at a standstill down to 1 when the wheels have caught up,
and it lets the engine stay near the stall speed instead of bogging. Afterwards it always slips a little (a few percent of power lost).
Best is a stall speed near the engine's peak torque: too low bogs, too high slips and wastes. The two-speed race box needs an engine that
revs. The player still shifts. An automatic is easier and steadier; a good driver with a race gearbox is quicker.

**Shafts and axles** (`driveline_holds`): × what gearbox and differential take in `Chassis.driveline_load`. `wheel_inertia_add` changes the
150 kg of turning weight (`wheel_inertia_kg` replaces `CarSim.WHEEL_EQUIV_MASS_KG`). Lighter turning parts also help a little all the way
down the strip, not only when the tyres spin.

**Boost and ignition by gear** (`boost_by_gear` as a share, `timing_by_gear` in degrees taken out): soft in first where the tyres can't take it,
everything in third. One degree costs about 1.2% torque in that gear.

**Traction control** (`traction_control`, `strip_banned`): takes torque out as slip grows and gives it back, a little late, so it saves a bad
launch and never beats a good one. Legal strips refuse a car with it (`Under.strip_refusal`), the street doesn't ask.

## B. The engine

**Fuel** (`Tune.fuel`): pump petrol, race fuel, E85, methanol. Each has a price per run (pump is free), an amount of knock it takes, a small gain of
power, and what it asks of the fuel system (E85 about 30% more flow, methanol about double). Electric cars have none.

**Knock.** Boost, ignition advance, a lean mixture, hot air and a hot engine add up; fuel, intercooler, ice and a rich mixture take away. Up to
its limit nothing happens. Over it, power falls and the engine wears much faster; far over it pistons break (an existing kind of
fault, said beforehand by the plugs). With pump petrol, the turbos sold today at their usual 80% boost and the best mixture must stay just on
the safe side, so careers in progress aren't broken; full boost on the biggest ones asks for better fuel or cooling.

**Engine heat** (`engine_c`). An engine is best at about 80 to 95 °C. Every run heats it, more with power and a hot night; hotter than
that it loses up to 6% and knocks sooner; stone cold it loses a little. Between rounds of an event the pit panel offers: race at once, let it
cool, or ice it (needs ice, costs a few dollars). Cooling takes time, and a rival waits only so long. A radiator heats less, fans cool faster.
A single race starts with a good engine, so nobody who doesn't care notices.

**Reading the plugs.** After a run, in the pits and under Service: a picture of the plug and what it looks like (dry and black, light
brown, white, speckled). It says where the mixture and the ignition are against what this engine wants (`best_afr`, `best_adv`, knock margin) in
the way a plug does: roughly, and only about the last run. No numbers. The glossary teaches how to read it.

**Exhaust** (`exhaust_open`): changes what you hear, from the seat and from outside, louder, sharper and with more crackle on the overrun, and
street races draw more heat the louder the car is (up to half as much again). Factory is 0.2.

## C. Suspension, the Advanced page and the notebook

**Rebound** (`front_rebound`, `rear_rebound`, 5 = as in 0.15): how fast the nose comes up and the weight goes back (`settle_rate`), and how long it stays there. Soft in
front hits the tyres quickly, which helps grip that is there and shocks grip that isn't; stiff is gentle and holds. On a good track quick is
better, on the street or in the wet slow is.

**Wheelie bar height** (`bar_height`): low keeps the nose down and takes a little weight off the rear tyres, high lets it carry the weight and
wastes time in the air if there is too much power.

**The Advanced page** under Tune: built once, for A, B and C. Groups: Launch, Boost and ignition by gear, Fuel, Suspension. A "Usual settings"
button puts everything back.

**The notebook**: every timed pass is kept with the car: date, place, weather, track and tyre temperature, the tune in short, 60 ft, half
way, ET and speed, and what went wrong. A page beside the dyno shows the last ones of this car, best first or newest first, marks what was
changed since the one before, and "Use this tune" puts an old one back. At most 60 a car.

## D. Breakdowns and surprises (after A, B and C are merged)

Asked for by the owner on 2026-12-17: "random events can also be blown tire, engine blown, gearbox break, turbo break, spark plug failure, not
started, clutch slip, animal on track".

**Earned, not thrown at you.** The chance comes from the wear and quality of the part, what this run asks of it (stress, knock, driveline load, tyre
heat) and the faults it already has. A fresh, sensibly driven car has about one mishap in 150 runs; a worn-out, pushed one about one in 8. The
car gives signs beforehand: a line after the run before ("The gearbox is whining"), the plugs, the wear bars. Rivals have them too, at the
rate of a well-kept car, and it is told ("Lou's engine let go!").

**Rolled before the run**, once per lane, from a seeded dice, and put into `CarSpec` (`mishap`, `mishap_at_m`, `mishap_strength`), so the simulation stays
deterministic and friends see the same. `break_at_m` stays what it is: no more drive.

| What | When | What happens | Afterwards |
|---|---|---|---|
| Tyre bursts | worn or overheated tyres, high speed | bang, the car pulls aside, most of the grip is gone: lift off or spin; you can still roll over the line | new tyres |
| Engine lets go | knock, over-revving, worn block | bang, smoke, oil; no more drive | block ruined, has to be renewed; sometimes heads too |
| Stuck in gear | overloaded or worn gearbox | no more shifts; carry on in the gear you have | gearbox |
| Turbo fails | worn, full boost | a screech and blue smoke, boost gone, the engine goes on without | turbo |
| Fouled plug | rich mixture, worn ignition | one cylinder missing: 1/n of the torque gone (n = cylinders of the car), and you hear it | cleaning: cheap, half an hour |
| Won't start | worn ignition or battery, cold night | the starter turns: hold the throttle key lightly until it catches (up to 6 s); in a race the rival waits a moment, then goes | nothing, or a fault found later |
| Clutch slips | hot or worn clutch, too many launches in a row | revs run away from the wheels, the car pulls less until you shift | clutch wears |
| Axle snaps | sticky tyres on factory axles | clunk at the launch, no drive | differential |
| Animal on the road | street and test road only, about one night in 25 | a warning and its shadow ahead; lift off until it is gone (about a second). Keep your foot down and you may have to swerve: half a second and a fright. It always gets away | nothing |

On a strip the animal holds the start instead: "A dog on the track. The crew is chasing it." and everybody laughs; tyres cool meanwhile.

**Fairness.** At most one mishap a run. None in the lesson, in the first two races of a career, or in a tutorial step. A mishap never costs the car
put up as a stake by itself: losing the race does, as always. On a test drive they happen as well; that is what it is for. Setting:
"Breakdowns: Off, Rare, Realistic" (default Realistic; friends' rooms use the host's). Hardcore is always Realistic.

**Seen, heard, said.** Each has its own sound, smoke or sparks, a banner of a few words, a line on the slip and in the run log, and what to do about it. From
the driver's seat too: the warning lamp, the needle that drops, the pull of the wheel.

## Balance to hold

The whole 0.15 test suite passes without loosening. `Campaign` (a simulated career) takes about as many days as before. No single new part
is worth it for every car. Best settings found by `Tuner.best` must not need the new settings to reach 0.15's times.
