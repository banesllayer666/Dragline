class_name Career
extends RefCounted
## A career: money (with a ledger), days with garage hours, weekly bills, a loan, owned parts and
## tools, and the difficulty (Normal can always climb back; Hardcore ends when bills can't be met).
## All randomness goes through `rng`, saved with the career, so a day replays the same.

const START_MONEY := 4000
const HOURS_PER_DAY := 10.0
const RENT := 350
const UTILITIES := 60
const LOAN_STEP := 500
const LOAN_LIMIT := {"normal": 8000, "hardcore": 4000}
const LOAN_INTEREST := 0.02
const LOAN_PAYMENT := 0.10
const LOAN_MIN_PAYMENT := 50
const WEEKDAYS: PackedStringArray = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
const TOOLS := {"lift": 2500, "welder": 1500, "engine_hoist": 1000, "dyno": 5000}
const LEDGER_KEEP := 200
const USED_OFFERS := 4
const USED_PRICE_MIN := 0.45
const USED_PRICE_MAX := 0.65
const USED_FAULT_CHANCE := 0.25
const SELL_RATE := 0.4
const JUNK_OFFERS := 4
## Junkyard prices, × the part's new price in its line.
const JUNK_PRICE_MIN := 0.10
const JUNK_PRICE_MAX := 0.35
const JUNK_FAULT_CHANCE := 0.5
## A junk part costs at least this × what a dealer would pay for it.
const JUNK_OVER_RESALE := 1.15
const SCRAP_VALUE := 20
## Entry fee per kind of night (test = track rental).
const ENTRY := {"test": 40, "heads_up": 50, "bracket": 150, "wide": 300, "dial_in": 100}
## Entry fees and prize money grow with the region.
const REGION_MULT := {1: 1.0, 2: 1.5, 3: 2.0, 4: 3.0, 5: 5.0}
## Street heat added by a night there.
const HEAT_ADD := {"heads_up": 20.0, "wide": 30.0}
## start_night() result when the police show up (the night is over; pay the fine or run).
const MAX_CONTRACTS := 2
const DRIVER_SHARE := 0.3
const LOYALTY_START := 60
const LOYALTY_QUIT := 20
const RAIDED := "RAIDED"
const RAID_FINE := 400
const RAID_ESCAPE := 0.6
const IMPOUND_DAYS := 2
const STOCK_MODEL := "res://data/cars/models/vortek_stinger_gt.tres"
const JOB_OFFERS := 2
const JOB_BAY := 2
const JOB_DAYS := 2
const JOB_PART_COST := 150
const JOB_REPLACE_HOURS := 0.5
const JOB_TEST_HOURS := {"inspect": 0.5, "compression": 1.0, "multimeter": 0.5, "scan": 0.5, "dyno": 1.0}
## Labour pay range by how hard the fault is to find.
const JOB_PAY := {"inspect": [60, 110], "multimeter": [90, 140], "compression": [110, 170], "scan": [130, 200]}
const CUSTOMERS: PackedStringArray = ["Mrs. Okafor", "Dale from the diner", "Coach Briggs", "Pastor Lin",
	"the Romero twins", "Old Man Hutch", "Nadia (delivery van)", "Sheriff's nephew", "Marisol", "Teddy Vance"]

var difficulty := "normal"
var money := START_MONEY
var day := 1
var hours_left := HOURS_PER_DAY
## Work started today that runs into the next day(s): taken from tomorrow's hours.
var carry_hours := 0.0
var loan := 0
var over := false
## {"day", "text", "amount"} (amount < 0 = spent)
var ledger: Array[Dictionary] = []
var tools: Array[String] = []
## Owned parts not on the car: {"part": id, "wear": 0..100, "fault": id or ""}.
var inventory: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
## Region, unlocks, ranking ladders, street heat, impound.
var world := WorldState.create()
## Tonight's weather (rolled each morning; the forecast for the night).
var conditions := Conditions.standard()
## Today's used-parts market: {"part", "wear", "fault", "price"}.
var used_offers: Array[Dictionary] = []
## Junkyard parts today, same shape as used offers: any line, very worn, faults not told.
var junk_offers: Array[Dictionary] = []
## Customer jobs: offers and the ones in your bay. {"id", "customer", "complaint", "fault", "pay",
## "due_day", "accepted", "diagnosed", "fixed"}.
var jobs: Array[Dictionary] = []
var next_job_id := 1
## Tonight's race night once paid for: {"kind"}; {} = not racing yet.
var night := {}
## A raid waiting for the player's choice: {"venue"}.
var pending_raid := {}
## Contracted drivers: {"id", "loyalty"}; and the mechanic's reputation (0..100).
var contracts: Array[Dictionary] = []
var reputation := 0


