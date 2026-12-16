# Stage 18 - cars that differ, parts that matter, a career that holds, New Game+ (0.12.0)

Asked for on 2026-12-16: check what better parts really give (handling, launch, acceleration, top speed, grip, drag, durability,
power, gears), more and more varied cars with different stats, a whole campaign checked from day 1 to number one, then a "New Game+"
that asks for almost perfect driving and tuning; and a server on the owner's NAS. The three balance changes of the review are agreed.

## What a car is now made of
Every car used the same gearbox, final drive, rev range, tyres and rear-wheel drive; only power and weight differed. New, per car:
- **Drive**: rear, front or all wheels. Front-drive cars lose grip as the weight goes back; all-wheel drive uses the whole weight but
  loses some power on the way.
- **Gears**: the factory gearbox has the car's own ratios (one gear for the electric car, three for the fifties, up to six) and shift time, and
  the factory axle its own final drive.
- **Rev range**, **tyre width** (grip with any tyre), **handling** (how much grip is left when the tyres spin, and how well it is held with
  the front wheels up) and **durability** (how fast it wears and breaks).
- Nine figures out of 100 on every car's sheet and in the price list: power, launch, acceleration, top speed, grip, aerodynamics, handling,
  durability, gearbox.

## Parts
- Every step up in a slot must help the thing it is for, and the dearer one must help more. Measured with a faultless driver and the best
  tune (`Tuner`), in three builds. A part's card says what it changes on *your* car, in those figures and in seconds.
- A new optional place, **bodywork**: light panels, carbon, an aero kit. Nothing could lower drag before.
- **Tuning has no single right answer any more**: the best mixture and ignition move with boost, air and engine, and stiff rear shocks cost
  the loose cars their front wheels. The dyno shows where the best is: that is what it is for.

## The career
- A career is played by a program from day 1 to the finals, with the real rules, for three kinds of driver. Aim on Normal for a decent
  player: first region in about 3 weeks, the finals after 10 to 14 weeks, no stretch of more than two weeks without moving up, and no single
  source of money above half.
- Agreed: rivals refuse pink slips when your car is clearly quicker (odds below x0.85); Ren Takeda drives an 11.4 s car; ladder
  call-outs pay $800 x region.

## New Game+
After winning the finals: start again with the car you drive, its parts and your tools; little money, all ladders from the bottom. Every rival
brings a car **matched to yours**: as quick as your car can be at its very best that night, with a margin that shrinks up the ladder.
More money doesn't make it easier: only a better tune and a better drive do. Rivals hardly miss a light or a shift, the bank
doesn't help, parts wear faster. Each further New Game+ is closer still.

## What came out (2026-12-16)
**Parts, before.** On a turbo car every engine part ended at exactly the fuel pump's limit (550 hp), so a $11,500 block gained 0.03 s; each
better clutch made the car slower; aftermarket axles were no better than the factory's; $2,600 of nitrous took 1.1 s off a stock car.
**After** (best tune, quarter mile, stock car / street turbo): dearest block 0.39 / 0.16 s, heads 0.30 / 0.15, gearbox 0.67 / 0.58, clutch 0.2 / 0.8,
axle 0.44 / 0.10, nitrous 0.88 / 0.36, tyres 0.55 / 0.57. Past the pump's limit a third of the power still comes through, a clutch holds a multiple of the
car's torque, gearboxes and axles lose less on the way.
**Careers played by `Campaign`** (Normal, two seeds each): before, 172 and 217 days with walls of up to 88 days; after, about 10 to 14 weeks for a
decent player, 15 to 17 for a beginner and 9 for a good one. Every rival now runs a set time (`PACE` in `tools/gen_drivers.gd`). Ren Takeda's is 11.17 s, not the
11.4 s first agreed: at 11.4 the region was over on day 8. Faults and wear are mended by a rebuild for 35% of a part's price (tyres are bought), parts
wear about 40% slower, and customers pay more in later regions: repairs used to eat half of all income.
**New Game+**, twelve simulated races a pairing: untuned cars mostly lose, whoever drives; in the finals a good driver with the best tune wins
4 to 12 of 12 depending on the car, and one near perfect nearly always.
