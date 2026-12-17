class_name TheList
extends RefCounted
## The List: everybody who races in a region as one ladder, the strongest on top. Who is crossed out and since when, who is next
## and what they ask, who waits in the regions you haven't got to. It only reads the career (WorldState.crossed is written when a
## driver is beaten); a race against somebody on it goes by the same rules as at the meet.

## region -> what the one on top says before you beat them and after, and what people tell of them before you get there.
const BOSSES := {
	"harlan": {"before": "The trophy shelf is full. I can move things closer together.", "after": "Good. The shelf needed dusting anyway.", "hint": ""},
	"sundown": {"before": "I don't hold grudges. I put slicks on them.", "after": "That makes two grudges. This one has your name on it.", "hint": "The one on top still has a grudge. Nobody remembers about what."},
	"minato": {"before": "The bay is deep. So is my lead.", "after": "The tide goes out. They tell me it comes back.", "hint": "Nobody has seen her brake lights. She says they work."},
	"alpenfeld": {"before": "Everybody wants to beat me. Please form a line.", "after": "You waited in line. I respect that. I don't like it.", "hint": "There is a line of people who want to beat the one on top. It doesn't move."},
	"puerto": {"before": "Be kind to an old lady, child. Bring something quick.", "after": "Fifty years without losing. It was getting dull.", "hint": "The one on top is seventy. Nobody has dared to tell her to slow down."},
	"karsk": {"before": "I give the orders here. Yours is to finish second.", "after": "You did not follow orders. Well done. Dismissed.", "hint": "They call the one on top the Colonel. Nobody laughs."},
	"finals": {"before": "", "after": "", "hint": "The best of every region, all in one night."},
	"under": {"before": "Everything down here is mine. You are only visiting.", "after": "Keep the win. I'll put it on your bill.", "hint": ""},
}
## How somebody got crossed out: in a race, in one without clocks, or they drive for you now.
const HOW: PackedStringArray = ["", "no_clocks", "signed"]


## The regions on it, in the order of the career; the place under the town only for who has been told of it.
static func pages(c: Career) -> PackedStringArray:
	return WorldState.ORDER + (PackedStringArray([WorldState.HIDDEN]) if c.world.found_under else PackedStringArray())


## You haven't got there: who they are stays under a cloth.
static func covered(c: Career, region: String) -> bool:
	return region != WorldState.HIDDEN and not c.world.is_unlocked(region)


## Everybody's id, the strongest first.
static func ids(c: Career, region: String) -> Array:
	var out: Array = []
	if region == "finals":  # the champions, the furthest region's first, and the one who was let in besides them
		out = AiProfile.finals_field().map(func(p): return p.id)
		var last: String = out.pop_back()
		out.reverse()
		out.append(last)
		return out
	out = c.world.ladder(region).filter(func(id): return id != WorldState.PLAYER)
	if out.is_empty():
		out = AiProfile.for_region(region).map(func(p): return p.id)
		out.reverse()
	return out


## The one on top, "" in the finals: there they all are.
static func boss(region: String) -> String:
	var all := AiProfile.for_region(region) if region != "finals" else ([] as Array[AiProfile])
	return all[-1].id if not all.is_empty() else ""


## Who you have to beat next: the weakest of those who are left, "" when nobody is.
static func next(c: Career, region: String) -> String:
	if region == "finals" or covered(c, region):
		return ""
	var left := c.world.left_in(region)
	return left[0] if not left.is_empty() else ""


## In the finals they are crossed out all at once.
static func beaten(c: Career, region: String, id: String) -> bool:
	return c.world.won if region == "finals" else c.world.has_beaten(id)