static func create(p_difficulty: String, seed: int) -> Career:
	var c := Career.new()
	c.difficulty = p_difficulty if LOAN_LIMIT.has(p_difficulty) else "normal"
	c.rng.seed = seed
	c._start_day()
	return c


func weekday() -> String:
	return WEEKDAYS[(day - 1) % 7]


## End-of-days left before the bills are paid (0 = tonight).
func days_to_bills() -> int:
	return 6 - (day - 1) % 7


func loan_limit() -> int:
	return LOAN_LIMIT[difficulty]


## What this week's bills will be: rent, utilities and the loan payment.
func bills_due() -> int:
	return RENT + UTILITIES + salaries() + _loan_payment(loan + _interest(loan))


func can_afford(amount: int) -> bool:
	return not over and amount >= 0 and money >= amount


func spend(amount: int, text: String) -> bool:
	if not can_afford(amount):
		return false
	money -= amount
	_log(text, -amount)
	return true


func earn(amount: int, text: String) -> void:
	if amount <= 0:
		return
	money += amount
	_log(text, amount)


func use_hours(h: float) -> bool:
	if over or h < 0.0 or h > hours_left + 1e-6:
		return false
	hours_left = maxf(0.0, hours_left - h)
	return true


## Work longer than what's left today (a 12 h engine job): uses today's hours and carries the rest
## into the next mornings. Needs some hours left today to start.
func use_hours_spanning(h: float) -> bool:
	if over or h < 0.0 or hours_left <= 0.0:
		return false
	if h <= hours_left + 1e-6:
		return use_hours(h)
	carry_hours += h - hours_left
	hours_left = 0.0
	return true


func has_tool(t: String) -> bool:
	return tools.has(t)


func borrow(amount: int) -> String:
	if over:
		return "Career over"
	if amount <= 0 or amount % LOAN_STEP != 0:
		return "Borrow in steps of $%d" % LOAN_STEP
	if loan + amount > loan_limit():
		return "The bank won't lend more than $%d" % loan_limit()
	loan += amount
	money += amount
	_log("Loan", amount)
	return ""


func repay(amount: int) -> String:
	if amount <= 0 or amount > loan:
		return "You owe $%d" % loan
	if amount > money:
		return "Not enough money"
	loan -= amount
	money -= amount
	_log("Loan repaid", -amount)
	return ""


## Ends the day (the night is over): bills at the end of every 7th day, then a new day.
func end_day() -> void:
	if over:
		return
	world.decay_heat()
	if day % 7 == 0:
		_pay_bills()
	for j in jobs.duplicate():
		if j.accepted and j.due_day <= day:
			jobs.erase(j)
			_log("Job lost: %s's car went elsewhere" % j.customer, 0)
	day += 1
	var busy := minf(carry_hours, HOURS_PER_DAY)
	carry_hours -= busy
	hours_left = HOURS_PER_DAY - busy
	_start_day()


## What a new morning brings: tonight's weather (then job and market offers).
func _start_day() -> void:
	conditions = Conditions.roll_for(rng, WorldData.region(world.region), WorldData.legal_venue(world.region))
	roll_used_offers()
	roll_jobs()
	roll_junk_offers()


func _pay_bills() -> void:
	money -= RENT
	_log("Rent", -RENT)
	money -= UTILITIES
	_log("Utilities", -UTILITIES)
	for ct in contracts.duplicate():
		var p := AiProfile.get_profile(ct.id)
		if ct.loyalty < LOYALTY_QUIT:
			contracts.erase(ct)
			_log("%s quit the team" % p.display_name, 0)
			continue
		money -= p.salary
		_log("Salary: " + p.display_name, -p.salary)
	if loan > 0:
		var interest := _interest(loan)
		loan += interest
		var pay := _loan_payment(loan)
		loan -= pay
		money -= pay
		_log("Loan payment (interest $%d)" % interest, -pay)
	if money >= 0:
		return
	var deficit := -money
	if difficulty == "hardcore" and loan + deficit > loan_limit():
		over = true
		_log("Can't pay the bills - career over", 0)
		return
	loan += deficit
	money = 0
	_log("Buyout loan" if difficulty == "normal" else "Bank covered the bills", deficit)


