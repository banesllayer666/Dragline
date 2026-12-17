# Twenty-two more cars (0.17)

Approved by the owner on 2026-12-17: "more cars with more diversity and to fill the gaps". Sixty cars exist. What was missing: cheap
all-wheel drive, a cheap electric car, fast front-wheel drive, a cheap mid-engine, V6 muscle, estates, family cars, a V12 somebody
poor can buy. Three side views were already drawn (`art_src/sheets/cars7.png`, cells 1 to 3); they make the last two a bonus.

Every car needs a reason to own it and a reason not to. No two cars within 20% of the same price may be the same kind of car.

## The cars

`gen_cars.gd` columns: price, kg, peak Nm, curve, rear weight, centre of gravity, wheelbase, drag area, parts set | drive (0 rear, 1 front, 2 all),
gearbox, final drive, extra revs, tyre width, handling, durability | engine layout (`EngineVoice`) | length m (`CarSize`).

| id | What it is, why buy it, why not | Columns |
|---|---|---|
| `brennwald_droschke` | Old diesel taxi saloon (cars7 cell 1). Never breaks, cheapest of all; slow | Classic, 1900, 1390, 300, diesel, .47, .56, 2.8, .86, stock / 0, "4w", 3.5, -2400, .9, .34, 2.0 / i5 / 4.7 |
| `kanzai_bongo` | Kei pickup, engine under the seat. Weighs nothing, grips; tiny engine, tall, twists | Truck, 2600, 690, 150, revs, .52, .66, 1.9, .95, stock / 0, "5s", 5.2, 1400, .86, .4, 1.1 / i3 / 3.3 |
| `nordvik_kloss` | Boxy turbo estate. Solid, easy to make strong; heavy and square | Classic, 2900, 1430, 390, turbo, .5, .58, 2.65, .92, stock / 0, "4w", 3.7, -700, .96, .42, 1.8 / i4 / 4.8 |
| `vortek_caravan` | Family minivan with a turbo. Nobody believes it; front-wheel drive and tall | Modern, 3600, 1560, 440, turbo, .4, .64, 2.85, 1.0, stock / 1, "5", 3.9, -600, 1.0, .36, 1.2 / i4 / 4.5 |
| `vortek_vandal` | Light 80s V8 coupé. The best cheap start for a drag car; body like paper | Muscle, 5800, 1330, 400, broad, .44, .52, 2.55, .78, stock / 0, "5", 3.6, -200, 1.0, .46, .9 / v8 / 4.6 |
| `nordvik_mus` | Small electric hatch. Instant torque, silent; runs out of breath | Hot hatch, 6800, 1480, 560, electric, .46, .5, 2.6, .72, stock / 1, "1", 4.3, 800, .95, .5, 1.5 / electric / 4.1 |
| `vortek_drifter` | Car in front, pickup behind. Plenty of torque; empty bed, no weight behind | Truck, 6900, 1610, 560, torque, .41, .53, 2.95, .88, stock / 0, "4", 3.4, -500, 1.04, .38, 1.1 / v8 / 5.2 |
| `brennwald_winter` | All-wheel-drive five-cylinder estate. Launches in any weather; heavy nose, loses power in its shafts | Modern, 8200, 1490, 470, turbo, .42, .54, 2.6, .78, stock / 2, "5", 3.9, 0, 1.0, .58, 1.2 / i5 / 4.6 |
| `kanzai_suzume` | Small mid-engined coupé. Weight where it belongs; snaps when it lets go | Sports, 8900, 1170, 340, turbo, .58, .46, 2.4, .62, stock / 0, "5s", 4.1, 500, 1.02, .6, .95 / i4 / 4.2 |
| `brennwald_konsul` | Worn-out V12 luxury saloon. A V12 for the price of a hatch; weighs two tonnes, and everything on it is dear | Modern, 9900, 1960, 640, broad, .48, .52, 3.05, .76, sport / 0, "5", 3.2, -100, 1.06, .44, .45 / v12 / 5.1 |
| `kanzai_tombo` | Long-nosed six-cylinder coupé. Light, takes every engine part; old, thin body | Classic, 10800, 1080, 390, revs, .48, .47, 2.3, .64, sport / 0, "5", 3.9, 300, .98, .62, 1.0 / i6 / 4.2 |
| `delorme_mistral` | Rear-engined rally coupé. Superb launch from little power; plastic, little room for a big engine | Sports, 12400, 800, 270, revs, .62, .44, 2.1, .56, sport / 0, "5s", 4.2, 600, .98, .68, .8 / i4 / 3.9 |
| `vortek_shade` | Black turbo V6 coupé, the sleeper of the 80s. Huge torque from a small engine; soft body | Muscle, 13800, 1600, 690, turbo, .45, .52, 2.75, .8, sport / 0, "4", 3.4, -900, 1.04, .42, 1.0 / v6 / 5.1 |
| `ashdown_rogue` | British roadster with an American V8. The best power to weight for the money; open, no roof, no mercy | Sports, 25500, 1060, 640, broad, .52, .46, 2.3, .74, sport / 0, "4", 3.5, -100, 1.1, .44, .75 / v8 / 3.9 |
| `brennwald_baron` | V10 super saloon. Four doors and 8,500 revs; made of expensive bearings | Modern, 33500, 1780, 900, revs, .49, .5, 2.9, .72, super / 0, "6d", 3.7, 1600, 1.1, .76, .5 / v10 / 4.9 |
| `vortek_behemoth` | Supercharged all-wheel-drive SUV. Launches like nothing this heavy should; 2.4 tonnes, a barn door | Truck, 41000, 2400, 1380, broad, .48, .62, 2.95, .98, super / 2, "6d", 3.6, -600, 1.14, .46, 1.1 / v8 / 4.8 |
| `kanzai_kamakiri` | Front-wheel-drive drag hatch on a tube frame. Quickest front-driver there is; its front tyres still decide everything | Track, 46000, 820, 900, turbo, .34, .44, 2.6, .6, hyper / 1, "5s", 3.6, 1500, 1.24, .5, .5 / i4 / 4.1 |
| `vortek_longnose` | 60s factory drag car, wheels moved forward. Carries its weight at the back; museum piece, wears fast | Muscle, 52000, 1400, 1020, broad, .56, .6, 2.8, .9, super / 0, "4", 3.9, 200, 1.16, .34, .6 / v8 / 5.1 |
| `delorme_tonnerre` | 80s rally homologation special, mid-engined, all-wheel drive. Goes off like a gun in any weather; nervous, fragile | Track, 79000, 950, 900, turbo, .57, .42, 2.45, .72, super / 2, "5s", 3.9, 800, 1.12, .86, .4 / i4 / 3.8 |
| `nordvik_storm` | Electric hypercar. Nothing leaves quicker; nothing to tune, heaviest of its kind | Hypercar, 155000, 2150, 2900, electric, .52, .38, 2.75, .56, hyper / 2, "1", 3.0, 4200, 1.22, .84, 1.2 / electric / 4.7 |
| `vortek_bellaire` | Finned 50s convertible (cars7 cell 2). Style; long, heavy, no roof | Classic, 9200, 1780, 560, torque, .45, .55, 2.95, .96, stock / 0, "3", 3.4, -1000, .98, .26, 1.0 / v8 / 5.3 |
| `brennwald_duene` | Beach buggy (cars7 cell 3). 600 kg with the engine behind the axle; no doors, no body to speak of | Classic, 4100, 600, 195, broad, .64, .5, 2.0, .9, stock / 0, "4w", 4.2, -700, 1.06, .52, 1.2 / flat4 / 3.4 |

