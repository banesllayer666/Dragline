extends GutTest
## Regression tests for the stage-7a final review findings.

const GARAGE := "res://src/garage/garage.tscn"


func before_each():
	Session.start_career("normal", 1)
	Session.career.conditions.wet = false


func after_each():
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _garage() -> Node:
	var g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(_p): pass
	return g


func _raid(c: Career) -> void:
	c.pending_raid = {"venue": "mill_road"}
	c.night = {"kind": "wide", "venue": "mill_road", "opponent": "", "mult": 1.0}


# 1: a pending raid must be dealt with first
func test_rest_refused_while_raided():
	var c := Session.career
	_raid(c)
	var g := _garage()
	g.rest()
	assert_eq(c.day, 1, "no resting away the police")
	assert_false(c.pending_raid.is_empty())
	assert_eq(c.start_night("bracket", "harlan_dragway"), "Deal with the police first")


# 2: prices shown match what's charged in the region
func test_race_tab_prices_scale_with_region():
	Session.career.world.unlocked.append("alpenfeld")
	Session.career.money = 50000
	Session.career.travel("alpenfeld")
	var text := "\n".join(_garage().race_lines())
	assert_true(text.contains("Bracket entry %s (win $4,500)" % Career.fmt_money(roundi(Career.ENTRY.bracket * 3.0))), text)


# 3: ladders and finals by real strength
func test_ladder_and_finals_by_strength():
	var minato := AiProfile.for_region("minato")
	assert_eq(minato[-1].id, "mei_tanabe", "the Bay-side champion is Minato's #1")
	assert_has(AiProfile.finals_field().map(func(p): return p.id), "mei_tanabe")
	var harlan := AiProfile.for_region("harlan").map(func(p): return p.id)
	assert_eq(harlan, ["rookie", "regular", "wildcard", "sharp", "hothead", "veteran", "pro", "champ"])
	assert_eq(AiProfile.for_region("sundown")[-1].id, "ivy_santos")
	assert_eq(AiProfile.for_region("alpenfeld")[-1].id, "viktor_hale")


# 4: later regions' bosses are quicker than Harlan's
func test_bosses_get_quicker():
	var best := {}
	for r in ["harlan", "sundown", "minato", "alpenfeld"]:
		var boss: AiProfile = AiProfile.for_region(r)[-1]
		best[r] = BotDriver.run_quarter(CarSim.new(boss.build().to_spec()), BotDriver.new(boss.nos_from_gear)).et
	gut.p("boss ETs: %s" % str(best))
	assert_lt(best.sundown, best.harlan + 0.05, "Sundown's boss at least matches Ren")
	assert_lt(best.minato, best.sundown)
	assert_lt(best.alpenfeld, best.minato)


# 5: the chosen venue survives going racing
func test_venue_kept_between_scenes():
	var g := _garage()
	g.select_venue("mill_road")
	assert_eq(_garage().current_venue().id, "mill_road")
