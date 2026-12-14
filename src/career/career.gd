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
const SCRAP_VALUE := 20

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
## Tonight's weather (rolled each morning; the forecast for the night).
var conditions := Conditions.standard()
## Today's used-parts market: {"part", "wear", "fault", "price"}.
var used_offers: Array[Dictionary] = []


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
	return RENT + UTILITIES + _loan_payment(loan + _interest(loan))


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
	if day % 7 == 0:
		_pay_bills()
	day += 1
	var busy := minf(carry_hours, HOURS_PER_DAY)
	carry_hours -= busy
	hours_left = HOURS_PER_DAY - busy
	_start_day()


## What a new morning brings: tonight's weather (then job and market offers).
func _start_day() -> void:
	conditions = Conditions.roll(rng)
	roll_used_offers()


func _pay_bills() -> void:
	money -= RENT
	_log("Rent", -RENT)
	money -= UTILITIES
	_log("Utilities", -UTILITIES)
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
		"inventory": inventory.duplicate(true), "conditions": conditions.to_dict(), "used_offers": used_offers.duplicate(true), "rng_seed": str(rng.seed), "rng_state": str(rng.state)}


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
	if d.get("used_offers") is Array:
		for o in d.used_offers:
			var item := clean_item(o)
			if not item.is_empty() and _num(o.get("price")):
				item.price = maxi(1, int(o.price))
				c.used_offers.append(item)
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
	return {"part": part.id, "wear": wear, "fault": fault}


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
	var pool: Array[Part] = []
	for p in PartCatalog.all():
		if p.price > 0:
			pool.append(p)
	if pool.is_empty():
		return
	for i in USED_OFFERS:
		var p: Part = pool[rng.randi_range(0, pool.size() - 1)]
		var price := roundi(p.price * rng.randf_range(USED_PRICE_MIN, USED_PRICE_MAX))
		var wear := roundf(rng.randf_range(30.0, 70.0))
		var faulty := rng.randf() < USED_FAULT_CHANCE
		var options := FaultCatalog.for_slot(p.slot)
		var fault := ""
		if faulty and not options.is_empty():
			fault = options[rng.randi_range(0, options.size() - 1)].id
		used_offers.append({"part": p.id, "wear": wear, "fault": fault, "price": price})


## What a dealer pays for an inventory part: 40 % of the price, less for wear; stock parts scrap.
static func sell_value(item: Dictionary) -> int:
	var p := PartCatalog.get_part(item.part)
	if p == null or p.price <= 0:
		return SCRAP_VALUE
	return roundi(p.price * SELL_RATE * (1.0 - clampf(float(item.wear), 0.0, 100.0) / 100.0))
