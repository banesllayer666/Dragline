# Stage 15 - rebindable keys, animation, new and used cars, random events (0.9.0)

Asked for by the owner on 2026-12-16, with a crash report: "when you select a car the game crashes".
Choices below marked (mine) were made without asking, as the owner prefers; any of them can be changed.

## The crash
Not reproduced. Tried on 0.8.0 (release exe and project) and 0.7.0: every car picked by mouse, by keyboard and
with rapid clicks; six careers buying, driving and selling; 0.7 saves; hosting friends; Vulkan, Direct3D 12,
Mobile and OpenGL; every car/part/rival car loaded from a save. So no fix is claimed. Instead the game keeps a
**flight recorder**: what the player did last, written as it happens. After a crash the title says so and a
report (version, graphics card, last actions, end of the log) is in the save folder as `crash_report.txt`.

## Keys
- Title > Controls: the 8 race actions, each with two keys, a mouse button and a gamepad button.
- Click a box, press the new one. Esc cancels, Delete empties it. A button already used elsewhere moves over, and
  the screen says what lost it. "Defaults" puts everything back. The wheel can only shift gears (it can't be held).
- Keys are physical positions, shown with the player's layout. Hints, buttons and the slip name the real keys.
- Saved in `settings.json`, checked on load.

## Screen
- The game follows the monitor (asked for on 2026-12-16): full screen by default (mine), or a window of the biggest half
  step of 480×270 that fits beside the taskbar. F11, Alt+Enter or Title > Controls and screen. It fits again when the
  window moves to another monitor or the resolution changes; a size the player drags is kept.

## Screens redone
Asked for on 2026-12-16: "buttons and letters are very blurry in every screen, the UI is bad and not clear, redo".
- The blur: everything was drawn at 480×270 and blown up. Text and controls are now drawn at the monitor's own resolution
  (stretch mode `canvas_items`); the pixel art stays pixel art. Type is Barlow (OFL, art/fonts).
- Colour means what it means on the starting lights: amber chosen, green go or buy, red a cost or a problem.
- The menu is in groups (business, racing, cars, workshop); day, hours and money are always at the top.
- Long screens are split into pages; facts are rows, wear is a bar, buttons say what they cost, a race that can't be run
  says why. Your car's facts are on a paper sheet, like the timeslip.
- Pieces: src/ui/pixel_skin.gd (look), src/ui/kit.gd (parts of a screen), src/garage/part_text.gd (parts in plain words).
- Pictures of every screen without running the game: `tools/preview.ps1 all <folder>`.

## Animation
Cosmetic only: nothing here touches the simulation, results or online play.
- Race: the body squats, dips on shifts, dives under the parachute and lifts in a wheelie; engine shake while revving;
  tyre smoke, NOS and shift flames, breakdown smoke; parachute; live starting lights by the track; speed streaks;
  camera kick (can be switched off); win/lose banner with confetti; the slip prints in.
- Garage: your car rolls in when it changes and idles; tabs fade in; money changes float up; the dyno curve is swept.
- Title: a car drives past. Scenes fade into each other.

## New and used cars (career; the sandbox can pick a condition)
- **Mileage** is new, per car. 40,000 km is neutral (old saves, rivals and the first car).
- New: any model at the dealer, 125 % of list, 0 km, no wear, 14-day warranty (faulty factory parts replaced free).
- Used / junkyard: as before, plus mileage. $50 and half an hour has one inspected: hidden faults shown, price cut.
- **Performance:** above 20 % wear parts lose performance (worn out: engine -10 % torque, tyres -12 % grip, gearbox
  +20 % shift time, ...). Above 40,000 km the engine loses up to 4 % that new parts don't bring back.
- **Durability:** wear and fault chance x0.8 at 0 km, x1 at 40,000, x1.6 at 240,000.
- Value follows mileage: +10 % at 0 km, -25 % at 240,000.

## Random events
- **Mornings (career):** about one day in three something happens (break-in, barn find, bad fuel, supplier sale, tax
  office, TV crew, ...). A card tells it, the player picks, the card says how it went. Own dice, so a day replays the same.
- **Race nights (career and sandbox):** about one in five brings a surprise for every lane alike: oil on the track, cold
  air, fresh prep, or a bigger purse. Never online.

Protocol rg-0.9: cars carry mileage.
