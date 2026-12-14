# Redline Garage — Design

*Working title. 2026-12-14.*

## 1. Intent

A side-scrolling pixel-art drag racing career game, made by and for the owner and a small group of friends (not commercial). Inspired by Burnout: Championship Drag Racing (1998), IHRA Drag Racing 2 (2002), IHRA 2005 and Drag Racer V3: deep car building and tuning, timeslip-driven racing, and a money-driven career.

The player is a **mechanic**: for several AI drivers, exclusively for one, or as a **mechanic-driver** who races their own car. The core loop is: work jobs to earn money → pay living costs → buy cars and parts → install and tune in the garage → race for money or pink slips → climb the rankings to become number 1.

Because it is for friends, **depth beats polish**. Every system listed here is in scope.

## 2. Goals, non-goals, anti-goals

**Goals**
- Racing that feels skill-based: staging, reaction to the tree, launch, shift timing, NOS timing.
- Tuning deep enough that the timeslip and data log genuinely teach you what a change did.
- A fault system that is a core mechanic, both for your own cars and as the day job (customer repairs).
- Weather that changes how a night goes and what the right tune is.
- A career with real economic pressure (rent, bills, loans) and real stakes (pink slips, impound).
- Asynchronous and live multiplayer between friends.
- Deep driver and car customisation.

**Non-goals**
- Commercial release, store pages, monetisation, localisation (English UI only).
- Anti-cheat. Friends are trusted; saves get only a sanity check.
- 3D, circuit racing, steering, collisions between cars.
- Mobile or web export (Windows desktop first; Linux/macOS exports only if free).

**Anti-goals (would make it a failure even if it "works")**
- Racing that is just "press the button at the green light" — skill and tune must both matter.
- Tuning that is opaque — if a change can't be seen in the timeslip, data log or dyno, it doesn't belong.
- Cars that are recognisable real models, real logos or real brand names (copyright).
- Visually inconsistent art (mixed pixel sizes, drifting palettes).
- A grind where money is meaningless or a death spiral nobody can climb out of on normal mode.

## 3. Constraints and decided "how"

