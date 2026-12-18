# Redline Garage

A side-scrolling pixel-art drag racing game (Godot 4.8, GDScript): build and tune your car in the garage, race heads-up, in brackets or 8-wide against AI drivers — or online against friends.

- Run: open the folder in Godot 4.8 and press Play (main scene: the title).
- Controls: throttle W / Up / left mouse, transbrake Space / right mouse, shift E-D / Q-A / mouse wheel, NOS N / Shift / middle mouse; R restart (forfeit / next in events), T tree, V driver's seat, G garage. Esc opens the menu (settings, glossary, give up and leave). Gamepads work too. Change any of them in Settings > Keys.
- Screen: follows the monitor's resolution, full screen or (F11) the biggest window that fits.
- Weather and faults: tonight's conditions on the RACE tab (Next night), burnout before the beams (throttle + transbrake), wear and diagnosis on the SERVICE tab.
- Career: New career (Normal / Hardcore) on the title screen — customer jobs by day (JOBS), parts and tools (SHOP), race nights for prize money, weekly bills and loans (CAREER). It starts with one of four cars (`src/career/starters.gd`). The sandbox garage keeps every part free.
- Places: you go around a town (garage, office, junkyard, used car lot, dealership, speed shop, diner, tonight's meet) and click the things in it; `src/town/places.gd` says what is where. Esc or Back goes one step back. Every drive takes 30 minutes or more of the day, and the people there talk.
- In a browser: `tools/build.ps1` also makes `export/web`, a page with the whole game (WebGL 2, no threads, its own saves in the browser). The page finds the friends server at `/redline/net` on the same address: see docs/deploy-server.md.
- The day: work from eight in the morning, races from midnight. Every place looks different in the morning, by day, in the evening and at night; shops close at midnight.
- The meet: a parking lot with the rivals' cars on both sides and people around them; click a car to see how good its driver is and how strong it is, and challenge them.
- Parts: over the counter in the speed shop, or 10 % cheaper on the office computer, delivered the next morning. Any part can be fitted without its tool, in three times the hours and never under a day: every part says both times, and when it would be ready.
- Work and dares: faults, services, fitting, towing and restorations on the diner's notice board; three challenges at a time; statistics of every race and dollar on the computer.
- Cars in the round: every car is one solid (`src/car3d`), made from its side, front and rear pictures, with top, underside and turning wheels, in its owner's paint, stickers, wings, wide body and ride height. Drag it on the STYLE page.
- Driver's seat (V): you sit in it. Every car has its own inside (`src/race/cockpit_data.gd`, built by `src/car3d/cabin3d.gd`) with working dials, a wheel that turns, a lever your hand goes to, a mirror, and whatever you put in it; the others are whole cars beside you. Mouse to the side or right stick looks round.
- Sound: real engines (inline four, five and six, flat four, V6, V8, flat-plane V8, V10, V12 and more), each loop cut at a known engine speed so you always hear exactly the revs on the dial; tyres, gears, crowd and surroundings. Who recorded what: [docs/sound-credits.md](docs/sound-credits.md).
- Choices with two sides: torque on the ground twists the body, and a stiffer chassis costs weight (`src/garage/chassis.gd`); tyres have a temperature they like, with a thermometer by the lights; strips ask quick cars for a roll bar or a cage; grip and torque wear the gearbox and axle. Old cars take the least, new ones the most.
- The engine room: automatics with a converter, boost and ignition for each gear, traction control, four fuels, knocking, engine heat between rounds, spark plugs that show the mixture, rebound and wheelie bar on an Advanced tune page, and a notebook that keeps every run with its tune (`src/garage/fuel.gd`, `knock.gd`, `engine_heat.gd`, `plugs.gd`, `notebook.gd`).
- Breakdowns: burst tyres, engines, gearboxes, turbos, plugs, clutches, axles, a car that will not start and animals on the road. Worn and badly set up cars earn them, rivals have them too, and Settings, Races turns them down or off (`src/race/mishap.gd`, `src/sim/trouble.gd`).
- Nights to remember: no two lanes are alike (rubber, bumps), and who chooses depends on how you got there; grudge nights on Thursdays, without clocks, where you bargain over money and the start; Road Week, five strips in five days with one car, a packed boot and a trophy shelf (`src/sim/lanes.gd`, `src/career/grudge_night.gd`, `src/career/road_week.gd`).
- Starts: green comes on at a different moment every time, a while after the ambers, so a start can only be reacted to, never counted (`src/sim/christmas_tree.gd`).
- Easier to play: focus and selection look different, every key can be changed (also the pit stop and the menu), the transbrake can be pressed once instead of held, banners name the key to press, and nothing is told by colour alone.
- Learning: "Learn to race" is a guided first run, short hints come once at every place, and the glossary explains everything with pictures.
- Languages: English and European Portuguese (`data/lang`, `src/core/lang.gd`); Settings > Language.
- World: seven regions (Harlan County, Sundown Basin, Minato Bay, Alpenfeld, Puerto Sol, Karsk, Grand Finals), each with a legal strip and street spots (1/8 or 1/4 mile), its own weather and drivers. Beat everyone at a place and the next one opens; beat everyone in a region and the road to the next one does. Street heat brings police raids. Somewhere there is a place that is on no map.
- Mechanic path: best-of-3 call-outs, dial-in brackets (handicap starts, breakouts), pit stops between runs, and contracted drivers you can send to race your car (TEAM tab), garage staff, sponsors and two-night meets (Friday qualifying, then the main event).
- Cars and parts: 81 car models from classics to hypercars, a daily car market with junkyard wrecks, 208 parts (engine parts fit one engine family) in five lines (cheap, reliable, fast or both) and a parts junkyard; street races for bets or pink slips.
- New or used: new cars cost more, last longer and have a warranty; used ones have mileage, lose performance as they wear and may hide faults (have them inspected).
- Random events: some mornings something happens in the garage, and some race nights bring a surprise.
- After a crash the title offers the folder with `crash_report.txt` (what the player did last, graphics card, log): send that file.
- Friends: live races, a ladder by class, ghosts, bets and pink slips; see [docs/online.md](docs/online.md), and [docs/deploy-server.md](docs/deploy-server.md) to put the server on your own machine.
- Tests (all headless): `powershell -NoProfile -File tools/run_tests.ps1`
- Build: `powershell -NoProfile -File tools/build.ps1` makes `export/RedlineGarage-<version>-windows.zip` for friends, the Linux friends server and a server pack for ARM (needs Godot's export templates).
- Design: [docs/superpowers/specs](docs/superpowers/specs).
- Art: all 81 cars, 31 venues and 8 places have generated art (Gemini; the last 22 cars drawn with ChatGPT through Codex) — see [docs/art/gemini-briefs.md](docs/art/gemini-briefs.md) (`tools/import_art.gd` cleans a picture into pixel layers).
- Customisation: STYLE tab — paint zones, stripes, number, sponsor decals, wheels, wing, hood scoop, body kit, ride height, tint, exhaust; your driver's nickname and look. Friends see your car online; AI drivers have signature looks.