static func _interest(balance: int) -> int:
	return roundi(balance * LOAN_INTEREST)


static func _loan_payment(balance: int) -> int:
	if balance <= 0:
		return 0
	return mini(balance, maxi(LOAN_MIN_PAYMENT, roundi(balance * LOAN_PAYMENT)))


func _log(text: String, amount: int) -> void:
	ledger.append({"day": day, "text": text, "amount": amount})
	if ledger.size() > LEDGER_KEEP:
		ledger = ledger.slice(ledger.size() - LEDGER_KEEP)


func to_dict() -> Dictionary:
	return {"difficulty": difficulty, "money": money, "day": day, "hours_left": hours_left, "carry_hours": carry_hours, "loan": loan,
		"over": over, "ledger": ledger.duplicate(true), "tools": tools.duplicate(),
		"inventory": inventory.duplicate(true), "conditions": conditions.to_dict(), "used_offers": used_offers.duplicate(true), "junk_offers": junk_offers.duplicate(true), "jobs": jobs.duplicate(true), "next_job_id": next_job_id, "night": night.duplicate(), "pending_raid": pending_raid.duplicate(), "contracts": contracts.duplicate(true), "reputation": reputation, "world": world.to_dict(), "rng_seed": str(rng.seed), "rng_state": str(rng.state)}


static func from_dict(d) -> Career:
	if not (d is Dictionary):
		return null
	for k in ["money", "day", "hours_left", "loan"]:
		if not _num(d.get(k)):
			return null
	if not (d.get("difficulty") is String) or not LOAN_LIMIT.has(d.difficulty) or not (d.get("over") is bool):
		return null
	var c := Career.new()
	c.difficulty = d.difficulty
	c.money = int(d.money)
	c.day = maxi(1, int(d.day))
	c.hours_left = clampf(float(d.hours_left), 0.0, HOURS_PER_DAY)
	c.loan = maxi(0, int(d.loan))
	if _num(d.get("carry_hours")):
		c.carry_hours = maxf(0.0, float(d.carry_hours))
	c.over = d.over
	if d.get("ledger") is Array:
		for e in d.ledger:
			if e is Dictionary and _num(e.get("day")) and e.get("text") is String and _num(e.get("amount")):
				c.ledger.append({"day": int(e.day), "text": e.text, "amount": int(e.amount)})
	if d.get("tools") is Array:
		for t in d.tools:
			if t is String and TOOLS.has(t) and not c.tools.has(t):
				c.tools.append(t)
	if d.get("inventory") is Array:
		for item in d.inventory:
			var clean := clean_item(item)
			if not clean.is_empty():
				c.inventory.append(clean)
	c.used_offers = _clean_offers(d.get("used_offers"))
	c.junk_offers = _clean_offers(d.get("junk_offers"))
	if d.get("night") is Dictionary and ENTRY.has(d.night.get("kind")):
		var n: Dictionary = d.night
		c.night = {"kind": n.kind, "venue": n.get("venue") if n.get("venue") is String else "",
			"opponent": n.get("opponent") if n.get("opponent") is String else "",
			"mult": clampf(float(n.mult), 1.0, 5.0) if _num(n.get("mult")) else 1.0}
	if _num(d.get("next_job_id")):
		c.next_job_id = maxi(1, int(d.next_job_id))
	if d.get("jobs") is Array:
		for j in d.jobs:
			var job := _clean_job(j)
			if not job.is_empty():
				c.jobs.append(job)
	if d.get("pending_raid") is Dictionary and d.pending_raid.get("venue") is String and WorldData.venue(d.pending_raid.venue) != null:
		c.pending_raid = {"venue": d.pending_raid.venue}
	if _num(d.get("reputation")):
		c.reputation = clampi(int(d.reputation), 0, 100)
	if d.get("contracts") is Array:
		for ct in d.contracts:
			if ct is Dictionary and ct.get("id") is String and AiProfile.get_profile(ct.id) != null and _num(ct.get("loyalty")) \
					and c.contracts.size() < MAX_CONTRACTS:
				c.contracts.append({"id": ct.id, "loyalty": clampi(int(ct.loyalty), 0, 100)})
	var w := WorldState.from_dict(d.get("world"))
	if w != null:
		c.world = w
	var cond := Conditions.from_dict(d.get("conditions"))
	if cond != null:
		c.conditions = cond
	if d.get("rng_seed") is String and d.get("rng_state") is String:
		c.rng.seed = d.rng_seed.to_int()
		c.rng.state = d.rng_state.to_int()
	return c


