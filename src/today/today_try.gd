class_name TodayTry
extends RefCounted
## Today's run on the race screen: lines the car of the day up, races the ghost you chose, writes the try down and says how it
## went. The race itself is an ordinary run alone (race.gd).

var day := -1
## How the last try went, with the way on. Null while you drive.
var card: TodayCard = null
var _race: Node


func _init(race: Node) -> void:
	_race = race
	day = Session.today_day()


func tries_left() -> int:
	return TodayBook.mine().tries_left(day)


## Which try this is, 1..3.
func number() -> int:
	return TodayBook.mine().tries(day).size()


## The ghosts there are to race: the house's, and the friend just ahead of you when the server sent one.
static func pool(p_day: int) -> Array:
	var out: Array = TodaysRun.house(p_day).duplicate()
	if Net.state == Net.State.ONLINE and Net.day_ghost.get("day") == p_day and not Net.day_ghost.run.is_empty():
		out.append(Net.day_ghost.run)
	return out


static func ghost_for(p_day: int) -> Dictionary:
	var book := TodayBook.mine()
	return NextGhost.choose(book.against, book.best(p_day), pool(p_day))


## The car rolls up and the try is used. Null when there is none left.
func line_up(seed: int) -> DragRun:
	if not TodayBook.mine().begin_try(day):
		return null
	close_card()
	var run := DragRun.new(TodaysRun.spec(day), ChristmasTree.TreeType.PRO, seed)
	run.finish_m = TodaysRun.plan(day).finish_m
	Session.ghost = ghost_for(day)
	return run


## Over the strip while you line up and drive.
func words() -> String:
	var g := Session.ghost
	if g.is_empty():
		return "Try %d of %d" % [number(), TodaysRun.TRIES]
	return "Try %d of %d. %s" % [number(), TodaysRun.TRIES, against(g)]


static func against(g: Dictionary) -> String:
	return "You race your best run: %.3f s" % float(g.et) if g.name == "You" else "You race %s: %.3f s" % [g.name, float(g.et)]


## Why a finished run has no time, for the book ("" = it has one).
static func fault(run: DragRun) -> String:
	if run.timeslip != null and run.timeslip.has_left() and Ghost.from_green_s(run) < 0.0:
		return "red"
	if run.timeslip == null or not run.timeslip.is_complete():
		return "rolled" if run.timeslip == null else "none"
	return ""


func finished(run: DragRun) -> void:
	var book := TodayBook.mine()
	var why := fault(run)
	var had := book.trophies
	var g := Ghost.of(run, Session.livery) if why == "" else {}
	var is_best := book.end_try(day, g, why)
	if is_best and Net.state == Net.State.ONLINE:
		Net.post_day(day)
		Net.ask_day(day)
	var lines: Array = []
	if why != "":
		lines.append([("%s. This try has no time." % TodayBook.WHY[why]), PixelSkin.C_BAD])
	elif is_best:
		lines.append(["Your best time today.", PixelSkin.C_GO])
	else:
		lines.append(["Your best today is still %.3f s." % book.best_et(day), PixelSkin.C_TEXT])
	lines.append_array(ghost_lines(Session.ghost, float(g.et) if why == "" else 0.0, ghost_for(day) if tries_left() > 0 else {}))
	if book.trophies > had:
		lines.append(["Seven days with a time: a trophy for you.", PixelSkin.C_ACCENT])
	close_card()
	card = TodayCard.open(_race._ui, "%.3f s" % float(g.et) if why == "" else "Without a time", "Try %d of %d" % [number(), TodaysRun.TRIES], lines)
	card.add_buttons(_race.restart if tries_left() > 0 else Callable(), _race.go_to_garage)


## How it went against `g`, and who comes `next`: lines for a card. No time (0): only the second.
static func ghost_lines(g: Dictionary, et: float, next: Dictionary) -> Array:
	var out := []
	if et > 0.0 and not g.is_empty():
		var gap := float(g.et) - et
		out.append([told(g, gap), PixelSkin.C_GO if gap > 0.0 else PixelSkin.C_TEXT])
	if not next.is_empty():
		out.append(["Next time you race your best run: %.3f s." % float(next.et) if next.name == "You" else "Next time you race %s: %.3f s." % [next.name, float(next.et)], PixelSkin.C_TEXT])
	return out


## Who was quicker from the start line to the finish, and by how much.
static func told(g: Dictionary, gap: float) -> String:
	if g.name == "You":
		return "Quicker than your best run by %.3f s." % gap if gap > 0.0 else "Slower than your best run by %.3f s." % -gap
	return "You beat %s by %.3f s." % [g.name, gap] if gap > 0.0 else "%s was quicker by %.3f s." % [g.name, -gap]


func close_card() -> void:
	if card != null:
		card.queue_free()
		card = null