## [{"id", "place" (on the ladder; 0 in the finals, where nobody has one), "beaten", "next"}, ...], the strongest first.
static func people(c: Career, region: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var up := next(c, region)
	for id in ids(c, region):
		var place := c.world.ladder(region).find(id) + 1 if region != WorldState.HIDDEN else out.size() + 1  # nobody keeps a ladder down there
		out.append({"id": id, "place": place, "beaten": beaten(c, region, id), "next": id == up})
	return out


# --- crossed out ----------------------------------------------------------------------------------------------

## What to write on the photo of somebody you beat just now (WorldState.beat).
static func tonight(c: Career, id: String) -> Dictionary:
	return _won_on(c.records.races, id, c.day, 1) if not _won_on(c.records.races, id, c.day, 1).is_empty() else {"day": c.day, "et": 0.0, "finish": 0.0, "how": ""}


static func signed(c: Career) -> Dictionary:
	return {"day": c.day, "et": 0.0, "finish": 0.0, "how": "signed"}


## The best time of the races won against somebody on a day, {} when there weren't enough of them.
static func _won_on(races: Array, id: String, day: int, need: int) -> Dictionary:
	var n := 0
	var out := {"day": day, "et": 0.0, "finish": 0.0, "how": ""}
	for r in races:
		if int(r.day) != day or r.rival != id or not r.won or not r.kind in ["heads_up", "friendly", GrudgeNight.KIND]:
			continue
		n += 1
		if r.kind == GrudgeNight.KIND:
			out.how = "no_clocks"
		elif float(r.et) > 0.0 and (out.et == 0.0 or float(r.et) < out.et):
			out.et = snappedf(float(r.et), 0.001)
			out.finish = float(r.finish)
	return out if n >= need else {}


## A career from before the List was kept: the races it remembers say when. Who isn't in them stays crossed out without a day.
static func fill_in(c: Career) -> void:
	var races: Array = c.records.races
	for i in range(races.size() - 1, 0, -1):
		if int(races[i].day) < int(races[i - 1].day):  # a New Game+ started here: the ones before it were beaten in another career
			races = races.slice(i)
			break
	for list in c.world.beaten.values():
		for id in list:
			if c.world.crossed.has(id):
				continue
			for r in races:
				if r.rival != id or not r.won:
					continue
				var v := WorldData.venue(r.venue)
				var series: bool = r.kind == "heads_up" and v != null and v.legal and v.region != "finals"  # best of three
				var on := _won_on(races, id, int(r.day), 2 if series else 1)
				if not on.is_empty():
					c.world.crossed[id] = on
					break


## The same from a save, {} when it can't be.
static func clean(d) -> Dictionary:
	if not (d is Dictionary) or not ["day", "et", "finish"].all(func(k): return Career._num(d.get(k))) or not (d.get("how") is String) or not HOW.has(d.how) or int(d.day) < 1:
		return {}
	return {"day": int(d.day), "et": clampf(float(d.et), 0.0, 100.0), "finish": clampf(float(d.finish), 0.0, 2000.0), "how": d.how}


## "Day 12, 7.234 s, 201 m"
static func crossed_text(c: Career, id: String) -> String:
	var on: Dictionary = c.world.crossed.get(id, {})
	if not c.contract(id).is_empty():
		return "On your team"
	if on.is_empty():
		return "Beaten"
	if on.how == "signed":
		return "Day %d, signed" % on.day
	if on.et > 0.0 and on.finish > 0.0:
		return "Day %d, %.3f s, %d m" % [on.day, on.et, roundi(on.finish)]
	return "Day %d, no clocks" % on.day if on.how == "no_clocks" else "Day %d" % on.day


# --- where you can race them ------------------------------------------------------------------------------------

## Where somebody spends their nights ("" in the finals: they are there for one).
static func home(id: String) -> String:
	var p := AiProfile.get_profile(id)
	for v in WorldData.venues_in(p.region if p.region != "" else "harlan"):
		if WorldData.crew(v.id).has(id):
			return v.id
	return ""


static func is_at(c: Career, id: String, venue: String) -> bool:
	var v := WorldData.venue(venue)
	if v == null:
		return false
	return AiProfile.finals_field().any(func(p): return p.id == id) if v.region == "finals" else c.world.present_at(venue).has(id)


## The best place to race them of those you could choose at the meet, "" when they are at none. `here`: the region you are in, or
## the one under it; `now`: the place you have chosen already.
static func place_for(c: Career, id: String, here: String, now := "") -> String:
	var there := WorldData.venues_in(here).filter(func(v): return c.world.is_open(v.id) and is_at(c, id, v.id))
	var strips := there.filter(func(v): return v.legal)
	var streets := there.filter(func(v): return not v.legal)
	if not strips.is_empty() and not c.conditions.wet and (here == "finals" or c.world.targets_at(strips[0].id, c.team_ids()).has(id)):
		return strips[0].id  # for their place on the ladder
	for v in streets:
		if v.id == now:
			return now
	for v in streets:
		if v.id == home(id):
			return v.id
	return streets[0].id if not streets.is_empty() else (strips[0].id if not strips.is_empty() else "")


## Why you can't race them at this place now, or "": the List shows people who aren't in front of you.
static func why_not(c: Career, id: String, here: String, venue: String) -> String:
	if c == null:
		return ""
	var p := AiProfile.get_profile(id)
	var region := p.region if p.region != "" else "harlan"
	if not c.contract(id).is_empty():
		return "%s drives for you." % p.display_name
	if not is_at(c, id, venue):
		if region == WorldState.HIDDEN and here != region:
			return "They only race under the town, after midnight."
		if region != here:
			return "They race in %s. Take the highway from town." % WorldData.region(region).display_name
		var shut := c.world.closed_text(home(id))
		return shut + "." if shut != "" else "%s isn't at %s." % [p.display_name, WorldData.venue(venue).display_name if WorldData.venue(venue) != null else "?"]
	return "" if c.can_race_now() else "Nobody races before midnight."


# --- in words -----------------------------------------------------------------------------------------------------

## What somebody asks of you, as the race is tonight.
static func wants(c: Career, id: String, here: String, now := "") -> String:
	var at := place_for(c, id, here, now)
	if at == "":
		return why_not(c, id, here, now)
	var v := WorldData.venue(at)
	if v.legal and c.conditions.wet:
		return "Waits at %s. The rain has closed it tonight." % v.display_name
	var kind := RaceTerms.kind_against(c, v, id)
	var fee := Career.fmt_money(RaceTerms.entry(kind, v))
	var pot := Career.fmt_money(RaceTerms.pot(c, kind, v, id))
	if kind == "friendly":
		return "Wants a friendly run at %s. No entry, and %s from each of you for the winner." % [v.display_name, pot]
	if v.legal and v.region != "finals":
		return "Wants best of three at %s. Entry %s, and %s from each of you for the winner." % [v.display_name, fee, pot]
	return "Wants one race at %s. Entry %s, and %s from each of you for the winner." % [v.display_name, fee, pot]


const AT_THE_LIGHTS: PackedStringArray = ["", "half asleep", "fair", "sharp", "very sharp", "like a machine"]


## How quick they are, as far as people know: what their card says too. `hp`: what people guess.
static func speed(c: Career, id: String, hp: int) -> String:
	var p := AiProfile.get_profile(id)
	if c.difficulty == Legend.DIFFICULTY:
		return "Their car matches yours and leaves you %.2f s." % Legend.margin(p, p.region if p.region != "" else "harlan", c.round_no)
	return "About %d hp. At the lights: %s." % [hp, AT_THE_LIGHTS[clampi(p.skill, 1, 5)]]