## An inventory item with a known part, wear 0..100 and a known fault of its slot (or ""), or {}.
static func clean_item(item) -> Dictionary:
	if not (item is Dictionary) or not (item.get("part") is String):
		return {}
	var part := PartCatalog.get_part(item.part)
	if part == null:
		return {}
	var wear := clampf(float(item.wear), 0.0, 100.0) if _num(item.get("wear")) else 0.0
	var fault := ""
	if item.get("fault") is String:
		var f := FaultCatalog.get_fault(item.fault)
		if f != null and f.slot == part.slot:
			fault = f.id
	return make_item(part.id, wear, fault, item.get("line"))


## A part in storage or for sale; "line" is only there when it isn't the standard one.
static func make_item(part_id: String, wear: float, fault: String, line = PartLine.STANDARD) -> Dictionary:
	var item := {"part": part_id, "wear": wear, "fault": fault}
	if PartLine.valid(line) and line != PartLine.STANDARD:
		item["line"] = line
	return item


static func _clean_offers(list) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if list is Array:
		for o in list:
			var item := clean_item(o)
			if not item.is_empty() and _num(o.get("price")):
				item.price = maxi(1, int(o.price))
				out.append(item)
	return out


static func _num(v) -> bool:
	return (v is float or v is int) and is_finite(float(v))


