# Redline Garage

A side-scrolling pixel-art drag racing game (Godot 4.8, GDScript): build and tune your car in the garage, race heads-up, in brackets or 8-wide against AI drivers — or online against friends.

- Run: open the folder in Godot 4.8 and press Play (main scene: the title).
- Controls: throttle W / Up / left mouse, transbrake Space / right mouse, shift E-D / Q-A / mouse wheel, NOS N / Shift / middle mouse; R restart (forfeit / next in events), T tree, G garage. Gamepads work too. Change any of them in Title > Controls and screen.
- Screen: follows the monitor's resolution, full screen or (F11) the biggest window that fits.
- Weather and faults: tonight's conditions on the RACE tab (Next night), burnout before the beams (throttle + transbrake), wear and diagnosis on the SERVICE tab.
- Career: New career (Normal / Hardcore) on the title screen — customer jobs by day (JOBS), parts and tools (SHOP), race nights for prize money, weekly bills and loans (CAREER). The sandbox garage keeps every part free.
- World: five regions (Harlan County, Sundown Basin, Minato Bay, Alpenfeld, Grand Finals), each with a legal strip and street spots (1/8 or 1/4 mile), its own weather and drivers; climb each ladder with call-outs and brackets; street heat brings police raids.
- Mechanic path: best-of-3 call-outs, dial-in brackets (handicap starts, breakouts), pit stops between runs, and contracted drivers you can send to race your car (TEAM tab), garage staff, sponsors and two-night meets (Friday qualifying, then the main event).
- Cars and parts: 35 car models from classics to hypercars, a daily car market with junkyard wrecks, 142 parts (engine parts fit one engine family) in five lines (cheap, reliable, fast or both) and a parts junkyard; street races for bets or pink slips.
- New or used: new cars cost more, last longer and have a warranty; used ones have mileage, lose performance as they wear and may hide faults (have them inspected).
- Random events: some mornings something happens in the garage, and some race nights bring a surprise.
- After a crash the title offers the folder with `crash_report.txt` (what the player did last, graphics card, log): send that file.
- Friends: live races, a ladder by class, ghosts, bets and pink slips; see [docs/online.md](docs/online.md), and [docs/deploy-server.md](docs/deploy-server.md) to put the server on your own machine.
- Tests (all headless): `powershell -NoProfile -File tools/run_tests.ps1`
- Build: `powershell -NoProfile -File tools/build.ps1` makes `export/RedlineGarage-<version>-windows.zip` for friends, the Linux friends server and a server pack for ARM (needs Godot's export templates).
- Design: [docs/superpowers/specs](docs/superpowers/specs).
- Art: all 35 cars and all 21 venues have Gemini art — see [docs/art/gemini-briefs.md](docs/art/gemini-briefs.md) (`tools/import_art.gd` cleans a picture into pixel layers).
- Customisation: STYLE tab — paint zones, stripes, number, sponsor decals, wheels, wing, hood scoop, body kit, ride height, tint, exhaust; your driver's nickname and look. Friends see your car online; AI drivers have signature looks.
