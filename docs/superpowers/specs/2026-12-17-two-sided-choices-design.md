# Choices with two sides (0.15)

Asked for: a chassis that twists under too much torque, answered by a stronger and heavier one; a sweet spot for warming the
tyres, with too cold and too hot both costing grip; and more of that kind, so that the dearest, strongest part isn't always the
right one and there is a reason to change to another car.

## What real drag racing says

- A body shell twists at the launch. The twist lifts one front wheel, loads the rear tyres unevenly and turns power into spin.
  Subframe connectors, a roll bar, a cage and finally a tube chassis stiffen it, for weight.
- Tyres want to leave the line some 15 to 20 degrees above the track's temperature. The hotter the day, the shorter the
  burnout. Radials want a light one, slicks a longer one. Overheated rubber gets greasy.
- A strip wants a roll bar in cars quicker than 11.49 s and a full cage under 10 s. Modern factory cars may go further without.
- Grip and torque together break gearboxes and axles: tyres that spin protect what is behind them.

## What the game does

**Twist.** Every car takes so much torque at its driven wheels (`CarModel.rigidity_nm()`, from its factory torque and its kind:
old and open cars little, trucks and modern cars much, supercars most). What really goes through the tyres counts, so grip and
torque both ask for stiffness. Beyond it the tyres lose up to a third of their grip, in proportion, and the shell gets tired
for good until it is welded up again. A new slot, "chassis":

| Part | Stiffer | Weighs | Tool |
|---|---|---|---|
| Frame connectors | 25% | 8 kg | welder |
| Seam-welded shell | 45% | 14 kg, many hours | welder |
| Roll bar | 50% | 24 kg | none, it bolts in |
| Roll cage | 95% | 50 kg | welder |
| Tube chassis | 190% | 30 kg, lighter than a cage, very dear | welder |

Bodywork that saves weight takes stiffness away: stripped out, fibreglass, carbon.

**Tyre temperature.** In degrees, starting at the track's. A burnout heats, waiting cools. Every compound has its window: in it
6% more grip, below it less of that bonus, above it the grip falls under what a cold tyre had. A thermometer with the window
in green stands beside the starting lights until you leave.

**Tech inspection.** A legal strip doesn't let a car run that is too quick for its protection: roll bar under 11.49 s, cage under
9.99 s. Modern, track, super and hyper cars pass to 9.99 s as they are. The street asks nothing.

**Driveline.** Gearbox, differential and clutch are worn by the load that goes through them against what they are made for. Slicks
on a factory gearbox work, for a while.

**Weight on the nose.** Engine parts and blowers add their weight in front: less on the rear wheels of a rear-wheel-drive car at
the launch, more on the driven wheels of a front-wheel-drive one.

All of it is in `CarSpec`, so the parts card, the tuner, the rivals and the odds see it without being told: a part that twists
the car too much shows as slower.

## Balance

Factory cars and first upgrades stay under their limit. Rivals' cars get the chassis part their torque needs
(`AiProfile.build()`). A simulated career must still take about as many days as before, for a good and an average driver.
