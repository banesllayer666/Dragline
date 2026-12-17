class_name WorkOrders
extends RefCounted
## Paid work besides finding faults: routine service, fitting what a customer brings, towing wrecks in and restorations
## that take days. An order: {"id", "kind", "who", "text", "hours" (with the right tool), "done", "pay", "due_day",
## "tool", "accepted", "part"}.

const OFFERS := 2
const BAY := 2

## kind -> due in days, lowest and highest reputation it adds.
const KINDS := {
	"service": {"days": 2, "rep": 1, "title": "Routine service"},
	"fit": {"days": 4, "rep": 1, "title": "Fit a part"},
	"tow": {"days": 1, "rep": 0, "title": "Tow a wreck in"},
	"restore": {"days": 9, "rep": 4, "title": "Restoration"},
}
const SERVICES := ["Oil, filters and plugs on the family car", "New brake pads before the holidays", "A noise that only happens on Tuesdays",
	"Full check before a long trip", "Hoses, belts and coolant", "Make the delivery van start in the cold"]
const TOWS := ["A pickup in a ditch behind Mill Road", "An old sedan that died at the truck stop", "A convertible with no wheels, two farms over",
	"The sheriff wants a wreck off the highway"]


## This morning's offers; what was taken stays.
static func roll(c: Career) -> void:
	c.work = c.work.filter(func(w): return w.accepted)
	var dice := c.own_dice("work")
	for i in OFFERS:
		var kind: String = ["service", "service", "fit", "fit", "tow", "restore"][dice.randi_range(0, 5)]
		c.work.append(make(kind, c, dice))


static func make(kind: String, c: Career, dice: RandomNumberGenerator) -> Dictionary:
	var w := {"id": c.next_work_id, "kind": kind, "who": Career.CUSTOMERS[dice.randi_range(0, Career.CUSTOMERS.size() - 1)], "text": "", "hours": 1.0,
		"done": 0.0, "pay": 0, "due_day": c.day + int(KINDS[kind].days), "tool": "", "accepted": false, "part": ""}
	c.next_work_id += 1
	match kind:
		"service":
			w.text = SERVICES[dice.randi_range(0, SERVICES.size() - 1)]
			w.hours = dice.randi_range(3, 7) * 0.5
			w.pay = roundi(w.hours * dice.randi_range(36, 50) / 5.0) * 5
		"fit":
			var pool := PartCatalog.all().filter(func(p): return p.price > 0 and p.install_hours >= 2.0 and p.slot != "frame")  # days of welding: no customer waits that long
			var p: Part = pool[dice.randi_range(0, pool.size() - 1)]
			w.part = p.id
			w.text = "Brings a %s and wants it on the car" % p.display_name
			w.hours = p.install_hours
			w.tool = p.required_tool
			w.pay = roundi((40 + w.hours * dice.randi_range(28, 40)) / 10.0) * 10
		"tow":
			w.text = TOWS[dice.randi_range(0, TOWS.size() - 1)]
			w.hours = 2.0
			w.pay = dice.randi_range(14, 24) * 5
		"restore":
			var old := CarCatalog.all().filter(func(m): return m.category in ["Classic", "Muscle"])
			w.text = "A %s, rusty but complete. Make it new" % old[dice.randi_range(0, old.size() - 1)].display_name
			w.hours = float(dice.randi_range(16, 26))
			w.tool = "welder"
			w.pay = roundi((200 + w.hours * dice.randi_range(30, 42)) / 50.0) * 50
	w.pay = roundi(int(w.pay) * float(Career.WORK_MULT.get(WorldData.region(c.world.region).number, 1.0)) / 5.0) * 5
	return w


## × the hours without the right tool.
static func slowdown(c: Career, w: Dictionary) -> float:
	return 1.0 if w.tool == "" or c.has_tool(w.tool) else Career.NO_TOOL_FACTOR


static func hours_left(c: Career, w: Dictionary) -> float:
	return maxf(0.0, float(w.hours) - float(w.done)) * slowdown(c, w)


static func is_done(w: Dictionary) -> bool:
	return float(w.done) >= float(w.hours) - 1e-3


static func find(c: Career, id: int) -> Dictionary:
	for w in c.work:
		if int(w.id) == id:
			return w
	return {}


static func accept(c: Career, id: int) -> String:
	var w := find(c, id)
	if w.is_empty():
		return "No such job"
	if w.accepted:
		return ""
	if c.work.filter(func(x): return x.accepted).size() >= BAY:
		return "You have two of these already - finish one first"
	w.accepted = true
	return ""


## Gives a job back: people talk.
static func give_up(c: Career, id: int) -> String:
	var w := find(c, id)
	if w.is_empty() or not w.accepted:
		return "No such job"
	c.work.erase(w)
	c.reputation = maxi(0, c.reputation - 1)
	return "You gave the job back. Reputation -1."


## Works on it for as long as today allows. Finished work is paid at once.
static func work(c: Career, id: int) -> String:
	var w := find(c, id)
	if w.is_empty() or not w.accepted:
		return "No such job"
	var need := hours_left(c, w)
	var now := minf(need, c.hours_left)
	if now <= 0.0 or not c.use_hours(now):
		return "Not enough hours left today"
	w.done = float(w.done) + now / slowdown(c, w)
	if not is_done(w):
		return "%.1f h done today, %.1f h to go" % [now, hours_left(c, w)]
	c.work.erase(w)
	c.earn(int(w.pay), "%s paid for the work" % w.who)
	Session.challenge_news.append_array(Challenges.customer_paid(c, int(w.pay)))
	c.reputation = mini(100, c.reputation + int(KINDS[w.kind].rep))
	var extra := ""
	if w.kind == "tow":
		# What falls off a wreck belongs to whoever tows it, now and then.
		var dice := c.own_dice("tow %d" % id)
		var pool := c._market_parts()
		if dice.randf() < 0.3 and not pool.is_empty():
			var p: Part = pool[dice.randi_range(0, pool.size() - 1)]
			c.inventory.append(Career.make_item(p.id, float(dice.randi_range(50, 80)), ""))
			extra = " You kept a used %s from it." % p.display_name
	return "Paid %s.%s" % [Career.fmt_money(int(w.pay)), extra]


## The day is over: late work is lost.
static func end_day(c: Career) -> void:
	for w in c.work.duplicate():
		if w.accepted and int(w.due_day) <= c.day:
			c.work.erase(w)
			c.reputation = maxi(0, c.reputation - 1)
			c._log("Job lost: %s waited long enough" % w.who, 0)


static func clean(list) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for w in list if list is Array else []:
		if not (w is Dictionary) or not KINDS.has(w.get("kind")) or not (w.get("who") is String) or not (w.get("text") is String) or not (w.get("accepted") is bool):
			continue
		if not ["id", "hours", "done", "pay", "due_day"].all(func(k): return Career._num(w.get(k))):
			continue
		out.append({"id": int(w.id), "kind": w.kind, "who": w.who, "text": w.text, "hours": clampf(float(w.hours), 0.5, 60.0), "done": maxf(0.0, float(w.done)),
			"pay": clampi(int(w.pay), 0, 5000), "due_day": int(w.due_day), "tool": w.tool if Career.TOOLS.has(w.get("tool")) else "", "accepted": w.accepted,
			"part": w.part if w.get("part") is String else ""})
	return out