Open cars and buggies get their own row in `Chassis.OWN` (`ashdown_rogue` .8, `vortek_bellaire` .8, `brennwald_duene` .75, `kanzai_bongo` .9, `vortek_vandal` .88,
`vortek_shade` .92). `kanzai_kamakiri` and `vortek_longnose` count as caged (`Chassis.CAGED`). `nordvik_kloss` is stiffer than its kind (1.2).

## Pictures

Gemini through the Figma connector, about ten pictures a day. Side views four to a sheet (2 x 2) as `cars6.png`: white background, body magenta,
stripe cyan, roof yellow. Fronts and rears nine to a sheet (3 x 3) as `fronts<n>.png`: magenta background, green paint. No badges, no letters.

**Style, before every sheet of side views:**
> Pixel art sprite sheet, exactly four different cars in a 2 by 2 grid, each alone in its quarter with wide white space around it. Strict side view,
> every car faces right, wheels on one level line. Pure white background, no ground, no shadow, no text, no logos, no badges. Each art pixel is a
> large square block, no anti-aliasing, no gradients, no blur. Thick dark outline, thin dark inner lines, flat colours with two or three tones.
> Paint: body pure magenta #FF00FF, one thin stripe along the side pure cyan #00FFFF, roof pure yellow #FFFF00, nowhere else any magenta, cyan or
> yellow. Windows light blue with one white glint. Headlights pale cream, tail lights red. Simple grey wheels with black tyres.
> Invented cars that look like no real brand. The four cars:

- Sheet 8: 1 a tiny Japanese kei pickup truck, cab over the front wheels, low cargo bed; 2 a very boxy 1980s Scandinavian five-door estate with a vertical
  tailgate; 3 a 1990s family minivan with a sliding door and a small bonnet scoop; 4 a light angular 1980s American two-door hatchback coupé.
- Sheet 9: 1 a small rounded modern electric five-door hatchback without grille; 2 a 1970s American car-based pickup, long bonnet, two doors, open bed;
  3 an angular 1980s German five-door estate with wide wheel arches; 4 a small 1990s mid-engined two-seat coupé with an air intake behind the door.
- Sheet 10: 1 a long low 1990s German four-door luxury saloon; 2 a 1970s Japanese sports coupé with a very long bonnet and fastback; 3 a small low 1960s French
  rear-engined rally coupé with four round lamps; 4 a square 1980s American two-door coupé with a formal rear window and a bonnet bulge.
- Sheet 11: 1 a 1960s open two-seat roadster with fat wheel arches, side exhaust and a roll hoop (no roof, seats in yellow); 2 a 2000s German four-door
  sports saloon with side vents and big wheels; 3 a wide modern American performance SUV; 4 a front-wheel-drive drag racing hatchback, very large front
  slicks, small rear wheels, long wheelie bar behind.
- Sheet 12: 1 a 1960s American two-door sedan drag car, front wheels moved far forward, nose high, injector stacks through the bonnet; 2 a 1980s rally group B
  hatchback, short, huge rear arches, air scoops, big rear wing; 3 a low wide electric hypercar, cab far forward, closed nose; 4 (free: one that came
  out badly).

**Fronts and rears:** the prompt of `fronts1` to `fronts7`, nine cars at a time in this table's order, with the same description for each car as above.

## Order of work

Side views first, then fronts and rears, then the data of all cars at once: `gen_cars.gd`, `EngineVoice`, `CarSize`, `CarAnchors`, `WheelArt`, `CockpitData`, the import
lists, `Chassis`, rivals (some of the new cars belong to people at the meets), the README. Checks: the lists of cars in the tests, every car seen from all
sides in the browser, quarter miles in line with price, `Campaign` as long as before.
