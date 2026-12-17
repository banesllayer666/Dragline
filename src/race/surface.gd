class_name Surface
extends RefCounted
## What a venue's strip is made of: the colours of its road, verge, lines and fence, and what stands
## along it. Legal strips get concrete walls and painted lines; street spots are rougher.

## road, seam (dark joints and patches), verge, line, post; edge: "wall", "rail", "fence" or "kerb".
const PLAIN := {"road": "34343e", "seam": "2a2a32", "verge": "2f4a2a", "line": "d8d8d8", "post": "8a8f9e", "edge": "fence"}
const BY_VENUE := {
	"test_road": {"road": "54565a", "seam": "44464a", "verge": "52703c", "line": "d8d8d0", "post": "8a8f86", "edge": "none"},
	"harlan_dragway": {"road": "3a3a44", "seam": "2e2e38", "verge": "2f4a2a", "line": "e8e8e8", "post": "9aa0b0", "edge": "wall"},
	"mill_road": {"road": "32333a", "seam": "282930", "verge": "24381f", "line": "8a8560", "post": "6a5040", "edge": "fence"},
	"truck_stop": {"road": "38363a", "seam": "2c2a2e", "verge": "3a3630", "line": "a89040", "post": "8a8f9e", "edge": "kerb"},
	"quarry_road": {"road": "46423c", "seam": "38342e", "verge": "5a5446", "line": "7a7464", "post": "8a7050", "edge": "fence"},
	"county_fair": {"road": "3c3832", "seam": "302c28", "verge": "35491f", "line": "8a8468", "post": "c8b48a", "edge": "fence"},
	"sundown_speedway": {"road": "423c40", "seam": "342f34", "verge": "7a4a30", "line": "e8e0d0", "post": "b0a498", "edge": "wall"},
	"dry_lake": {"road": "8a6a4e", "seam": "765840", "verge": "96745a", "line": "c8a884", "post": "6a5040", "edge": "none"},
	"route9": {"road": "3a363a", "seam": "2e2a2e", "verge": "5c4032", "line": "c8a040", "post": "8a8f9e", "edge": "rail"},
	"ghost_town": {"road": "6e5240", "seam": "5c4434", "verge": "7c5c44", "line": "a88868", "post": "5a4030", "edge": "fence"},
	"canyon_dam": {"road": "4c4a4c", "seam": "3e3c40", "verge": "6a6260", "line": "d8c060", "post": "a8a098", "edge": "wall"},
	"bayside": {"road": "363c48", "seam": "2a303a", "verge": "2a4450", "line": "e8e8f0", "post": "90a4b8", "edge": "wall"},
	"wangan": {"road": "30343e", "seam": "262a32", "verge": "3a4250", "line": "e0e0e8", "post": "90a0b4", "edge": "rail"},
	"container_yard": {"road": "3e4044", "seam": "323438", "verge": "4a4a4c", "line": "c8a030", "post": "c06a30", "edge": "kerb"},
	"neon_row": {"road": "2a2a3a", "seam": "20202e", "verge": "3c3a50", "line": "a0a0c0", "post": "6a6a90", "edge": "kerb"},
	"harbour_bridge": {"road": "32343e", "seam": "282a34", "verge": "444a58", "line": "e0e0e8", "post": "a05048", "edge": "rail"},
	"alpenfeld_airfield": {"road": "3c4248", "seam": "30363c", "verge": "2c4038", "line": "e8f0f0", "post": "a0b0b8", "edge": "wall"},
	"pass_road": {"road": "363a42", "seam": "2c3036", "verge": "a8b4c0", "line": "d8dce0", "post": "8a94a0", "edge": "rail"},
	"old_runway": {"road": "484c4c", "seam": "363a3a", "verge": "34442c", "line": "8a9088", "post": "6a6e68", "edge": "none"},
	"gallery_road": {"road": "343840", "seam": "2a2e36", "verge": "6a727c", "line": "d8d8d0", "post": "98a0a8", "edge": "wall"},
	"ski_village": {"road": "3e444c", "seam": "343a42", "verge": "c0ccd8", "line": "b8c0c8", "post": "8a5a3a", "edge": "fence"},
	"sol_dragway": {"road": "3c3a3e", "seam": "302e32", "verge": "8a7448", "line": "f0e8d0", "post": "c8a060", "edge": "wall"},
	"old_malecon": {"road": "46403e", "seam": "383230", "verge": "6a5a4c", "line": "b8a888", "post": "9a8a74", "edge": "kerb"},
	"cane_road": {"road": "4a4034", "seam": "3c342a", "verge": "34501f", "line": "8a8058", "post": "7a6040", "edge": "fence"},
	"volcano_road": {"road": "2e2a2e", "seam": "221e22", "verge": "3a2622", "line": "c86a3a", "post": "6a5a58", "edge": "rail"},
	"karsk_proving": {"road": "40464e", "seam": "343a42", "verge": "b8c4d4", "line": "f0a030", "post": "d86a28", "edge": "wall"},
	"refinery_row": {"road": "3a3c42", "seam": "2e3036", "verge": "8a929e", "line": "c8a040", "post": "8a8f9e", "edge": "rail"},
	"frozen_river": {"road": "5c7488", "seam": "4c6478", "verge": "c0d0e0", "line": "a8c4d8", "post": "6a5040", "edge": "fence"},
	"rail_yard": {"road": "3e3c3e", "seam": "302e30", "verge": "9aa4b0", "line": "b8b0a0", "post": "6a4a3a", "edge": "fence"},
	"storm_drain": {"road": "3c4448", "seam": "30383c", "verge": "2a3c40", "line": "8aa0a0", "post": "7a7a74", "edge": "wall"},
	"long_tunnel": {"road": "34383e", "seam": "2a2e34", "verge": "3c444c", "line": "e0e0d8", "post": "8a949e", "edge": "wall"},
	"finals_raceway": {"road": "34343c", "seam": "28282e", "verge": "26243a", "line": "f0f0f0", "post": "c8a840", "edge": "wall"},
}


static func of(venue_id: String) -> Dictionary:
	return BY_VENUE.get(venue_id, PLAIN)


## A road tile (64×32), the same every time: speckled tarmac with a few patches and joints.
static func road_tile(venue_id: String) -> ImageTexture:
	var s := of(venue_id)
	var road := Color(s.road)
	var seam := Color(s.seam)
	var rng := RandomNumberGenerator.new()
	rng.seed = venue_id.hash()
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	img.fill(road)
	for i in 120:
		img.set_pixel(rng.randi_range(0, 63), rng.randi_range(0, 31), road.lightened(0.07) if i % 2 else seam)
	for i in 3:
		var at := Vector2i(rng.randi_range(0, 50), rng.randi_range(0, 29))
		img.fill_rect(Rect2i(at, Vector2i(rng.randi_range(5, 13), rng.randi_range(1, 2))), seam)
	return ImageTexture.create_from_image(img)
