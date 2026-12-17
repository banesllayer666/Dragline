class_name RaceTerms
extends RefCounted
## What a race costs and pays tonight, in one place, so every card, button and bill says the same.


## The kind of race between you and a driver at a venue: a call-out for their place on the ladder (also on the street and
## in the finals), or a friendly run when a strip's ladder doesn't put you next to each other.
static func kind_against(c: Career, v: Venue, rival: String) -> String:
	if c == null or v == null or not v.legal or v.region == "finals":
		return "heads_up"
	return "heads_up" if c.world.targets_at(v.id, c.team_ids()).has(rival) else "friendly"


static func entry(kind: String, v: Venue) -> int:
	return roundi(int(Career.ENTRY.get(kind, 0)) * Career.venue_mult(v.id if v != null else ""))


## Prize for a place, with tonight's bonus.
static func prize(c: Career, kind: String, v: Venue, place := 1, rival := "") -> int:
	var mult := Career.venue_mult(v.id if v != null else "")
	if c != null:
		mult = minf(Career.MULT_MAX, mult * c.purse_mult)
	return roundi(Career.payout(kind, place, RaceEvent.MAX_ENTRANTS if kind in ["wide", "bracket", "dial_in", "main_event", "cash_days"] else 2, v != null and (Career.is_ladder(v.id) or (c != null and c.pays_well(v.id, rival)))) * mult)


## The most a driver puts on a race against you: who loses often bets little.
static func bet_limit(p: AiProfile) -> int:
	return [0, 250, 500, 1000, 2000, 2000][clampi(p.skill, 1, 5)]
