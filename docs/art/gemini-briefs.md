# Art pass — Gemini briefs and import steps

The art is generated with Gemini: in the browser (Claude in Chrome drives it, spec §15), or through the
Figma connector's image tool with the `gemini-3.1-flash-image` model (how the first car was made: ask for
"each art pixel drawn as a large block of 12x12 screen pixels") and cleaned by the game's
own pipeline (`src/art/pixel_pipeline.gd`, no Python needed). Until a model has art, the game draws the
placeholder car, so art can arrive one model at a time.

## Fixed style brief (paste before every asset prompt)

> Pixel art, side view facing right, single object centred on a pure white (#FFFFFF) background, no shadow
> on the background, no text, no logos. Crisp square pixels with a visible pixel grid (each art pixel drawn as
> a block of at least 4×4 screen pixels), no anti-aliasing, no gradients, no blur. Thick dark outline
> (#141018) around the silhouette, thinner dark detail lines. Flat colours with 2–3 tones per colour (base,
> highlight, shadow). Light-blue windows (#9CD3F0) with a single white diagonal glint. Late-1960s to
> 2000s drag/tuner style, fictional make, nothing that looks like a real brand. About 110 pixels long and
> 36 pixels tall in art pixels.

## Paint-zone keys (cars only)

Paint the three customisable zones in these exact flat key colours — the game recolours them from the
player's livery:

| Zone | Key colour |
|---|---|
| Main body | pure magenta #FF00FF |
| Stripe / accent | pure cyan #00FFFF |
| Roof / top panel | pure yellow #FFFF00 |

Everything else (outline, glass, lights, tyres, rims, grille, chrome) in normal colours. **Don't use any other
magenta, cyan or yellow anywhere** (headlights pale cream #FFF3C0, indicators orange #FFB020): every shade of
those three hues is read as paint. Shading the key colours (lighter/darker magenta etc.) is fine — the
shading is kept and the player's paint is tinted with it.

## Asset prompts

- **Body, per model (~20 bodies across eras, spec §15):** "A {era} {style} two-door drag car, {length} side
  profile, {roofline}, {wheelbase}, body in magenta key colour, a stripe along the {where} in cyan key
  colour, roof in yellow key colour, stock steel wheels." Start with the Vortek Stinger GT
  (late-60s muscle fastback, long hood, short deck).
- **Wheels (4 styles):** five-spoke, dish, mesh, drag star — "a single car wheel with tyre, side view,
  {style}, rim in light grey #B8B8C0" (the rim is tinted in game).
- **Wings:** lip spoiler, GT wing on two struts, tall drag wing.
- **Hood scoops:** small scoop, cowl induction.
- **Body kits:** widebody flares, drag-lite (lowered, no bumpers) — drawn as overlays on the stock body.
- **Venue backgrounds (2–3 parallax layers each, day/dusk/night):** Harlan Dragway, Mill Road, Truck-stop
  lot, Sundown Speedway, Dry Lake, Route 9 Overpass, Bayside Drag Park, Wangan Stretch, Container Yard,
  Alpenfeld Airfield, Pass Road, Old Runway, Finals Raceway — "480×270 pixel-art background layer, wide,
  {scene}, no cars, no people".

## Venue backdrops (shipped)

Night scenes, generated at 1376×768 and read as 320 art pixels across (`--kind backdrop`), stored in
`art/venues/<venue_id>/backdrop.png` and drawn behind the strip by `src/race/backdrop_view.gd`
(scaled to fill the screen, 5 % parallax, every other tile mirrored so edges meet). All 21 venues are Gemini
pictures; browser downloads are 2720×1530 JPEGs, which import the same way. `tools/draw_backdrops.gd` and
`tools/draw_cars.gd` made the earlier stand-ins for four venues and three cars: don't run them, they
would overwrite the Gemini art. Prompt shape: the style lines, then "The bottom quarter of the picture is plain
dark ground with nothing on it", then the scene.

## Car size (browser)

The game draws car art 1:1, so the number of art pixels is the car's size: about 80 (Ashdown Wisp) to 140
(Vortek Regent) long; the Stinger GT is 107×36. Gemini ignores most size requests. What works:

- The Hydrogen model with "each art pixel as a large flat square block of 12x12 screen pixels … only about N art
  pixels long" gives a grid of 17 or 21 picture pixels. Length = share of the picture width × 128 (pitch 21) or
  × 160 (pitch 17), so "the car takes up 85% of the picture width" steers it.
- Neon draws finer (114–128 long). Asking for a smaller car only shrinks the picture; "chunky" gives about 50.
- Vague refusals ("I'm having a hard time…") are usually passing errors: send the same prompt again, and run at
  most two chats at a time.

## Sheets (parts, portraits, tools, sponsor badges)

Eight pictures a sheet, 4 × 2 on white, kept in `art_src/sheets/`. `tools/import_sheets.gd` cuts them and names
each one (its tables say which cell is which part or driver; "*rrggbb" is another finish of the same picture), and
also makes the title and workshop pictures. Listing the things as "top row first: …; top row second: …" with
"draw exactly these 8 things in exactly this order" is what makes Gemini keep to the list.

## Looking at screens without a window

`powershell -NoProfile -File tools/preview.ps1 race wangan kanzai_raijin kanzai_gale C:/tmp/race.png` (also
`garage <tab> <out.png> [career]` and `title <out.png>`) draws a screen to a picture with the game's own drawing
code, in its own save folder.

## Import

1. Save the Gemini picture (PNG, or the JPEG the browser downloads).
2. `godot --headless --path . -s tools/import_art.gd -- --in <picture.png> --out res://art/cars/<model_id>`
   (finds the pixel pitch — fractional is fine, e.g. 9.3 — reads each art pixel at its centre, removes the
   background, crops to the car, snaps colours to the 48-colour master palette, writes `detail.png` +
   shaded `body/stripe/roof.png` masks). If it says "no pixel grid found", add `--scale N` (how many
   picture pixels one art pixel is).
3. Open the project in Godot once so the PNGs are imported (nearest filtering is the project default).
4. Race: the car now draws from the art; paint, stripe and roof follow the STYLE tab.
   Backdrops: `godot --headless --path . -s tools/import_art.gd -- --kind backdrop --in <picture.png> --out res://art/venues/<venue_id>`

## What the game draws over the art

The raw Gemini pictures are kept in `art_src/` (ignored by Godot) so a model can be re-imported.
On imported art, the STYLE options are drawn by the game, placed from what it finds in the detail layer
(`src/art/car_anchors.gd`): wheels (the two big dark discs, or thin dark rings on the ground line; redrawn in the chosen style and rim colour, and
they turn), window tint (the light-blue glass pixels), wing (rear deck top), scoop (hood top), side pipes
(rocker line), zoomies (behind the front wheel), widebody flares and the drag-lite skirt. Ride height
isn't applied to art. Keep the art's wheels as clear dark tyres with a light hub so they are found.

## Places and sheets of four cars (2026-12-16)

Made with the Figma connector's image tool (`gemini-3.1-flash-image`, 1376×768), about ten a day on the free plan (it resets at
00:00 UTC). Kept in `art_src/places` and `art_src/sheets/cars*.png`; `tools/import_places.gd` imports them.
- Places read as one art pixel per screen pixel (480×270). Ask for "the bottom 40 percent is flat empty ground, where cars will be placed".
- Four cars a picture, 2 × 2 on white with the paint keys above, come out on a grid of 256 art pixels across: too fine for the pitch
  finder, so the scale is given. Check the wheels: where the finder misses them, put them in `CarAnchors.WHEELS`.
- Interiors are drawn in code. To paint one: 480×270, the windows clear, the dials where `CockpitData.dials()` says.