## 4000 -> "$4,000", -250 -> "-$250"
static func fmt_money(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-$" if n < 0 else "$") + s + out


## Four used parts for sale today: 45–65 % of the price, 30–70 % worn, a quarter with a hidden fault.
func roll_used_offers() -> void:
	used_offers.clear()
	var pool := _market_parts()
	if pool.is_empty():
		return
	for i in USED_OFFERS:
		var p: Part = pool[rng.randi_range(0, pool.size() - 1)]
		var price := roundi(p.price * rng.randf_range(USED_PRICE_MIN, USED_PRICE_MAX))
		var wear := roundf(rng.randf_range(30.0, 70.0))
		var fault := _maybe_fault(p.slot, USED_FAULT_CHANCE)
		used_offers.append({"part": p.id, "wear": wear, "fault": fault, "price": price})


## Four junkyard parts today: any line, 50–90 % worn, half with a hidden fault, 10–35 % of the new price
## (but always more than a dealer would pay, so junk can't be flipped for a profit).
func roll_junk_offers() -> void:
	junk_offers.clear()
	var pool := _market_parts()
	if pool.is_empty():
		return
	for i in JUNK_OFFERS:
		var p: Part = pool[rng.randi_range(0, pool.size() - 1)]
		var line: String = PartLine.ORDER[rng.randi_range(0, PartLine.ORDER.size() - 1)]
		var item := make_item(p.id, roundf(rng.randf_range(50.0, 90.0)), _maybe_fault(p.slot, JUNK_FAULT_CHANCE), line)
		var price := PartLine.price(p, line) * rng.randf_range(JUNK_PRICE_MIN, JUNK_PRICE_MAX)
		item.price = ceili(maxf(price, sell_value(item) * JUNK_OVER_RESALE))
		junk_offers.append(item)


## Parts with a price that fit the career's cars.
func _market_parts() -> Array[Part]:
	var pool: Array[Part] = []
	var family: String = (load(STOCK_MODEL) as CarModel).engine_family
	for p in PartCatalog.all():
		if p.price > 0 and p.fits(family):
			pool.append(p)
	return pool


## A random fault of the slot with that chance, or "".
func _maybe_fault(slot: String, chance: float) -> String:
	var faulty := rng.randf() < chance
	var options := FaultCatalog.for_slot(slot)
	if not faulty or options.is_empty():
		return ""
	return options[rng.randi_range(0, options.size() - 1)].id


## What a dealer pays for an inventory part: 40 % of the price (in its line), less for wear; stock parts scrap.
static func sell_value(item: Dictionary) -> int:
	var p := PartCatalog.get_part(item.part)
	if p == null or p.price <= 0:
		return SCRAP_VALUE
	return roundi(PartLine.price(p, item.get("line")) * SELL_RATE * (1.0 - clampf(float(item.wear), 0.0, 100.0) / 100.0))


# --- customer jobs --------------------------------------------------------------

## New offers each morning (unaccepted ones from yesterday are gone).
func roll_jobs() -> void:
	jobs = jobs.filter(func(j): return j.accepted)
	var slots: Array = (load(STOCK_MODEL) as CarModel).stock_parts.keys()
	var pool: Array[Fault] = []
	for f in FaultCatalog.all():
		if slots.has(f.slot):
			pool.append(f)
	if pool.is_empty():
		return
	for i in JOB_OFFERS:
		var f: Fault = pool[rng.randi_range(0, pool.size() - 1)]
		var pay_range: Array = JOB_PAY.get(f.test, [60, 110])
		jobs.append({"id": next_job_id, "customer": CUSTOMERS[rng.randi_range(0, CUSTOMERS.size() - 1)],
			"complaint": complaint_for(f), "fault": f.id, "pay": rng.randi_range(pay_range[0], pay_range[1]),
			"due_day": day + JOB_DAYS, "accepted": false, "diagnosed": false, "fixed": false})
		next_job_id += 1


## What the customer says is wrong (from the fault's symptoms).
static func complaint_for(f: Fault) -> String:
	var fx := f.effects
	if fx.has("misfire_frac"):
		return "Misfires at high revs"
	if fx.get("cutout", false):
		return "Cuts out under load"
	if fx.get("nos_fail", false):
		return "The nitrous doesn't work"
	if fx.has("break_part"):
		return "Heard a clunk underneath"
	if fx.has("clutch_lock_mult"):
		return "Revs flare but it won't pull"
	if fx.has("grip_mult"):
		return "Won't hook up - spins everywhere"
	return "Down on power"


func job(id: int) -> Dictionary:
	for j in jobs:
		if j.id == id:
			return j
	return {}


func accept_job(id: int) -> String:
	var j := job(id)
	if j.is_empty():
		return "No such job"
	if j.accepted:
		return ""
	if jobs.filter(func(x): return x.accepted).size() >= JOB_BAY:
		return "Bay full - finish a job first"
	j.accepted = true
	return ""


## A diagnosis test on a customer's car: your tools, so only hours.
func job_test(id: int, kind: String) -> Array[String]:
	var out: Array[String] = []
	var j := job(id)
	if j.is_empty() or not j.accepted:
		out.append("No such job")
		return out
	if not JOB_TEST_HOURS.has(kind):
		out.append("No such test")
		return out
	if kind == "dyno" and not has_tool("dyno"):
		out.append("Needs a dyno - buy one in the SHOP")
		return out
	if not use_hours(JOB_TEST_HOURS[kind]):
		out.append("Not enough hours left today")
		return out
	var f := FaultCatalog.get_fault(j.fault)
	if kind == "dyno":
		var pm := float(f.effects.get("power_mult", 1.0))
		out.append("Dyno pull: power down %d%%" % roundi((1.0 - pm) * 100.0) if pm < 1.0 else "Dyno pull: power as expected")
	elif f.test == kind:
		j.diagnosed = true
		out.append("Found: %s - %s (%s)" % [f.display_name, f.clue, f.slot])
	else:
		out.append("%s: nothing found" % kind.capitalize())
	return out


## Fits a new stock part to the customer's car ($150, 0.5 h, your money).
func job_replace(id: int, slot: String) -> String:
	var j := job(id)
	if j.is_empty() or not j.accepted:
		return "No such job"
	if not (load(STOCK_MODEL) as CarModel).stock_parts.has(slot):
		return "Nothing fitted there"
	if hours_left + 1e-6 < JOB_REPLACE_HOURS:
		return "Not enough hours left today"
	if not can_afford(JOB_PART_COST):
		return "Not enough money"
	use_hours(JOB_REPLACE_HOURS)
	spend(JOB_PART_COST, "Part for %s's car (%s)" % [j.customer, slot])
	if FaultCatalog.get_fault(j.fault).slot == slot:
		j.fixed = true
	return ""


## Hands the car back: paid (plus the right part) if it's fixed, nothing if not.
func deliver(id: int) -> String:
	var j := job(id)
	if j.is_empty() or not j.accepted:
		return "No such job"
	jobs.erase(j)
	if not j.fixed:
		_log("%s's car not fixed - unpaid" % j.customer, 0)
		return "Customer not happy - nothing paid"
	var total: int = j.pay + JOB_PART_COST
	earn(total, "%s paid for the repair" % j.customer)
	return "Paid %s" % fmt_money(total)


static func _clean_job(j) -> Dictionary:
	if not (j is Dictionary):
		return {}
	for k in ["id", "pay", "due_day"]:
		if not _num(j.get(k)):
			return {}
	for k in ["accepted", "diagnosed", "fixed"]:
		if not (j.get(k) is bool):
			return {}
	if not (j.get("customer") is String) or not (j.get("complaint") is String) or not (j.get("fault") is String):
		return {}
	if FaultCatalog.get_fault(j.fault) == null:
		return {}
	return {"id": int(j.id), "customer": j.customer, "complaint": j.complaint, "fault": j.fault,
		"pay": int(j.pay), "due_day": int(j.due_day), "accepted": j.accepted, "diagnosed": j.diagnosed, "fixed": j.fixed}


# --- race nights ----------------------------------------------------------------

## Pays tonight's entry for `kind` ("test", "heads_up", "bracket", "wide"); "" or why not.
## `venue_id` (scales entry and prizes by its region) and `opponent` (a call-out) are remembered for
## the settlement.
func start_night(kind: String, venue_id := "", opponent := "") -> String:
	if over:
		return "Career over"
	if not ENTRY.has(kind):
		return "Unknown event"
	if not pending_raid.is_empty():
		return "Deal with the police first"
	if not night.is_empty():
		return "You're already racing tonight"
	if impounded():
		return "Your car is impounded until the end of day %d" % world.impound_until
	var mult := venue_mult(venue_id)
	if not spend(roundi(ENTRY[kind] * mult), "%s entry" % kind.replace("_", "-").capitalize()):
		return "Not enough money"
	night = {"kind": kind, "venue": venue_id, "opponent": opponent, "mult": mult}
	var v := WorldData.venue(venue_id)
	if v != null and not v.legal and HEAT_ADD.has(kind) and rng.randf() < world.heat_at(v.id) / 200.0:
		pending_raid = {"venue": v.id}
		_log("Police raid at " + v.display_name, 0)
		return RAIDED
	return ""


## Prize money for finishing `place` (1 = won, 0 = left early) of `field` cars.
static func payout(kind: String, place: int, field: int) -> int:
	if place < 1:
		return 0
	match kind:
		"heads_up":
			return 250 if place == 1 else 0
		"bracket":
			return [0, 1500, 700, 300, 300][place] if place <= 4 else 0
		"dial_in":
			return [0, 1000, 500, 200, 200][place] if place <= 4 else 0
		"wide":
			var pot := ENTRY.wide * field
			return [0, roundi(pot * 0.6), roundi(pot * 0.25), roundi(pot * 0.15)][place] if place <= 3 else 0
	return 0


## Ends tonight's race night: prize money by the result, then the day ends. Returns what was paid.
func finish_night(place: int, field: int, race_wins := 0, broke := false, driver_id := "") -> int:
	if night.is_empty():
		return 0
	var pay := roundi(payout(night.kind, place, field) * float(night.get("mult", 1.0)))
	_night_results(place)
	if night.kind != "test":
		team_result(race_wins, place == 1, broke)
	if driver_id != "" and not contract(driver_id).is_empty():
		driver_result(driver_id, place == 1, broke)
		if pay > 0:
			var share := roundi(pay * DRIVER_SHARE)
			money -= share
			_log("%s's share" % AiProfile.get_profile(driver_id).display_name, -share)
	earn(pay, "Prize money (%s, P%d)" % [night.kind.replace("_", "-"), place])
	night = {}
	end_day()
	return pay


## Moves to an unlocked region: $300 × its number, and the day is spent on the road.
func travel(region_id: String) -> String:
	var r := WorldData.region(region_id)
	if r == null:
		return "No such region"
	if not world.is_unlocked(region_id):
		return "%s isn't open to you yet" % r.display_name
	if world.region == region_id:
		return "You're already in %s" % r.display_name
	if not pending_raid.is_empty():
		return "Deal with the police first"
	if not night.is_empty():
		return "You're racing tonight"
	if not spend(300 * r.number, "Travel to " + r.display_name):
		return "Not enough money"
	world.region = region_id
	end_day()
	return ""


static func venue_mult(venue_id: String) -> float:
	var v := WorldData.venue(venue_id)
	if v == null:
		return 1.0
	var r := WorldData.region(v.region)
	return REGION_MULT.get(r.number if r != null else 1, 1.0)


## What a night does to the world: street heat, and wins move you up the ladder (or win it all).
func _night_results(place: int) -> void:
	var v := WorldData.venue(str(night.get("venue", "")))
	if v == null:
		return
	if not v.legal:
		world.add_heat(v.id, HEAT_ADD.get(night.kind, 0.0))
		return
	if place != 1:
		return
	if v.region == "finals" and night.kind == "bracket":
		world.won = true
		_log("Won the Grand Finals - Number 1!", 0)
	elif night.kind == "bracket":
		world.apply_bracket_win(v.region)
	elif night.kind == "heads_up" and str(night.get("opponent", "")) != "":
		world.apply_callout_win(v.region, night.opponent, team_ids())


# --- raids ----------------------------------------------------------------------

func impounded() -> bool:
	return world.impound_until >= day


func _raid_fine() -> int:
	var r := WorldData.region(WorldData.venue(pending_raid.venue).region)
	return RAID_FINE * (r.number if r != null else 1)


## Pays the police and goes home: the night is over.
func raid_pay_fine() -> String:
	if pending_raid.is_empty():
		return "No raid"
	if not spend(_raid_fine(), "Police fine"):
		return "Not enough money - you'll have to run"
	_end_raid()
	return ""


## Runs for it: 60 % get away; otherwise a double fine and the car impounded for 2 days.
func raid_run() -> String:
	if pending_raid.is_empty():
		return "No raid"
	var msg := "You got away"
	if rng.randf() >= RAID_ESCAPE:
		_forced_charge(_raid_fine() * 2, "Police fine (caught running)")
		world.impound_until = day + IMPOUND_DAYS
		msg = "Caught - car impounded until the end of day %d" % world.impound_until
	_end_raid()
	return msg


func _end_raid() -> void:
	pending_raid = {}
	night = {}
	end_day()


## A charge you can't refuse: what you have, the rest on the loan.
func _forced_charge(amount: int, text: String) -> void:
	money -= amount
	_log(text, -amount)
	if money < 0:
		loan += -money
		_log("Fine on credit", -money)
		money = 0


# --- contracted drivers -------------------------------------------------------

func salaries() -> int:
	var total := 0
	for ct in contracts:
		var p := AiProfile.get_profile(ct.id)
		if p != null and ct.loyalty >= LOYALTY_QUIT:
			total += p.salary
	return total


func contract(id: String) -> Dictionary:
	for ct in contracts:
		if ct.id == id:
			return ct
	return {}


func hire(id: String) -> String:
	var p := AiProfile.get_profile(id)
	if p == null:
		return "Unknown driver"
	if not contract(id).is_empty():
		return "Already on your team"
	if not p.hireable:
		return "%s isn't looking for a team" % p.display_name
	if contracts.size() >= MAX_CONTRACTS:
		return "Your team is full (%d drivers)" % MAX_CONTRACTS
	if reputation < 10 * p.skill:
		return "Needs reputation %d (you have %d)" % [10 * p.skill, reputation]
	contracts.append({"id": id, "loyalty": LOYALTY_START})
	_log("Signed %s (%s a week)" % [p.display_name, fmt_money(p.salary)], 0)
	return ""


func fire(id: String) -> String:
	var ct := contract(id)
	if ct.is_empty():
		return "Not on your team"
	contracts.erase(ct)
	_log("Released " + AiProfile.get_profile(id).display_name, 0)
	return ""


## A contracted driver's night: wins please them, losses and breakages in your car don't.
func driver_result(id: String, won: bool, broke: bool) -> void:
	var ct := contract(id)
	if ct.is_empty():
		return
	ct.loyalty = clampi(ct.loyalty + (8 if won else -4) - (10 if broke else 0), 0, 100)


## Reputation from a night of any car you prepared: +3 a race won, +10 the event, −2 a breakage.
func team_result(race_wins: int, event_won: bool, broke: bool) -> void:
	reputation = clampi(reputation + 3 * race_wins + (10 if event_won else 0) - (2 if broke else 0), 0, 100)


## Ids of the drivers under contract (they race for you, not against you).
func team_ids() -> Array:
	return contracts.map(func(ct): return ct.id)
