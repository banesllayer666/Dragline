# Stage 9a — Art Import Pipeline Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Everything the art pass needs except the images: a Godot (no Python) pipeline that turns a Gemini picture into clean, palette-true pixel layers, and a car view that draws those layers (recoloured by the livery) when they exist.

**Spec:** spec §5 (visual style) and §15 (art pipeline) of `docs/superpowers/specs/2026-12-14-redline-garage-design.md`. Designer's calls (owner asked for autonomy; Python isn't installed): the cleanup script is a Godot script instead of Python + Pillow; Gemini is asked to paint the three paint zones in **key colours** (pure magenta = body, pure cyan = stripe, pure yellow = roof) on a flat white background, so zones become recolourable masks.

## Global Constraints
- Headless tests on synthetic images; suite green (547 at start).
- Master palette: the 24 livery colours + 24 fixed detail shades (48).
- Missing art = today's placeholder car, unchanged.

### Task 1: PixelPipeline
`src/art/pixel_pipeline.gd`: `detect_scale(img) -> int` (gcd of colour-run lengths, robust to a few noisy pixels), `downscale(img, s) -> Image` (majority colour per block), `remove_background(img, tol) -> Image` (flood from the corners), `quantize(img, palette) -> Image` (nearest colour, alpha 0/255), `MASTER_PALETTE`. Tests: a 4× upscaled synthetic sprite with noise round-trips to the original; background gone; every pixel in the palette.

### Task 2: Layer slicing and the import tool
`PixelPipeline.slice_layers(img) -> Dictionary` {"detail", "body", "stripe", "roof"} (key colours → white masks, rest → detail), `tools/import_art.gd` (`-- --in a.png --out res://art/cars/<model>`) writes the PNGs. Tests: masks match key pixels; detail has no key colours; the tool writes files.

### Task 3: CarView draws sprite layers
`ArtLibrary.car_layers(model_id) -> Dictionary` of textures (from `res://art/cars/<id>/` or an override dir for tests); CarView draws masks modulated by the livery's zone colours, then the detail layer, then wheels; falls back to the placeholder without art. Tests: with a synthetic art set the sprite path is used (draw_count, `using_sprites`), without it the placeholder.

### Task 4: Gemini briefs
`docs/art/gemini-briefs.md`: the fixed style brief and per-asset prompts (body per model with key-colour zones, wheels, wings, scoops, kits, venue backgrounds), and the import steps.
