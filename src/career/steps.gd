class_name Steps
extends RefCounted
## A new career shows things one step at a time, so that a new player isn't given everything at once. A careers that was
## started before this, and anybody who ticks "Show everything from the start" in Settings, has all of it from day 1.
##   day 1: jobs, the shop, test drives, one against one
##   "win" (the first race won): bracket, used cars, junkyard, dealership
##   "street" (a street is open): street events, grudge night, choosing the lane
##   "four" (four drivers beaten): dial-in, qualifying, main event, sponsors, staff, drivers
##   "region" (the second region open): cooling, driveshaft, wheels, electronics, Road Week

## Off in the test suite: its careers have everything.
static var enabled := true

const ORDER: PackedStringArray = ["win", "street", "four", "region"]
## What is new when a step opens, in a line.
const NEWS := {
	"win": "New: brackets at the strip, and the used car lot, the junkyard and the dealership in town.",
	"street": "New: the street. 8-wide races, grudge night on Thursdays, and you choose your lane.",
	"four": "New: dial-in brackets, Friday qualifying for the main event, and sponsors, staff and drivers at the diner.",
	"region": "New: cooling, driveshaft, wheels and electronics in the shop, and Road Week at the diner.",
}
## Where something waits for its step, in a few words.
const LATER := {
	"win": "Opens after your first win",
	"street": "Opens when a street is open to you",
	"four": "Opens when you have beaten four drivers",
	"region": "Opens in the second region",
}
## What each step opens: places, windows, kinds of race, part slots.
const OPENS := {
	"win": ["bracket", "car_lot", "junkyard", "dealership"],
	"street": ["wide", "grudge", "lanes"],
	"four": ["dial_in", "qualifying", "main_event", "sponsors", "staff", "drivers"],
	"region": ["cooling", "driveshaft", "wheels", "electronics", "roadweek"],
}


## Whether a step is open in this career.
static func open(c: Career, step: String) -> bool:
	if c == null or not c.steps or Settings.show_all:
		return true
	match step:
		"win":
			return c.records.wins() > 0 or not c.world.beaten.is_empty()
		"street":
			return c.world.unlocked.size() > 1 or WorldData.venues_in("harlan").any(func(v): return not v.legal and c.world.is_open(v.id))
		"four":
			var n := 0
			for list in c.world.beaten.values():
				n += list.size()
			return n >= 4 or c.world.unlocked.size() > 1
		"region":
			return c.world.unlocked.size() > 1
	return true


## The step a thing waits for ("" = none: it is there from the start).
static func step_of(thing: String) -> String:
	for s in OPENS:
		if OPENS[s].has(thing):
			return s
	return ""


## Whether a thing (a place, window, kind of race or part slot) is there for you now.
static func has(c: Career, thing: String) -> bool:
	var s := step_of(thing)
	return s == "" or open(c, s)


## Why it isn't there yet, or "".
static func later(c: Career, thing: String) -> String:
	return "" if has(c, thing) else LATER[step_of(thing)]


## Steps that opened since this was last asked, oldest first; they are told once.
static func fresh(c: Career) -> Array:
	var out := []
	if c == null or not c.steps:
		return out
	for s in ORDER:
		if not c.steps_told.has(s) and open(c, s):
			c.steps_told.append(s)
			if not Settings.show_all:
				out.append(s)
	return out
