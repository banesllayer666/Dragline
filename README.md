# Redline Garage

A side-scrolling pixel-art drag racing game (Godot 4.8, GDScript): build and tune your car in the garage, race heads-up, in brackets or 8-wide against AI drivers — or online against friends.

- Run: open the folder in Godot 4.8 and press Play (main scene: the garage).
- Controls: throttle W / Up / left mouse, transbrake Space / right mouse, shift E-D / Q-A / mouse wheel, NOS N / Shift / middle mouse; R restart (forfeit / next in events), T tree, G garage. Gamepads work too.
- Weather and faults: tonight's conditions on the RACE tab (Next night), burnout before the beams (throttle + transbrake), wear and diagnosis on the SERVICE tab.
- Career: New career (Normal / Hardcore) on the title screen — customer jobs by day (JOBS), parts and tools (SHOP), race nights for prize money, weekly bills and loans (CAREER). The sandbox garage keeps every part free.
- World: five regions (Harlan County, Sundown Basin, Minato Bay, Alpenfeld, Grand Finals), each with a legal strip and street spots (1/8 or 1/4 mile), its own weather and drivers; climb each ladder with call-outs and brackets; street heat brings police raids.
- Mechanic path: best-of-3 call-outs, dial-in brackets (handicap starts, breakouts), pit stops between runs, and contracted drivers you can send to race your car (DRIVERS tab).
- Online play: see [docs/online.md](docs/online.md).
- Tests (all headless): `powershell -NoProfile -File tools/run_tests.ps1`
- Design: [docs/superpowers/specs](docs/superpowers/specs).
- Art: placeholder cars until Gemini art is imported — see [docs/art/gemini-briefs.md](docs/art/gemini-briefs.md) (`tools/import_art.gd` cleans a picture into pixel layers).
- Customisation: STYLE tab — paint zones, stripes, number, sponsor decals, wheels, wing, hood scoop, body kit, ride height, tint, exhaust; your driver's nickname and look. Friends see your car online; AI drivers have signature looks.