- **Engine:** Godot 4 (latest stable), **GDScript**. To be installed on the owner's Windows 11 PC.
- **Data-driven content:** cars, parts, drivers, venues, regions, customers and faults are Godot Resource files (`.tres`), editable without touching code.
- **Friends service:** small Python service (FastAPI + SQLite) on the owner's home NAS, `baneserver`. It also relays live races over WebSocket, so no port-forwarding on players' PCs.
- **Art:** pixel art generated with Gemini in the browser, then normalised by a script (snap to true pixel grid, quantise to a fixed master palette). Style reference: `Downloads/360_F_1542621389_ly2qJJNcqmdCMgXBxVSxkuL0eBEjJ7QF.jpg` (style only; it's a stock image and never ships).
- **Determinism:** the race simulation is a fixed-timestep (120 Hz) 1D physics model; same car + tune + conditions + inputs ⇒ same run. This underpins ghosts and live races.

## 4. Approaches considered

| | Approach | Trade-off | Verdict |
|---|---|---|---|
| **A** | GDScript game + small Python service on baneserver | Two languages, but each side small and simple | **Chosen** |
| B | C# game | Better typing for a big sim; heavier setup (.NET), fewer Godot examples | Rejected — overhead not worth it for a friends' game |
| C | Headless Godot as server | One language, could re-simulate races; heavy on a NAS | Rejected — no need for server-side verification among friends |

Multiplayer options considered: (A) separate careers + host-and-join races, (B) single shared persistent world on a server, (C) separate careers + shared friends ladder with live and ghost races. **C chosen**: friends play at different times; ghosts keep rivalry alive without an always-online authoritative server. Consequence: you can't be the mechanic for a friend's car; mechanic contracts are with AI drivers only.

## 5. Visual style

- Base resolution **480×270**, integer-scaled ×4 (1920×1080), nearest-neighbour, no sub-pixel movement on sprites.
- Cars ~**100–120 px long**, strictly side-on profile, thick dark outer outline, thinner dark detail outlines, flat colour with 2–3 tones per colour (base / highlight / shadow), light-blue windows with a single diagonal glint, visible rim colour, big readable liveries (like the "11" in the reference). Late-'60s muscle to 2000s tuner silhouettes.
- One **master palette** (~48–64 colours) shared by everything.
- **Layered car sprites:** body (per model) + paint zone masks (up to 3) + decal layer + wheels + aero (wings/scoops) + windows tint + body-kit overlays. Gemini generates the base body per model and part overlays; customisation recolours/swaps layers, so variations aren't generated per combination.
- Simple parallax backgrounds per venue (2–3 layers), day/dusk/night variants, rain overlay.
- Fictional makes: invented brand names and badges (e.g. "Vortek", "Kanzai", "Brennwald") — final names left to the builder.

## 6. Core loop and time

- Time advances in **days**, each with two halves:
  - **Day:** shop jobs (customer repairs), working on your own cars, buying/selling parts, hiring, contracts.
  - **Night:** racing at one venue, or rest.
- Garage work consumes **hours** from a daily budget (e.g. 10 h/day; staff and tools increase throughput).
- **Bills weekly:** rent, utilities, staff wages, loan repayments, driver salaries (if you employ any).

## 7. Racing

### 7.1 Controls (keyboard or gamepad)
- Creep forward to **pre-stage**, then **stage** (two bulbs).
- Hold revs for launch (rpm gauge, optional launch limiter if the part is fitted).
- **Christmas tree**: pro tree (legal, 0.4 s) or full tree (sportsman, 0.5 s per amber); street races use a flagger/light. Red light = early start = loss.
- **Shift up / shift down**, with tachometer, shift light, and shift-quality window (early, perfect, late, over-rev).
- **NOS** button (per stage, if fitted). No clutch pedal.
- Burnout before staging heats the tyres (hold brake + throttle in the burnout box).

### 7.2 Simulation (fixed 120 Hz, deterministic)
Per tick: engine torque from the torque curve (rpm, fuel/ignition map, boost, NOS, air density) → through current gear ratio × final drive × drivetrain efficiency → tractive force limited by tyre grip (compound, temperature, pressure, track prep, track temperature, wetness) and rear weight transfer (suspension, weight distribution, wheelie bars) → minus rolling resistance and aero drag → acceleration, speed, distance. Wheelspin and wheelie states are explicit. Faults can trigger and modify the model mid-run.

### 7.3 Timeslip
Reaction time, 60 ft, 330 ft, 1/8 mile ET and MPH, 1000 ft (if applicable), 1/4 mile ET and MPH, dial-in, margin of victory, breakout flag. Also a **data log** graph per run: rpm, speed, wheelspin, boost, AFR, shift points, NOS on/off.

### 7.4 Race formats
- **Heads-up:** first to the line wins.
- **Bracket (legal):** each racer declares a dial-in; handicap start; running quicker than your dial-in = **breakout** (loss unless both break out, then the smaller breakout wins).
- **Grudge/street:** for cash, bets or **pink slips**.
- Distances: 1/8 and 1/4 mile; some street spots are fixed short distances.

### 7.5 Race night
- **At most 3 runs per night at one strip.**
- **Driver role:** you drive each run.
- **Mechanic role (AI driver):** you **watch** the run; the AI driver's stats (reaction, shifting, nerve, consistency, mechanical sympathy) determine execution. **Between runs**, in the pit, you: read timeslip and data log, inspect tyres/faults, make **pit-level adjustments only** (tyre pressure, NOS jet, fuel/ignition map, boost, launch rpm, gear selection) and give the driver a **plan** (e.g. short-shift 2nd, NOS from 2nd, soft launch). Part swaps and deep tuning are garage-only.
- Legal bracket events span **several nights** (qualifying night(s) then eliminations), 3 runs per night. Street meets are usually one night.

## 8. Garage and tuning (garage only)

- **Engine:** displacement, cams, heads, intake, fuel system, ignition timing map, air/fuel map, rev limiter.
- **Power adders:** turbo or supercharger with boost map; NOS with up to 3 stages and jet sizes.
- **Drivetrain:** gearbox type, individual gear ratios, final drive, clutch / converter stall, launch rpm.
- **Chassis:** front and rear suspension, weight distribution, ballast, wheelie bars.
- **Tyres:** compound, size, pressure.
- **Dyno** (garage upgrade): power/torque curves without racing.
- **Install work:** fitting parts costs hours; some installs need specific tools/garage upgrades (lift, welder, engine hoist, dyno).
- Part attributes: performance numbers, weight, **quality tier**, **wear**, compatibility (make/engine family), price, new/used.

## 9. Faults

- Every part has **wear** (0–100%) and a **quality** rating; used/cheap parts wear faster and have hidden defects.
- **Categories:** mechanical (head gasket, valvetrain, driveshaft, clutch, bearings), electrical (ignition, sensors, wiring, NOS solenoid, fuel pump relay), tyres (wear, flat-spotting, heat damage, wrong pressure).
- **In-run symptoms:** wheelspin, misfire, power loss, sudden cut-out, NOS fail, breakage (run ends). Each leaves **clues** in the timeslip and data log.
- **Diagnosis in the garage:** inspect, test (compression test, multimeter, dyno, scan), replace. Costs time and money; wrong guesses cost both. The same diagnosis gameplay is used for **customer repair jobs** (the day job).

## 10. Weather and conditions

- Per night: air temperature, humidity, altitude (venue) → **air density** → engine power (NA more affected than forced induction differently tuned).
- **Track temperature** and **track prep** (legal strips are prepped; street isn't) → grip.
- **Rain:** legal events postponed/cancelled; street races can still run wet (far less grip, higher risk).
- Tyre temperature: rises with burnout, decays while waiting.
- A forecast is visible during the day so you can plan the tune.

## 11. World: regions, venues, drivers

- **5 regions**, progressive:
  1. Home town (fictional US state)
  2. Desert speedway region
  3. Japanese-style port / highway region
  4. European airfield / mountain pass region
  5. Finals circuit
- Each region: **1 legal strip + 2–3 illegal spots**, its own weather profile, rules and culture.
- **8–12 named AI drivers per region**, each with stats (reaction, shifting, nerve, consistency, mechanical sympathy), personality, signature car, preferred formats; some hireable.
- **Heat** at illegal venues: rises with activity; higher heat → more frequent **police raids** (outcomes: impound, fine, or flee and lose the night).

## 12. Career, economy, progression

- **Ranking per region**; the top of a region unlocks the next. Number 1 = winning the finals circuit.
- **Mechanic path:** contracts with AI drivers (salary + share of winnings + bonuses). Driver **loyalty** reacts to results and to how you treat them (blame mechanic on losses). Reputation unlocks better drivers. You may work for several drivers or exclusively for one.
- **Driver path:** you race your own cars, fund everything yourself, can later hire a mechanic (AI) to boost garage throughput.
- **Money in:** customer repair jobs, race winnings, betting, contracts, selling cars/parts, sponsors (unlock with reputation, demand livery and results).
- **Money out:** rent, utilities, wages, parts, cars, garage upgrades (lift, welder, dyno, extra bays), entry fees, fines, loan repayments.
- **Markets:** new parts shop, used parts market (cheaper, hidden faults, occasional counterfeit), junkyard cars, classifieds.
- **Loans** with interest.
- **Difficulty chosen per career (locked for the save):**
  - **Normal:** never terminal — debt and shop-work buyout loans let you claw back.
  - **Hardcore:** single save, losing everything ends the career.

### 12.0 Role is open (owner's decision)
The role is **not fixed** per career: one career can hold AI driver contracts and race its own car(s), switching or mixing freely. On a night where you drive and also have contracted drivers at the same venue, you do your own runs and the pit calls for your drivers.

### 12.1 Race nights with several drivers *(designer's call)*
- You attend **one venue per night**. All your contracted drivers racing that night enter that venue's event.
- The **3-run limit is per car**, not shared; between runs you split your pit time (and hours) across your drivers, so more drivers means more decisions, not more runs.
- Contracted drivers don't race at venues you aren't attending.
- **Rankings:** a contracted driver's results count for that driver; the player has a **mechanic ranking** per region (based on the results of cars they prepared). Topping either the driver ranking (driver path) or the mechanic ranking (mechanic path) unlocks the next region. Number 1 = winning the finals circuit as driver or as the mechanic of the winning car.

## 13. Customisation

- **Driver:** face, hair, outfit, helmet and suit colours, nickname.
- **Car:** paint (up to 3 zones), decals and numbers, sponsor livery editor, wheels, wings, hood scoops, ride height, window tint, exhaust (visual + sound character), **body kits** that change the silhouette.

## 14. Multiplayer (friends)

- Every player has their own **local career and save**. Single-player works fully offline.
- **Friends service on baneserver** (Python/FastAPI + SQLite): player accounts (simple name + shared group key), friends ladder, timeslips, ghost runs.
- **Live races:** challenge a friend who is online; both clients line up at the tree; **each client simulates its own car**; the service relays staging, start and per-run results (and car snapshot for the other side to render). Results decide winner; latency can't change it.
- **Ghost races:** race a friend's stored best run (their car, tune and input recording, replayed deterministically, or recorded position samples), counts for the ladder.
- **Pink slips between friends:** live only, both sides confirm; car moves from one save to the other via the service.
- No anti-cheat; basic sanity checks on submitted results and save data.

**Network access (open until stage 7):** how friends reach baneserver (Tailscale, tunnel, public domain) and what baneserver runs are not decided yet. The service is built as a plain HTTP + WebSocket app on one configurable port, packaged for Docker, so it fits any of those; default recommendation is Tailscale. To be settled before stage 7.

### 14.1 Friends and the career *(designer's call)*
- Friend races **don't pay prize money** and don't count toward career region rankings; the friends ladder is its own ranking.
- **Bets and pink slips between friends use real career money and cars** (stakes are agreed by both sides).
- **Classes:** the ladder is split into classes by a car index (power-to-weight + tyre/aero category), plus an "open" class. A pink slip challenge shows both cars' index before confirming.
- **Mechanic-path players** can race friends either by driving themselves or by sending one of their AI drivers (who then drives with its stats, and the player makes pit calls between runs as usual).

### 14.2 Distribution and versions *(designer's call)*
- The owner builds the game; builds are published on baneserver and the game checks for updates at launch.
- Content `.tres` files are edited by the owner in the Godot editor and ship inside the build; **no runtime modding** (avoids version mismatches and `.tres` script-injection risk).
- Every build carries a **content+physics version**; live races, ghosts and pink slips only work between matching versions.
- **Ghosts are stored as recorded position/state samples** plus the car snapshot (version-proof for viewing); they only count for the ladder within the same version.

## 15. Art pipeline

*Art is produced by Claude driving Gemini in the owner's browser (Claude in Chrome), not by the owner by hand.* **Scope (designer's call):** ~20 base body models across eras; drivers' signature cars are those bodies made unique through paint, livery, wheels and body kits, not separate models.

1. Prompt Gemini (in the browser) per asset with a fixed style brief derived from the reference (side-on, thick outline, flat 3-tone shading, fictional make).
2. Script (Python + Pillow): detect pixel scale, downscale to the true grid, quantise to the master palette, clean the alpha, slice into layers/masks.
3. Import into Godot with nearest filtering.
4. Manual touch-ups where needed.

## 16. Build order (each stage playable)

1. **Racing feel** — one car, one strip, staging, tree, launch, shifts, NOS, timeslip.
2. **Garage and tuning** — parts, install, tuning screens, dyno, data log.
3. **Faults and weather.**
4. **Career and economy** — days, jobs, bills, markets, loans, difficulty modes.
5. **Regions, venues and AI drivers** — formats, heat, raids, mechanic contracts and pit decisions.
6. **Customisation** — driver and car.
7. **Multiplayer** — friends service, ghosts, live races, pink slips.
8. **Art pass** — replace placeholders with the Gemini pipeline output.

## 17. Left to the builder

- Exact physics constants, part catalogue numbers, prices and balance.
- Final make/model/driver names.
- UI layout details.
- Save format (versioned JSON recommended).
- Audio sourcing (engine sounds per engine family, shifts, NOS, crowd).
