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
## The most the bank ever lends: on Hardcore, a debt above it ends the career.
const LOAN_LIMIT := {"normal": 8000, "hardcore": 4000, "legend": 2000}
## What it lends you today: this much, and more for every point of reputation, up to LOAN_LIMIT.
const CREDIT_BASE := 1500
const CREDIT_PER_REP := 100
const LOAN_INTEREST := 0.05
## A loan taken before the bank changed its terms keeps the old interest until it is paid back (Career.old_loan).
const OLD_LOAN_INTEREST := 0.02
## Owing more than it lends you today, this share of every prize goes to the bank until you are back under it.
const BANK_SHARE := 0.3
const LOAN_PAYMENT := 0.10
const LOAN_MIN_PAYMENT := 50
const WEEKDAYS: PackedStringArray = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
## The clock: the day starts at eight, and a full day's work is done fourteen hours later. Racing starts at midnight.
const DAY_START := 8.0
const DAY_SPAN := 14.0
const PHASES: PackedStringArray = ["morning", "day", "evening", "night"]
const PHASE_FROM := {"morning": 8.0, "day": 12.0, "evening": 18.0, "night": 24.0}
## A night ends at 05:30. An event takes an hour and a half of it, and three are the most anyone races in one night.
const NIGHT_END_MIN := 330
const EVENT_MIN := 90
const NIGHT_EVENTS := 3
## Prize money, pot, reputation and sponsor wins of the first, second and third event of a night: the crowd has seen you.
const LATER_PAY: Array[float] = [1.0, 0.4, 0.2]
## Events with a field of cars: one of them a night (the field won't line up for you twice).
const ONCE_A_NIGHT: PackedStringArray = ["bracket", "wide", "dial_in"]
## The events after which you can go back to the meet for another.
const AGAIN_KINDS: PackedStringArray = ["test", "heads_up", "bracket", "wide", "dial_in", "friendly"]
## Races at any hour (the older tests don't wait for midnight).
static var any_hour := false
## Driving from place to place takes no time (the older tests count every hour).
static var free_trips := false
## The dyno finds the best mixture and ignition in an hour; without one of your own you rent one for that hour.
const DYNO_HOURS := 1.0
const DYNO_RENT := 150
const TOOLS := {"lift": 2500, "welder": 1500, "engine_hoist": 1000, "dyno": 5000, "bay_3": 3000, "bay_4": 3000}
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

## Cars: garage places at the start, dealer rates, and what the market rolls each morning.
const BAYS := 2
const CAR_SELL_RATE := 0.6
const CAR_BUY_MAX := 1.2
const CAR_OFFERS := {"classified": 2, "junkyard": 2}
const CLASSIFIED_FAULT_CHANCE := 0.3
## Fitting a part without its tool: × the hours, and never under a day's work.
const NO_TOOL_FACTOR := 3.0
const NO_TOOL_MIN := 10.0
## Parts ordered on the computer: × the list price, and the days they take.
const ORDER_RATE := 0.9
const ORDER_DAYS := 1
## A friendly run at the strip: nothing to pay, a little to win.
const FRIENDLY_PRIZE := 100
## New parts on a supplier's sale day, × the price.
const SALE_RATE := 0.75
const NEW_CAR_MARKUP := 1.25
const WARRANTY_DAYS := 14
## Mileage of the cars on the market.
const OFFER_KM := {"classified": [30000, 150000], "junkyard": [120000, 280000]}
const INSPECT_COST := 50
const INSPECT_HOURS := 0.5
## What an hour of work on a car is worth to anyone pricing it: about what customer work pays in the first region. A car is
## worth less by its repairs and their hours at this rate (plain_value), and nothing done up for sale pays more an hour.
const HOUR_PAY := 40
## A car that is more work than it is worth still fetches this share of its model's price, for its parts; with known
## faults less again, but never under FAULTY_SHARE.
const WRECK_SHARE := 0.25
const FAULTY_SHARE := 0.1
## Grand Finals × full grandstands × a doubled purse.
const MULT_MAX := 15.0
## A driver who lost a bet to you keeps their money in their pocket this long.
const BET_WAIT_DAYS := 4
## What the odds take for your reaction at the lights before it is measured, seconds over AiDriver.LIGHT_REACTION_S (RivalMemory.your_reaction).
const YOUR_REACTION := 0.13
const BET_MIN := 100
const BET_MAX := 2000
## A rival risks their car only against one worth at least this share of it, and never when the odds say you're this much quicker.
const PINK_MIN_VALUE := 0.5
const PINK_MIN_ODDS := 0.46
## How sure people are of a race, from the gap between the two cars: a tenth of a second is a lot.
const ODDS_SPREAD_S := 0.15
## What a bet pays per dollar between equal cars (the rest is the house's), and the least and most.
const ODDS_EVEN := 0.9
const ODDS_MIN := 0.1
const ODDS_MAX := 3.0
## The nightly bracket of a strip pays less to somebody who won it lately: this much less for every one won in the last week,
## and never less than the floor.
const BRACKET_TIRE := 0.2
const BRACKET_FLOOR := 0.4
const BRACKET_DAYS := 7
## On Normal nobody puts more than this share of what they have on one race.
const BET_SHARE := 0.5
## Beating somebody above you at the strip pays more than a street race: it is what the car is built for.
const CALLOUT_PRIZE := 800
const STREET_PRIZE := 350
const PINK_WAIT_DAYS := 14

## Sponsor -> reputation to sign, weekly pay, race wins a week with their decal on the car.
const SPONSOR_DEALS := {
	"Night Owl Energy": {"rep": 5, "pay": 120, "wins": 1},
	"Redline Garage": {"rep": 10, "pay": 150, "wins": 1},
	"Stinger Fuel": {"rep": 20, "pay": 250, "wins": 2},
	"Vortex Oil": {"rep": 30, "pay": 350, "wins": 2},
	"Brennwald Bearings": {"rep": 45, "pay": 500, "wins": 3},
	"Kanzai Tyres": {"rep": 60, "pay": 700, "wins": 4},
}
const MAX_DEALS := 2
const SPONSOR_WAIT_DAYS := 14
## Garage staff: hours added a day, weekly wage, reputation to hire.
const STAFF := {"apprentice": {"hours": 3.0, "wage": 300, "rep": 0}, "mechanic": {"hours": 5.0, "wage": 650, "rep": 20}}
const MAX_DAY_HOURS := 18.0  ## with everyone hired
## Two-night meets: cars in the bracket, and how long a qualified place is kept when it rains.
const MEET_FIELD := 8
const MEET_DAYS := 7
const SCRAP_VALUE := 20
## Cars up to this price are equally common on the market; dearer ones are rarer in proportion.
const MARKET_COMMON_PRICE := 6000.0
## Entry fee per kind of night (test = track rental).
const ENTRY := {"test": 40, "heads_up": 50, "bracket": 300, "wide": 300, "dial_in": 100, "qualifying": 300, "main_event": 0, "friendly": 0, "cash_days": 250, "shark_tank": 200, "speed_run": 100, "grudge": 0, "road_week": 0}
## Entry fees and prize money grow with the region.
const REGION_MULT := {1: 1.0, 2: 1.5, 3: 2.0, 4: 3.0, 5: 3.5, 6: 4.0, 7: 5.0, 90: 4.0}
## Customers pay better there too.
const WORK_MULT := {1: 1.0, 2: 1.4, 3: 1.8, 4: 2.4, 5: 3.0, 6: 3.5, 7: 3.6}
## Street heat added by a night there.
const HEAT_ADD := {"heads_up": 20.0, "wide": 30.0, "grudge": 20.0}
## Open pipes bring up to this much more; FACTORY_OPEN is how open a factory exhaust is.
const NOISE_HEAT := 0.5
const FACTORY_OPEN := 0.2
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
## Which New Game+ this is (0 = the first career).
var round_no := 0
var money := START_MONEY
var day := 1
var hours_left := HOURS_PER_DAY
## It is past midnight: no more work today, and everyone who races is out.
var midnight := false
## Minutes since then, spent on the road and racing.
var night_min := 0
## Events raced tonight (a night can go on after one: back to the meet for another).
var races_tonight := 0
## Whether tonight had a bracket (Career.ONCE_A_NIGHT) and moved you up a ladder: once a night each.
var bracket_tonight := false
var climbed_tonight := false
## What was bought in the Undermarket tonight (Under), by its key.
var market_sold: Array[String] = []
## Work started today that runs into the next day(s): taken from tomorrow's hours.
var carry_hours := 0.0
## Garage staff: the day each of them started.
var staff_since := {}
var loan := 0
## The part of the loan taken on the old terms (2 % a week, no limit by reputation): it only gets smaller.
var old_loan := 0
## Days on which the bracket at a strip was won, the last week.
var bracket_wins: Array[int] = []
## What the bank kept of the last prize, for the message after it.
var last_bank := 0
var over := false
## What ended it: "bank" or "car" (the last one lost on a pink slip).
var over_why := "bank"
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
## Your cars in the garage besides the one you drive (CarSave data).
var cars: Array[Dictionary] = []
## Cars for sale today: {"kind": "classified"|"junkyard", "price", "car" (CarSave data)}.
var car_offers: Array[Dictionary] = []
## Rivals who lost a car to you -> first day they race for pinks again.
var pink_wait := {}
## Drivers who lost a bet to you -> first day they bet again.
var bet_wait := {}
## What the night brought, for the morning: {"text", "amount"}. Not saved.
var news: Array[Dictionary] = []
var _overnight := false
## Sponsors signed: {"name", "wins" this week, "misses" in a row, "fresh" until the first payday}.
var deals: Array[Dictionary] = []
## Sponsors who left -> first day they sign again.
var sponsor_wait := {}
var staff: Array[String] = []
## A qualified place in the main event: {"region", "until" (day), "et", "order" (driver ids, "player")}, or {}.
var meet := {}
## A bet or pink slip running against a friend: {"id", "type", "amount", "me", "against"}, or {}. The server knows
## how it ended.
var friend_stake := {}
## What qualifying brought, for the end-of-night message.
var meet_note := ""
## Customer jobs: offers and the ones in your bay. {"id", "customer", "complaint", "fault", "pay",
## "due_day", "accepted", "diagnosed", "fixed"}.
var jobs: Array[Dictionary] = []
var next_job_id := 1
## Tonight's race night once paid for: {"kind"}; {} = not racing yet.
var night := {}
## A raid waiting for the player's choice: {"venue"}.
var pending_raid := {}
## Paid work besides finding faults (WorkOrders).
var work: Array[Dictionary] = []
var next_work_id := 1
## Dares in progress (Challenges): {"id", "n" so far, "due" day}; the last few done; how many ever.
var challenges: Array[Dictionary] = []
var last_challenges: Array = []
var challenges_done := 0
## Parts ordered on the computer: {"part", "line", "day" they arrive}.
var orders: Array[Dictionary] = []
var records := Records.new()
## What was said on grudge night (GrudgeNight).
var grudge := {"day": -1, "talks": {}, "respect": {}}
## This morning's event waiting for an answer (DayEvents), or {}; and the one before it.
var event := {}
var last_event := ""
## Today only: 25 % off new parts, and × tonight's prizes.
var sale := false
var purse_mult := 1.0
## Money lent to a friend: {"day", "amount"} (0 = they won't pay), or {}.
var owed := {}
## Contracted drivers: {"id", "loyalty"}; and the mechanic's reputation (0..100).
var contracts: Array[Dictionary] = []
var reputation := 0
## A new career shows things step by step (Steps); and the steps already told.
var steps := false
var steps_told: Array[String] = []
## Road Week (RoadWeek): when the next one starts, and everything about the one you are on; {} = never signed up.
var road := {}
## The plot next door with its car stand and parts shop (Land); {} = not yours.
var land := {}
## What each rival remembers of you, and how you start and win (RivalMemory).
var rivals := {}
var adapt := {}


static func create(p_difficulty: String, seed: int) -> Career:
	var c := Career.new()
	c.difficulty = p_difficulty if LOAN_LIMIT.has(p_difficulty) else "normal"
	c.rng.seed = seed
	c._start_day()
	return c


## "Normal", "Hardcore", "New Game+" or "New Game+ 2".
func mode_name() -> String:
	if difficulty == Legend.DIFFICULTY:
		return "New Game+" + (" %d" % round_no if round_no > 1 else "")
	return difficulty.capitalize()


func weekday() -> String:
	return WEEKDAYS[(day - 1) % 7]


## End-of-days left before the bills are paid (0 = tonight).
func days_to_bills() -> int:
	return 6 - (day - 1) % 7


## What the bank lends you today: more as people know your name.
func loan_limit() -> int:
	return mini(LOAN_LIMIT[difficulty], CREDIT_BASE + CREDIT_PER_REP * reputation)


## This week's interest: the old part of the loan at the old rate.
func loan_interest(balance := -1) -> int:
	balance = loan if balance < 0 else balance
	var old := mini(old_loan, balance)
	return roundi(old * OLD_LOAN_INTEREST + (balance - old) * LOAN_INTEREST)


## What this week's bills will be: rent, utilities and the loan payment.
func bills_due() -> int:
	return RENT + UTILITIES + salaries() + wages() + Land.upkeep(self) + _loan_payment(loan + loan_interest())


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


## The time on the clock: it moves with the work you do.
func clock_h() -> float:
	if on_road():
		return RoadWeek.clock(self)
	return 24.0 + night_min / 60.0 if midnight else DAY_START + DAY_SPAN * clampf(1.0 - hours_left / day_hours(), 0.0, 1.0)


func clock_text() -> String:
	var h := clock_h()
	var m := int(roundf(h * 12.0)) * 5  # to five minutes
	return "%02d:%02d" % [m / 60 % 24, m % 60]


func phase() -> String:
	var out := PHASES[0]
	for p in PHASES:
		if clock_h() + 0.01 >= float(PHASE_FROM[p]):
			out = p
	return out


func can_race_now() -> bool:
	return midnight or any_hour


## Away on Road Week: no garage, no shop, no town.
func on_road() -> bool:
	return RoadWeek.is_on(self)


## A drive across town: the clock goes on, and the hours left to work get fewer. Returns the minutes it took.
func trip(minutes: int) -> int:
	if over or free_trips or minutes <= 0 or on_road():
		return 0
	if midnight:
		night_min = mini(night_min + minutes, NIGHT_END_MIN)  # the night is as long as it has to be
	else:
		hours_left = maxf(0.0, hours_left - minutes / 60.0 * day_hours() / DAY_SPAN)
	return minutes


## The time on the clock once you have worked this long from now, or "tomorrow" when today isn't enough.
func done_at(h: float) -> String:
	if h > hours_left + 1e-6:
		return "tomorrow"
	var at := DAY_START + DAY_SPAN * clampf(1.0 - (hours_left - h) / day_hours(), 0.0, 1.0) if not on_road() else clock_h() + h
	var m := int(roundf(at * 12.0)) * 5
	return "%02d:%02d" % [m / 60 % 24, m % 60]


## Lets the time pass until a part of the day. The hours you could have worked are gone.
func wait_until(to: String) -> void:
	if not PHASE_FROM.has(to) or PHASES.find(to) <= PHASES.find(phase()):
		return
	if to == "night":
		midnight = true
		hours_left = 0.0
	else:
		hours_left = minf(hours_left, day_hours() * (1.0 - (float(PHASE_FROM[to]) - DAY_START) / DAY_SPAN))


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


## The day a car is whole again once `more` hours of work start now (on top of what is carried over already): today when
## today's hours are enough, else the morning the carried-over work is done (_end_day takes it from each day's hours).
func ready_day(more := 0.0) -> int:
	var carry := carry_hours + maxf(0.0, more - hours_left)
	if carry <= 1e-6:
		return day
	return day + maxi(1, ceili(carry / day_hours() - 1e-6))


## Hours to put `p` on a car: as listed with its tool (a factory part by its kind), much longer without.
func fit_hours(p: Part) -> float:
	var h := base_hours(p) * (RoadWeek.work_factor(self) if on_road() else 1.0)
	var tool := tool_for(p)
	return h if tool == "" or has_tool(tool) else maxf(NO_TOOL_MIN, h * NO_TOOL_FACTOR)


## A new factory engine or gearbox goes in like any other: the engine comes out for a block. [hours with the tool, tool]
const FACTORY_HOURS := {"short_block": 10.0, "heads": 6.0, "cams": 4.0, "gearbox": 6.0, "differential": 5.0}
const FACTORY_TOOLS := {"short_block": "engine_hoist", "gearbox": "lift", "differential": "lift"}


## Hours to fit it with its tool: a factory engine or gearbox as above, anything else as Repair counts the work in it.
static func base_hours(p: Part) -> float:
	if p.price <= 0 and FACTORY_HOURS.has(p.slot):
		return float(FACTORY_HOURS[p.slot])
	return maxf(0.5, Repair.labour_hours(p))


## The tool a part needs, factory parts too.
static func tool_for(p: Part) -> String:
	return p.required_tool if p.price > 0 else str(FACTORY_TOOLS.get(p.slot, ""))


## Orders a new part on the computer: cheaper than over the counter, here tomorrow morning.
func order_part(p: Part, line: String, price: int) -> String:
	if not spend(price, "Ordered " + PartLine.part_name(p, line)):
		return "Not enough money"
	orders.append({"part": p.id, "line": line, "day": day + ORDER_DAYS})
	return ""


func has_tool(t: String) -> bool:
	return tools.has(t)


func borrow(amount: int) -> String:
	if over:
		return "Career over"
	if amount <= 0 or amount % LOAN_STEP != 0:
		return "Borrow in steps of $%d" % LOAN_STEP
	if loan + amount > loan_limit():
		if loan >= loan_limit():
			return "The bank lends you %s today, and you owe it %s. More reputation, more credit" % [fmt_money(loan_limit()), fmt_money(loan)]
		return "The bank lends you %s today: %s, and %s for every point of reputation" % [fmt_money(loan_limit()), fmt_money(CREDIT_BASE), fmt_money(CREDIT_PER_REP)]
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
	old_loan = mini(old_loan, loan)
	money -= amount
	_log("Loan repaid", -amount)
	return ""


## Ends the day (the night is over): bills at the end of every 7th day, then a new day.
func end_day() -> void:
	if over:
		return
	news.clear()
	_overnight = true
	_end_day()
	_overnight = false


func _end_day() -> void:
	world.decay_heat()
	if day % 7 == 0:
		_pay_bills()
	for j in jobs.duplicate():
		if j.accepted and j.due_day <= day:
			if j.fixed:  # it's done: they come for it and pay
				deliver(j.id)
				continue
			jobs.erase(j)
			_log("Job lost: %s's car went elsewhere" % j.customer, 0)
	WorkOrders.end_day(self)
	records.day_over(day, money)
	day += 1
	if not meet.is_empty() and day > int(meet.until):
		meet = {}
		_log("Main event missed - your place is gone", 0)
	midnight = false
	night_min = 0
	races_tonight = 0
	bracket_tonight = false
	climbed_tonight = false
	market_sold.clear()
	var busy := minf(carry_hours, day_hours())
	carry_hours -= busy
	if carry_hours <= 0.0:
		Session.build.apart = false
		for car in cars:
			car.erase("apart")
	hours_left = day_hours() - busy
	_start_day()


## What a new morning brings: tonight's weather (then job and market offers).
func _start_day() -> void:
	conditions = Conditions.roll_for(rng, WorldData.region(world.region), WorldData.legal_venue(world.region))
	Lanes.roll(conditions, own_dice("lanes"))
	roll_used_offers()
	roll_jobs()
	roll_junk_offers()
	roll_car_offers()
	sale = false
	purse_mult = 1.0
	if not owed.is_empty() and day >= int(owed.day):
		if int(owed.amount) > 0:
			earn(int(owed.amount), "Your friend paid you back")
		else:
			_log("Your friend has left town with your money", 0)
		owed = {}
	WorkOrders.roll(self)
	Challenges.morning(self)
	for o in orders.duplicate():
		if int(o.day) <= day:
			orders.erase(o)
			inventory.append(make_item(o.part, 0.0, "", o.line))
			_log("Delivered: " + PartLine.part_name(PartCatalog.get_part(o.part), o.line), 0)
	Under.morning(self)
	Land.morning(self)
	if event.is_empty() or not event.id in DayEvents.STORY:  # what Under just told stays
		event = DayEvents.roll(self)
	last_event = event.get("id", "")


func _pay_bills() -> void:
	money -= RENT
	_log("Rent", -RENT)
	money -= UTILITIES
	_log("Utilities", -UTILITIES)
	for s in staff:
		var wage := roundi(STAFF[s].wage * days_worked(int(staff_since.get(s, 0))) / 7.0)
		money -= wage
		_log("Wages: " + s, -wage)
	if Land.upkeep(self) > 0:
		money -= Land.upkeep(self)
		_log("Upkeep of your land", -Land.upkeep(self))
	if not on_road():
		_sponsors_pay()
	for ct in contracts.duplicate():
		var p := AiProfile.get_profile(ct.id)
		if ct.loyalty < LOYALTY_QUIT:
			contracts.erase(ct)
			_log("%s quit the team" % p.display_name, 0)
			continue
		var salary := roundi(p.salary * days_worked(int(ct.get("since", 0))) / 7.0)
		money -= salary
		_log("Salary: " + p.display_name, -salary)
	if loan > 0:
		var interest := loan_interest()
		loan += interest
		var pay := _loan_payment(loan)
		loan -= pay
		old_loan = mini(old_loan, loan)
		money -= pay
		_log("Loan payment (interest $%d)" % interest, -pay)
	if money >= 0:
		return
	var deficit := -money
	if difficulty in ["hardcore", Legend.DIFFICULTY] and loan + deficit > maxi(LOAN_LIMIT[difficulty], old_loan):
		over = true
		_log("Can't pay the bills - career over", 0)
		return
	loan += deficit
	money = 0
	_log("Buyout loan" if difficulty == "normal" else "Bank covered the bills", deficit)


static func _interest(balance: int) -> int:
	return roundi(balance * LOAN_INTEREST)


## Owing more than the bank lends you today, it keeps a share of a prize. Returns what it kept.
func bank_share(prize: int) -> int:
	var over := loan - maxi(loan_limit(), old_loan)
	if prize <= 0 or over <= 0:
		return 0
	var kept := mini(over, roundi(prize * BANK_SHARE))
	money -= kept
	loan -= kept
	_log("Loan: the bank kept part of the prize", -kept)
	return kept


## The share of the purse the nightly bracket at that strip pays you tonight: less for every one you won this week.
func purse_share(kind: String, venue_id: String) -> float:
	if kind != "bracket" or not is_ladder(venue_id) or ClassNights.tonight(self, WorldData.venue(venue_id)) != "":
		return 1.0  # a class night pays the full purse
	return maxf(BRACKET_FLOOR, 1.0 - BRACKET_TIRE * bracket_wins.filter(func(d): return d > day - BRACKET_DAYS).size())


static func _loan_payment(balance: int) -> int:
	if balance <= 0:
		return 0
	return mini(balance, maxi(LOAN_MIN_PAYMENT, roundi(balance * LOAN_PAYMENT)))


func _log(text: String, amount: int) -> void:
	records.money(text, amount)
	if _overnight:
		news.append({"text": text, "amount": amount})
	ledger.append({"day": day, "text": text, "amount": amount})
	if ledger.size() > LEDGER_KEEP:
		ledger = ledger.slice(ledger.size() - LEDGER_KEEP)


func to_dict() -> Dictionary:
	return {"difficulty": difficulty, "round_no": round_no, "money": money, "day": day, "hours_left": hours_left, "midnight": midnight, "night_min": night_min, "races_tonight": races_tonight, "bracket_tonight": bracket_tonight, "climbed_tonight": climbed_tonight, "market_sold": market_sold.duplicate(), "carry_hours": carry_hours, "loan": loan, "old_loan": old_loan, "bracket_wins": bracket_wins.duplicate(), "steps": steps, "steps_told": steps_told.duplicate(),
		"over": over, "over_why": over_why, "ledger": ledger.duplicate(true), "tools": tools.duplicate(),
		"inventory": inventory.duplicate(true), "conditions": conditions.to_dict(), "used_offers": used_offers.duplicate(true), "junk_offers": junk_offers.duplicate(true), "cars": cars.duplicate(true), "car_offers": car_offers.duplicate(true), "pink_wait": pink_wait.duplicate(), "bet_wait": bet_wait.duplicate(), "deals": deals.duplicate(true), "sponsor_wait": sponsor_wait.duplicate(), "staff": staff.duplicate(), "staff_since": staff_since.duplicate(), "meet": meet.duplicate(true), "friend_stake": friend_stake.duplicate(), "jobs": jobs.duplicate(true), "next_job_id": next_job_id, "night": night.duplicate(true), "pending_raid": pending_raid.duplicate(), "contracts": contracts.duplicate(true), "reputation": reputation, "road": road.duplicate(true), "world": world.to_dict(), "work": work.duplicate(true), "next_work_id": next_work_id, "challenges": challenges.duplicate(true), "last_challenges": last_challenges.duplicate(),
		"land": land.duplicate(true),
		"rivals": rivals.duplicate(true), "adapt": adapt.duplicate(),
		"challenges_done": challenges_done, "orders": orders.duplicate(true), "records": records.to_dict(), "grudge": grudge.duplicate(true), "event": event.duplicate(), "last_event": last_event, "sale": sale, "purse_mult": purse_mult, "owed": owed.duplicate(), "rng_seed": str(rng.seed), "rng_state": str(rng.state)}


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
	c.round_no = clampi(int(d.round_no), 0, 99) if _num(d.get("round_no")) else 0
	c.money = int(d.money)
	c.day = maxi(1, int(d.day))
	if d.get("staff") is Array:
		for s in d.staff:
			if s is String and STAFF.has(s) and not c.staff.has(s):
				c.staff.append(s)
				if d.get("staff_since") is Dictionary and _num(d.staff_since.get(s)):
					c.staff_since[s] = int(d.staff_since[s])
	c.hours_left = clampf(float(d.hours_left), 0.0, MAX_DAY_HOURS)
	c.midnight = d.get("midnight") is bool and d.midnight
	c.night_min = clampi(int(d.night_min), 0, NIGHT_END_MIN) if d.get("night_min") is float or d.get("night_min") is int else 0
	c.races_tonight = clampi(int(d.races_tonight), 0, NIGHT_EVENTS) if _num(d.get("races_tonight")) else 0
	c.bracket_tonight = d.get("bracket_tonight") is bool and d.bracket_tonight
	c.climbed_tonight = d.get("climbed_tonight") is bool and d.climbed_tonight
	for k in d.market_sold if d.get("market_sold") is Array else []:
		if k is String:
			c.market_sold.append(k)
	c.loan = maxi(0, int(d.loan))
	# A career from before the bank's new terms keeps its loan on the old ones.
	c.old_loan = clampi(int(d.old_loan), 0, c.loan) if _num(d.get("old_loan")) else c.loan
	c.steps = d.get("steps") is bool and d.steps  # a career from before has everything
	for st in d.steps_told if d.get("steps_told") is Array else []:
		if st in Steps.ORDER and not c.steps_told.has(st):
			c.steps_told.append(st)
	for w in d.bracket_wins if d.get("bracket_wins") is Array else []:
		if _num(w) and c.bracket_wins.size() < 10:
			c.bracket_wins.append(int(w))
	if _num(d.get("carry_hours")):
		c.carry_hours = maxf(0.0, float(d.carry_hours))
	c.over = d.over
	if d.get("over_why") == "car":
		c.over_why = "car"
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
	if d.get("cars") is Array:
		for car in d.cars:
			var clean := clean_car(car)
			if not clean.is_empty():
				c.cars.append(clean)
	if d.get("car_offers") is Array:
		for o in d.car_offers:
			if o is Dictionary and CAR_OFFERS.has(o.get("kind")) and _num(o.get("price")) and not clean_car(o.get("car")).is_empty():
				c.car_offers.append({"kind": o.kind, "price": maxi(1, int(o.price)), "car": clean_car(o.car)})
				if o.get("inspected") is bool and o.inspected:
					c.car_offers[-1]["inspected"] = true
	if d.get("deals") is Array:
		for dl in d.deals:
			if dl is Dictionary and dl.get("name") is String and SPONSOR_DEALS.has(dl.name) and c.deal(dl.name).is_empty() and c.deals.size() < MAX_DEALS:
				c.deals.append({"name": dl.name, "wins": maxi(0, int(dl.wins)) if _num(dl.get("wins")) else 0,
					"misses": clampi(int(dl.misses), 0, 1) if _num(dl.get("misses")) else 0, "fresh": dl.get("fresh") is bool and dl.fresh})
	if d.get("sponsor_wait") is Dictionary:
		for s in d.sponsor_wait:
			if SPONSOR_DEALS.has(str(s)) and _num(d.sponsor_wait[s]):
				c.sponsor_wait[str(s)] = int(d.sponsor_wait[s])
	c.meet = _clean_meet(d.get("meet"))
	var fs = d.get("friend_stake")
	if fs is Dictionary and fs.get("id") is String and ["bet", "pink"].has(fs.get("type")) and _num(fs.get("amount")):
		c.friend_stake = {"id": fs.id, "server": str(fs.get("server", "")), "type": fs.type, "amount": maxi(0, int(fs.amount)), "me": str(fs.get("me")), "against": str(fs.get("against"))}
	if d.get("pink_wait") is Dictionary:
		for id in d.pink_wait:
			if AiProfile.get_profile(str(id)) != null and _num(d.pink_wait[id]):
				c.pink_wait[str(id)] = int(d.pink_wait[id])
	if d.get("bet_wait") is Dictionary:
		for id in d.bet_wait:
			if AiProfile.get_profile(str(id)) != null and _num(d.bet_wait[id]):
				c.bet_wait[str(id)] = int(d.bet_wait[id])
	if d.get("night") is Dictionary and ENTRY.has(d.night.get("kind")):
		var n: Dictionary = d.night
		c.night = {"kind": n.kind, "venue": n.get("venue") if n.get("venue") is String else "",
			"opponent": n.get("opponent") if n.get("opponent") is String else "",
			"mult": clampf(float(n.mult), BRACKET_FLOOR, MULT_MAX) if _num(n.get("mult")) else 1.0}
		var st := clean_stake(n.get("stake"))
		if not st.is_empty():
			c.night["stake"] = st
		if ClassNights.ALL.has(n.get("cls")):
			c.night["cls"] = n.cls
		if _num(n.get("pot")):  # closing the game doesn't get you out of paying
			c.night["pot"] = clampi(int(n.pot), 0, 100000)
		if n.get("raced") is bool and n.raced and d.get("records") is Dictionary and d.records.get("races") is Array and not d.records.races.is_empty():
			c.night["raced"] = true
		for k in ["best_et", "best_mph"]:
			if _num(n.get(k)) and float(n[k]) > 0.0:
				c.night[k] = float(n[k])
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
				c.contracts.append({"id": ct.id, "loyalty": clampi(int(ct.loyalty), 0, 100), "since": int(ct.since) if _num(ct.get("since")) else 0})
	var w := WorldState.from_dict(d.get("world"))
	if w != null:
		c.world = w
	var cond := Conditions.from_dict(d.get("conditions"))
	if cond != null:
		c.conditions = cond
	c.work = WorkOrders.clean(d.get("work"))
	c.next_work_id = maxi(1, int(d.next_work_id)) if _num(d.get("next_work_id")) else 1
	c.challenges = Challenges.clean(d.get("challenges"))
	for id in d.last_challenges if d.get("last_challenges") is Array else []:
		if Challenges.ALL.has(id):
			c.last_challenges.append(id)
	c.challenges_done = maxi(0, int(d.challenges_done)) if _num(d.get("challenges_done")) else 0
	for o in d.orders if d.get("orders") is Array else []:
		if o is Dictionary and o.get("part") is String and PartCatalog.get_part(o.part) != null and _num(o.get("day")):
			c.orders.append({"part": o.part, "line": o.line if PartLine.valid(o.get("line")) else PartLine.STANDARD, "day": int(o.day)})
	c.records = Records.from_dict(d.get("records"))
	TheList.fill_in(c)
	c.grudge = GrudgeNight.clean(d.get("grudge"))
	c.event = DayEvents.clean(d.get("event"))
	c.last_event = d.last_event if d.get("last_event") is String else ""
	c.sale = d.get("sale") is bool and d.sale
	c.purse_mult = clampf(float(d.purse_mult), 1.0, 2.0) if _num(d.get("purse_mult")) else 1.0
	c.road = RoadWeek.clean(d.get("road"), c)
	c.land = Land.clean(d.get("land"))
	c.rivals = RivalMemory.clean_rivals(d.get("rivals"))
	c.adapt = RivalMemory.clean_adapt(d.get("adapt"))
	var ow = d.get("owed")
	if ow is Dictionary and _num(ow.get("day")) and _num(ow.get("amount")):
		c.owed = {"day": int(ow.day), "amount": clampi(int(ow.amount), 0, 5000)}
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
	var also := []
	for id in item.also if item.get("also") is Array else []:
		var f := FaultCatalog.get_fault(id) if id is String else null
		if f != null and f.slot == part.slot and f.id != fault and not also.has(f.id):
			also.append(f.id)
	return make_item(part.id, wear, fault, item.get("line"), also)


## Making a fitted part as good as new: a factory part is simply changed, a dear one is rebuilt for a share of its price. Tyres are always bought.
const REBUILD := 0.3


static func renew_cost(p: Part, line, m: CarModel) -> int:
	var stock := stock_slot_cost(m, p.slot)
	if p.price <= 0:
		return PartLine.scale_price(stock, line)
	if p.slot == "tyres":
		return PartLine.price(p, line)
	return maxi(PartLine.scale_price(mini(stock, p.price), line), ceili(PartLine.price(p, line) * REBUILD / 10.0) * 10)


## A factory part of this kind for the car: a block costs more than shocks (Repair.SLOT_WEIGHT). No car: the cheapest.
static func stock_slot_cost(m: CarModel, slot: String) -> int:
	var base := stock_part_cost(m) if m != null else JOB_PART_COST
	return maxi(5, roundi(base * Repair.weight(slot) / 5.0) * 5)


## What a factory part costs for a car: dear cars have dear parts.
static func stock_part_cost(m: CarModel) -> int:
	return maxi(JOB_PART_COST, roundi(m.price * (0.015 if not m.is_electric() else 0.03) / 10.0) * 10)


## A part in storage or for sale; "line" is only there when it isn't the standard one.
## `also`: more faults than the one, on a part that came off a car with several.
static func make_item(part_id: String, wear: float, fault: String, line = PartLine.STANDARD, also := []) -> Dictionary:
	var item := {"part": part_id, "wear": wear, "fault": fault}
	if not also.is_empty():
		item["also"] = also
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
		used_offers.append({"part": p.id, "wear": wear, "fault": fault, "price": maxi(price, part_floor(make_item(p.id, wear, fault)) + 1)})


## Four junkyard parts today: any line, 50–90 % worn, half with a hidden fault, 10–35 % of the new price
## (but always more than a dealer would pay and than part_floor, so junk can't be flipped for a profit).
func roll_junk_offers() -> void:
	junk_offers.clear()
	var pool := _market_parts()
	if pool.is_empty():
		return
	for i in JUNK_OFFERS:
		var p: Part = pool[rng.randi_range(0, pool.size() - 1)]
		var line: String = PartLine.for_slot(p.slot, PartLine.ORDER[rng.randi_range(0, PartLine.ORDER.size() - 1)])
		var item := make_item(p.id, roundf(rng.randf_range(50.0, 90.0)), _maybe_fault(p.slot, JUNK_FAULT_CHANCE), line)
		var price := PartLine.price(p, line) * rng.randf_range(JUNK_PRICE_MIN, JUNK_PRICE_MAX)
		item.price = ceili(maxf(maxf(price, sell_value(item) * JUNK_OVER_RESALE), part_floor(item) + 1))
		junk_offers.append(item)


## The least a part on offer (junkyard, used) may cost: the most it could be sold for, at a parts shop a little over what
## buyers pay (Land.BEST_ASK) or to the dealer, as it is or after the work it needs, less that work at HOUR_PAY an hour:
## repaired in the workshop (fitted to a car, repaired, taken off again: 1.5 × its fitting at the least), or rebuilt on
## the shop's bench. Repairs are cheap, so a worn part is worth nearly what a repaired one is: junk is cheap to race,
## never free money.
static func part_floor(item: Dictionary) -> int:
	var p := PartCatalog.get_part(str(item.part))
	if p == null or p.price <= 0:
		return 0
	var wear := clampf(float(item.wear), 0.0, 100.0)
	var line = item.get("line")
	var best := Land.part_fair(item) * Land.BEST_ASK
	if Repair.worn(p, wear):
		var fixed := item.duplicate(true)
		fixed.wear = Repair.after(wear)
		var work := Repair.price(p, line, wear) + (Repair.hours(p, wear) + 1.5 * Repair.labour_hours(p)) * HOUR_PAY
		best = maxf(best, maxf(Land.part_fair(fixed) * Land.BEST_ASK, sell_value(fixed)) - work)
	var bench: Array = Land.rebuild_cost(item)
	if int(bench[0]) > 0:
		var rebuilt := make_item(p.id, minf(wear, Land.REBUILT_WEAR), "", line)
		best = maxf(best, Land.part_fair(rebuilt) * Land.BEST_ASK - float(bench[0]) - float(bench[1]) * HOUR_PAY)
	return ceili(best)


## Parts with a price that go on one of the career's cars (the one being driven or a stored one).
func _market_parts() -> Array[Part]:
	var models: Array[CarModel] = [Session.build.model if Session.build != null else load(STOCK_MODEL) as CarModel]
	for d in cars:
		var m := CarCatalog.get_model(d.get("model"))
		if m != null:
			models.append(m)
	return _parts_for(models).filter(func(p: Part) -> bool: return p.slot != "frame" and Steps.has(self, p.slot))  # frames are welded into the car they came from


static func _parts_for(models: Array[CarModel]) -> Array[Part]:
	var pool: Array[Part] = []
	for p in PartCatalog.all():
		if p.price > 0 and models.any(func(m: CarModel): return p.fits_car(m)):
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
			"complaint": complaint_for(f), "fault": f.id, "pay": roundi(rng.randi_range(pay_range[0], pay_range[1]) * WORK_MULT.get(WorldData.region(world.region).number, 1.0)),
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
		out.append("Needs a dyno - the speed shop sells one")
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
		out.append("Found: %s - %s (%s)" % [f.display_name, f.clue, PartText.slot(f.slot)])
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
	Session.challenge_news.append_array(Challenges.customer_paid(self, j.pay))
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

## Why a second bracket tonight is refused.
const ONE_BRACKET := "One bracket a night: the field won't line up for you twice. Race one against one, or come back tomorrow"


## Pays tonight's entry for `kind` ("test", "heads_up", "bracket", "wide"); "" or why not.
## `venue_id` (scales entry and prizes by its region) and `opponent` (a call-out) are remembered for
## the settlement. `stake`: {} or {"type": "bet", "amount", "odds"} or {"type": "pink"} (check stake_refusal first).
func start_night(kind: String, venue_id := "", opponent := "", stake := {}) -> String:
	if over:
		return "Career over"
	if not ENTRY.has(kind) or kind == "road_week":
		return "Unknown event"
	if Steps.later(self, kind) != "":
		return Steps.later(self, kind)
	if on_road():
		return "You are away on Road Week"
	if not friend_stake.is_empty():
		return "Your car is at stake against %s" % friend_stake.against
	if not pending_raid.is_empty():
		return "Deal with the police first"
	if not night.is_empty():
		return "You're already racing tonight"
	if not can_race_now():
		return "Nobody races before midnight"
	if races_tonight >= NIGHT_EVENTS:
		return "That's enough racing for one night. Go home and sleep"
	if races_tonight > 0 and night_min_left() < EVENT_MIN:
		return "The meet is breaking up: everyone is going home"
	if bracket_tonight and kind in ONCE_A_NIGHT:
		return ONE_BRACKET
	var ruined := Mishap.refusal(Session.build)
	if ruined != "":
		return ruined
	var there := WorldData.venue(venue_id)
	if there != null and not world.is_open(venue_id) and not kind in Under.SPECIALS:
		return world.closed_text(venue_id)
	if there != null and there.legal and kind != "test":
		var no := Under.strip_refusal(Session.build, world.region != "finals")
		if no == "" and kind == "bracket":
			no = ClassNights.refusal(self, Session.build, there)
		if no != "":
			return no
	if impounded():
		return "Your car is impounded until the end of day %d" % world.impound_until
	if carry_hours > 0.0 and Session.build.apart:
		return "Your car is still in pieces: %.1f h of work to go, ready on day %d." % [carry_hours, ready_day()] + (" Or drive another car." if not cars.is_empty() else "")
	var mult := venue_mult(venue_id)
	var st := clean_stake(stake)
	if st.get("type") == "bet" and not can_afford(roundi(ENTRY[kind] * mult) + int(st.amount)):
		return "Not enough money for that bet"
	var fee := roundi(ENTRY[kind] * mult)
	if fee > 0 and not spend(fee, "%s entry" % kind.replace("_", "-").capitalize()):
		return "Not enough money"
	night = {"kind": kind, "venue": venue_id, "opponent": opponent, "mult": minf(MULT_MAX, mult * purse_mult) * purse_share(kind, venue_id), "pot": RaceTerms.pot(self, kind, there, opponent) if st.is_empty() else 0}
	if kind == "bracket" and ClassNights.tonight(self, there) != "":
		night["cls"] = ClassNights.tonight(self, there)
	if kind == "main_event":
		meet = {}  # one go at it
	var v := WorldData.venue(venue_id)
	if v != null and not v.legal and not v.roofed and HEAT_ADD.has(kind) and rng.randf() < world.heat_at(v.id) / 200.0:
		pending_raid = {"venue": v.id}
		_log("Police raid at " + v.display_name, 0)
		return RAIDED
	# Nothing is staked when the police end the night before the race.
	if not st.is_empty():
		night["stake"] = st
		if st.type == "bet":
			spend(int(st.amount), "Bet on tonight's race")
	return ""


## Prize money for finishing `place` (1 = won, 0 = left early) of `field` cars.
static func payout(kind: String, place: int, field: int, ladder := false) -> int:
	if place < 1:
		return 0
	match kind:
		"friendly":
			return (CALLOUT_PRIZE if ladder else FRIENDLY_PRIZE) if place == 1 else 0
		"heads_up":
			return (CALLOUT_PRIZE if ladder else STREET_PRIZE) if place == 1 else 0
		"bracket":
			return [0, 1500, 700, 300, 300][place] if place <= 4 else 0
		"main_event":
			return [0, 3500, 1600, 700, 700][place] if place <= 4 else 0
		"dial_in":
			return [0, 1000, 500, 200, 200][place] if place <= 4 else 0
		"cash_days":
			return 2000 if place == 1 else 0
		"shark_tank":
			return 1100 if place == 1 else 0
		"wide":
			var pot := ENTRY.wide * field
			return [0, roundi(pot * 0.6), roundi(pot * 0.25), roundi(pot * 0.15)][place] if place <= 3 else 0
	return 0


## Whether one-against-one races there are for a place on the ladder.
static func is_ladder(venue_id: String) -> bool:
	var v := WorldData.venue(venue_id)
	return v != null and v.legal and v.region != "finals"


## One against one pays best for a place on the ladder, and the first time you beat somebody anywhere.
## A friendly run pays like that only the first time.
func pays_well(venue_id: String, rival: String, kind := "") -> bool:
	if kind == "friendly":
		return rival != "" and not world.has_beaten(rival)
	return is_ladder(venue_id) or (rival != "" and not world.has_beaten(rival))


## What losing the last race cost, for the message after it.
var last_loss := 0


## Ends tonight's event: prize money by the result, then the day ends, or with `go_on` (when night_goes_on) the night
## goes on and you can go back to the meet. Returns what was paid.
## `decals`: the sponsors on the car that raced.
func finish_night(place: int, field: int, race_wins := 0, broke := false, driver_id := "", decals: Array = [], go_on := false) -> int:
	if night.is_empty():
		return 0
	go_on = go_on and night_goes_on()
	var against := str(night.get("opponent", ""))
	var later := later_pay()
	var pay := roundi(payout(night.kind, place, field, pays_well(str(night.get("venue", "")), against, night.kind)) * float(night.get("mult", 1.0)) * later)
	var pot := int(night.get("pot", 0))
	if place == 1:
		pay += pot
	if night.kind == "speed_run":
		pay = Under.speed_prize(float(night.get("best_mph", 0.0)))
	_night_results(place)
	RivalMemory.after_night(self, place == 1, driver_id == "")
	if night.kind == "qualifying":
		_finish_qualifying()
	elif night.kind == "friendly":
		reputation = mini(100, reputation + int(place == 1 and races_tonight == 0))
	elif not night.kind in ["test", "speed_run"]:
		team_result(race_wins, place == 1, broke, field > 2, later)
		if night.kind == GrudgeNight.KIND and place == 1:
			reputation = mini(100, reputation + GrudgeNight.REPUTATION)
		for dl in deals:
			if decals.has(dl.name):
				dl.wins += roundi(race_wins * later)
	if night.kind == "bracket" and place == 1 and is_ladder(str(night.get("venue", ""))) and str(night.get("cls", "")) == "":
		bracket_wins = bracket_wins.filter(func(d): return d > day - BRACKET_DAYS)
		bracket_wins.append(day)
	if driver_id != "" and not contract(driver_id).is_empty():
		driver_result(driver_id, place == 1, broke)
		if pay > 0:
			var share := roundi(pay * DRIVER_SHARE)
			money -= share
			_log("%s's share" % AiProfile.get_profile(driver_id).display_name, -share)
	last_bank = 0
	if night.kind != "qualifying":
		earn(pay, "Prize money (%s, P%d)" % [night.kind.replace("_", "-"), place])
		last_bank = bank_share(pay)
	if pot > 0 and place != 1:
		var lost := mini(pot, maxi(0, money))  # nobody is sent home naked
		if lost > 0:
			money -= lost
			_log("Lost the race: their share of the pot", -lost)
		last_loss = lost
	else:
		last_loss = 0
	var st: Dictionary = night.get("stake", {})
	if st.get("type") == "bet" and place == 1:
		earn(roundi(int(st.amount) * (1.0 + float(st.odds))), "Won the bet")
		bet_wait[str(night.get("opponent", ""))] = day + BET_WAIT_DAYS
	if night.kind != "test":  # a test night is practice: it doesn't count, only its time does
		races_tonight = mini(NIGHT_EVENTS, races_tonight + 1)
		bracket_tonight = bracket_tonight or night.kind in ONCE_A_NIGHT
	night = {}
	if go_on:  # the night goes on: an event takes this long
		if midnight:
			night_min = mini(night_min + EVENT_MIN, NIGHT_END_MIN)
		else:
			hours_left = maxf(0.0, hours_left - EVENT_MIN / 60.0 * day_hours() / DAY_SPAN)
	else:
		end_day()
	return pay


## Whether tonight can go on after the event being raced: back to the meet for another. Not after a stake, a main
## event, a grudge or the Undermarket's special, and only while the night lasts.
func night_goes_on() -> bool:
	if over or night.is_empty() or not AGAIN_KINDS.has(str(night.get("kind", ""))) or not (night.get("stake", {}) as Dictionary).is_empty():
		return false
	return races_tonight + int(night.kind != "test") < NIGHT_EVENTS and night_min_left() >= EVENT_MIN * 2


## Minutes left tonight before everyone goes home (by day, in tests that race at any hour: the hours left).
func night_min_left() -> int:
	if midnight:
		return NIGHT_END_MIN - night_min
	return floori(hours_left * DAY_SPAN / day_hours() * 60.0)


## Prize money of tonight's next event: the crowd has seen you already.
func later_pay() -> float:
	return LATER_PAY[clampi(races_tonight, 0, LATER_PAY.size() - 1)]


## When everyone goes home: "05:30".
static func night_end_text() -> String:
	return "%02d:%02d" % [NIGHT_END_MIN / 60, NIGHT_END_MIN % 60]


## The meet tonight in a few sentences: which event is next and what it pays, how many are left, when the night ends.
func night_note() -> String:
	if races_tonight >= NIGHT_EVENTS:
		return "That was %d events: that's the night. Home to bed." % NIGHT_EVENTS
	if races_tonight > 0 and night_min_left() < EVENT_MIN:
		return "It's %s: the meet is breaking up. Home to bed." % clock_text()
	if races_tonight == 0:
		return "Up to %d events tonight: the 2nd pays %d %%, the 3rd %d %%. One bracket a night. The meet breaks up at %s." % [NIGHT_EVENTS,
			roundi(LATER_PAY[1] * 100.0), roundi(LATER_PAY[2] * 100.0), night_end_text()]
	var out := "Event %d of %d tonight: prizes %d %% (the crowd has seen you). The meet breaks up at %s." % [races_tonight + 1, NIGHT_EVENTS,
		roundi(later_pay() * 100.0), night_end_text()]
	if bracket_tonight:
		out += " No more brackets tonight."
	if climbed_tonight:
		out += " You moved up the ladder tonight: the next place waits till tomorrow."
	return out


## Why tonight's event, once raced, ends the night, or "" when it can go on (night_goes_on).
func night_end_why() -> String:
	if night.is_empty() or night_goes_on():
		return ""
	if not (night.get("stake", {}) as Dictionary).is_empty():
		return "A race for a stake ends the night"
	if not AGAIN_KINDS.has(str(night.get("kind", ""))):
		return "This event ends the night"
	if races_tonight + int(night.kind != "test") >= NIGHT_EVENTS:
		return "That was %d events: the most in one night" % NIGHT_EVENTS
	return "It's %s: the meet breaks up at %s" % [clock_text(), night_end_text()]


## Moves to an unlocked region: $300 × its number, and the day is spent on the road.
func travel(region_id: String) -> String:
	var r := WorldData.region(region_id)
	if r == null:
		return "No such region"
	if on_road():
		return "You are away on Road Week"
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
	var absent := world.absent_at(v.id) if world.ladders.has(v.region) else []
	if place == 1 and (night.kind in ["heads_up", "friendly"] or night.kind == GrudgeNight.KIND and not night.get("helped", false)) and str(night.get("opponent", "")) != "":
		world.beat(night.opponent, TheList.tonight(self, night.opponent))
	if not v.legal:
		if not v.roofed:
			world.add_heat(v.id, HEAT_ADD.get(night.kind, 0.0) * street_noise(Session.build))
			world.street_wins += int(place == 1)
		return
	if place != 1:
		return
	if v.region == "finals" and night.kind == "bracket":
		world.won = true
		_log("Won the Grand Finals - Number 1!", 0)
	elif night.kind == "main_event":  # invited: it always counts
		world.apply_bracket_win(v.region)
		climbed_tonight = true
	elif climbed_tonight:
		return  # one place a night: the rest of the ladder heard about it and won't race you for theirs till tomorrow
	elif night.kind == "bracket":
		world.apply_bracket_win(v.region)
		climbed_tonight = true
	elif night.kind == "heads_up" and str(night.get("opponent", "")) != "":
		climbed_tonight = world.apply_callout_win(v.region, night.opponent, team_ids() + absent)


## × street heat: the louder the car, the sooner somebody calls the police. Factory pipes 1, open ones 1.5.
static func street_noise(b: CarBuild) -> float:
	return 1.0 + NOISE_HEAT * clampf((float(b.effects().get("exhaust_open", FACTORY_OPEN)) - FACTORY_OPEN) / (1.0 - FACTORY_OPEN), 0.0, 1.0)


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
func charge_forced(amount: int, text: String) -> void:
	_forced_charge(amount, text)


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
	contracts.append({"id": id, "loyalty": LOYALTY_START, "since": day})
	world.beat(id, TheList.signed(self))  # nobody has to race their own driver to get on
	_log("Signed %s (%s a week)" % [p.display_name, fmt_money(p.salary)], 0)
	return ""


func fire(id: String) -> String:
	var ct := contract(id)
	if ct.is_empty():
		return "Not on your team"
	contracts.erase(ct)
	# Paid for the days since the last payday: racing all week and letting them go before it isn't free.
	var days := days_worked(int(ct.get("since", 0)))
	var p := AiProfile.get_profile(id)
	_forced_charge(roundi(p.salary * days / 7.0), "Released %s (%d days' pay)" % [p.display_name, days])
	return ""


## A contracted driver's night: wins please them, losses and breakages in your car don't.
func driver_result(id: String, won: bool, broke: bool) -> void:
	var ct := contract(id)
	if ct.is_empty():
		return
	ct.loyalty = clampi(ct.loyalty + (8 if won else -4) - (10 if broke else 0), 0, 100)


## Reputation from a night of any car you prepared: +1 a race won, +2 the night (+4 against a whole field), −2 a breakage.
## `share`: the night's later events count less (later_pay), and only the first earns the night's bonus.
func team_result(race_wins: int, event_won: bool, broke: bool, field := false, share := 1.0) -> void:
	reputation = clampi(reputation + roundi(race_wins * share) + ((4 if field else 2) if event_won and share >= 1.0 else 0) - (2 if broke else 0), 0, 100)


## Ids of the drivers under contract (they race for you, not against you).
func team_ids() -> Array:
	return contracts.map(func(ct): return ct.id)


# --- cars ---------------------------------------------------------------------

## Places in the garage, the car you drive included.
func bays() -> int:
	return BAYS + int(has_tool("bay_3")) + int(has_tool("bay_4"))


func has_free_bay() -> bool:
	return cars.size() + 1 < bays()


## What a car is worth: what it is worth put right, less what putting it right costs (plain_value), plus its wins (CarWins).
static func car_value(b: CarBuild) -> int:
	var plain := plain_value(b)
	return plain + CarWins.bonus_on(b, plain)


## What a car is worth without its wins: its model's price (by its mileage) and what its upgrades fetch, less what it costs to
## put right: every worn part repaired (tyres by their wear), every known fault and missing part a new part, the shell welded,
## at the workshop's prices and HOUR_PAY for each hour of it (put_right). So a repair adds to a car's worth about what it
## costs with its hours, on a cheap car as on a supercar, and no buyer (dealer, stand, market) turns it into money for
## nothing. A wreck that is more work than it is worth is still worth WRECK_SHARE of its model (its parts), less its
## known faults (never under FAULTY_SHARE). An upgrade adds what a dealer pays for it new less its own repair, never
## less than nothing (so taking a worn-out one off never raises the worth).
static func plain_value(b: CarBuild) -> int:
	var base := b.model.price * CarAge.value_factor(b.km)
	var fix := _fix(b)
	return roundi(maxf(base * FAULTY_SHARE, maxf(base * WRECK_SHARE, base + fix[2] - fix[0]) - fix[1]))


## What it costs to put a car right, $: the workshop's prices plus HOUR_PAY an hour (with the tools).
static func put_right(b: CarBuild) -> float:
	var fix := _fix(b)
	return fix[0] + fix[1] + fix[3]


## [the factory parts' wear, missing parts and shell put right, the known faults put right, what the upgrades add,
## the upgrades' wear put right], $ (see plain_value).
static func _fix(b: CarBuild) -> Array[float]:
	var wear := 0.0
	var faults := 0.0
	var extras := 0.0
	var upgrades := 0.0
	var renewed := {}
	for f in b.faults:
		var fault := FaultCatalog.get_fault(f.id)
		if not f.diagnosed or fault == null or renewed.has(fault.slot):
			continue
		if f.id == Mishap.PLUG_FAULT:
			faults += Mishap.PLUGS_PRICE + Mishap.PLUGS_HOURS * HOUR_PAY
			continue
		var p: Part = b.parts.get(fault.slot)
		if p != null:  # a new part cures it (and its wear)
			faults += renew_cost(p, b.line_of(fault.slot), b.model) + Repair.labour_hours(p) * HOUR_PAY
			renewed[fault.slot] = true
	for slot in b.model.stock_parts:
		if not b.parts.has(slot):
			var stock := PartCatalog.get_part(str(b.model.stock_parts[slot]))
			if stock == null:
				wear += stock_slot_cost(b.model, slot) + float(Repair.SLOT_HOURS.get(slot, 0.5)) * HOUR_PAY
			else:  # a new one fitted: never less than the worn-out one repaired, so taking parts off never pays
				wear += maxi(stock_slot_cost(b.model, slot), renew_cost(stock, PartLine.STANDARD, b.model)) + Repair.labour_hours(stock) * HOUR_PAY
	for slot in b.parts:
		var p: Part = b.parts[slot]
		var w := float(b.wear.get(slot, 0.0))
		var cost := 0.0
		if renewed.has(slot):
			pass  # the new part for its fault is counted with the faults
		elif Repair.can_repair(p):
			cost = Repair.price(p, b.line_of(slot), w, b.model) + Repair.hours(p, w) * HOUR_PAY
		else:  # tyres wear out and are bought again
			cost = renew_cost(p, b.line_of(slot), b.model) * clampf(w, 0.0, 100.0) / 100.0
		if p.price > 0 and b.model.stock_parts.get(slot) != p.id:
			var worth := float(sell_value(make_item(p.id, 0.0, "", b.line_of(slot))))
			extras += maxf(0.0, worth - cost)
			upgrades += cost
		else:
			wear += cost
	if b.shell >= 1.0:
		wear += Chassis.mend_price(b) + Chassis.MEND_HOURS * HOUR_PAY
	return [wear, faults, extras, upgrades]


## What the dealer asks for a new one. (It is worth less the moment it leaves.)
static func new_car_price(m: CarModel) -> int:
	return roundi(m.price * NEW_CAR_MARKUP / 50.0) * 50


static func car_sell_price(b: CarBuild) -> int:
	return roundi(car_value(b) * (Under.HOT_SELL_RATE if b.origin == "hot" else CAR_SELL_RATE))


## A stored or offered car with everything invalid cleaned out, or {} if it can't be used.
static func clean_car(d) -> Dictionary:
	var b := CarSave.parse(d)
	return CarSave.to_dict(b, Livery.from_dict(d.get("livery"))) if b != null else {}


## Today's cars for sale: running used cars, and junkyard wrecks with heavy wear and hidden faults.
func roll_car_offers() -> void:
	car_offers.clear()
	for kind in CAR_OFFERS:
		for i in CAR_OFFERS[kind]:
			var b := CarBuild.stock(_market_model())
			if kind == "junkyard":
				if rng.randf() < 0.5:
					_random_upgrade(b)
				_roll_condition(b, 55.0, 90.0, rng.randi_range(1, 3))
			else:
				_roll_condition(b, 10.0, 45.0, 1 if rng.randf() < CLASSIFIED_FAULT_CHANCE else 0)
			var own := own_dice("km %s %d" % [kind, i])
			b.origin = kind
			b.km = own.randi_range(OFFER_KM[kind][0] / 100, OFFER_KM[kind][1] / 100) * 100
			var price := ceili(car_value(b) * rng.randf_range(1.0, CAR_BUY_MAX))
			car_offers.append({"kind": kind, "price": price, "car": CarSave.to_dict(b, Livery.factory(rng.randi(), b.model.id))})


## Dice for something new that may not disturb the career's own (the same seed must keep giving the same days).
func own_dice(what: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([rng.seed, day, what])
	return r


## Looks over car offer `i`: its hidden faults are told, and the price drops for them.
func inspect_offer(i: int) -> String:
	if i < 0 or i >= car_offers.size():
		return "No such offer"
	var o: Dictionary = car_offers[i]
	if o.get("inspected", false):
		return "You've already looked it over"
	if INSPECT_HOURS > hours_left + 1e-6:
		return "Not enough hours left today"
	if not spend(INSPECT_COST, "Inspected a %s" % CarCatalog.get_model(o.car.model).display_name):
		return "Not enough money"
	use_hours(INSPECT_HOURS)
	var was := car_value(CarSave.parse(o.car))
	var found := 0
	for f in o.car.faults:
		if not f.diagnosed:
			f.diagnosed = true
			found += 1
	o["inspected"] = true
	# As much off as the faults take off its worth (a new part and its hours), never below what a dealer pays.
	var now := car_value(CarSave.parse(o.car))
	o.price = maxi(car_sell_price(CarSave.parse(o.car)) + 1, roundi(int(o.price) * float(now) / maxf(1.0, was)))
	return ""


## A model for the market: cheap cars come up often, supercars rarely.
func _market_model() -> CarModel:
	var models := CarCatalog.all()
	var total := 0.0
	for m in models:
		total += 1.0 / maxf(m.price, MARKET_COMMON_PRICE)
	var at := rng.randf() * total
	for m in models:
		at -= 1.0 / maxf(m.price, MARKET_COMMON_PRICE)
		if at <= 0.0:
			return m
	return models[0]


func _random_upgrade(b: CarBuild) -> void:
	var pool := _parts_for([b.model] as Array[CarModel])
	if not pool.is_empty():
		var p: Part = pool[rng.randi_range(0, pool.size() - 1)]
		b.install(p, PartLine.for_slot(p.slot, PartLine.ORDER[rng.randi_range(0, PartLine.ORDER.size() - 1)]))


## Wears every part somewhere in the range and hides up to `faults` faults.
func _roll_condition(b: CarBuild, low: float, high: float, faults: int) -> void:
	for slot in b.parts:
		b.wear[slot] = roundf(rng.randf_range(low, high))
	var slots: Array = b.parts.keys()
	for i in faults:
		var id := _maybe_fault(slots[rng.randi_range(0, slots.size() - 1)], 1.0)
		if id != "":
			b.add_fault(id, snappedf(rng.randf_range(FaultModel.AT_MIN_M, FaultModel.AT_MAX_M), 1.0))


# --- street stakes --------------------------------------------------------------

## The share of races people think you win, from both cars' times (with the drivers' reactions).
static func win_odds(my_et: float, rival_et: float) -> float:
	return 0.5 + 0.5 * tanh((rival_et - my_et) / ODDS_SPREAD_S)


## What a bet pays per dollar: a little under even money between equal cars, much more against a quicker one, very little against a
## slower one. A tenth of a second decides.
static func bet_odds(my_et: float, rival_et: float) -> float:
	var p := win_odds(my_et, rival_et)
	return snappedf(clampf(ODDS_EVEN * (1.0 - p) / maxf(p, 0.001), ODDS_MIN, ODDS_MAX), 0.05)


## "" when `rival` takes this stake against your car `mine` at the venue, else why not.
func stake_refusal(stake: Dictionary, venue_id: String, rival: AiProfile, mine: CarBuild, odds := -1.0) -> String:
	if stake.is_empty():
		return ""
	var v := WorldData.venue(venue_id)
	if v == null:
		return "Nobody races there"
	if stake.get("type") == "bet":
		var mult := venue_mult(venue_id)
		var most := RaceTerms.bet_sum(BET_MAX, mult)
		if int(stake.get("amount", 0)) < BET_MIN or int(stake.get("amount", 0)) > most:
			return "Bets go from %s to %s here" % [fmt_money(BET_MIN), fmt_money(most)]
		if int(bet_wait.get(rival.id, 0)) > day:
			return "%s lost enough to you. No bets before day %d" % [rival.display_name, bet_wait[rival.id]]
		if int(stake.amount) > RaceTerms.bet_limit(rival, mult):
			return "%s doesn't bet more than %s" % [rival.display_name, fmt_money(RaceTerms.bet_limit(rival, mult))]
		if difficulty == "normal" and int(stake.amount) > maxi(BET_MIN, roundi(money * BET_SHARE)):
			return "Keep half of what you have: on Normal you can put %s on a race at most" % fmt_money(maxi(BET_MIN, roundi(money * BET_SHARE)))
		return ""
	if cars.is_empty() and difficulty != "hardcore":
		return "You need a second car, and a free place for theirs (the speed shop sells a bay)"
	if not has_free_bay():
		return "No free garage place for their car"
	if int(pink_wait.get(rival.id, 0)) > day:
		return "%s won't race for pinks before day %d" % [rival.display_name, pink_wait[rival.id]]
	if odds >= 0.0 and odds < PINK_MIN_ODDS:
		return "%s knows your car is quicker and keeps theirs" % rival.display_name
	if car_value(mine) < car_value(rival.own_car()) * PINK_MIN_VALUE:
		return "%s laughs: your car isn't worth enough" % rival.display_name
	return ""


static func clean_stake(st) -> Dictionary:
	if not (st is Dictionary):
		return {}
	if st.get("type") == "pink":
		return {"type": "pink"}
	if st.get("type") == "bet" and _num(st.get("amount")) and _num(st.get("odds")):
		return {"type": "bet", "amount": clampi(int(st.amount), BET_MIN, roundi(BET_MAX * MULT_MAX)), "odds": clampf(float(st.odds), ODDS_MIN, ODDS_MAX)}
	return {}


## The car a beaten rival hands over: their build and paint, a little worn.
func take_rival_car(rival: AiProfile) -> void:
	var b := rival.own_car()
	_roll_condition(b, 5.0, 30.0, 0)
	cars.append(CarSave.to_dict(b, rival.look()))
	pink_wait[rival.id] = day + PINK_WAIT_DAYS
	_log("Won %s's %s" % [rival.display_name, b.model.display_name], 0)


## The next stored car after losing the one you drove, or {} (a hardcore career without one is over).
func lose_car(to: AiProfile, model_name: String, friend := "a rival") -> Dictionary:
	_log("Lost the %s to %s" % [model_name, to.display_name if to != null else friend], 0)
	if cars.is_empty():  # a car on the stand comes home rather than the career ending
		var back := Land.recall_first(self)
		if not back.is_empty():
			cars.append(back)
	if not cars.is_empty():
		return cars.pop_front()
	if difficulty == "hardcore":
		over = true
		over_why = "car"
	return {}


# --- staff ----------------------------------------------------------------------

## Days somebody has worked since the last payday, today included (`since`: the day they started).
func days_worked(since: int) -> int:
	var from := maxi(day - (day - 1) % 7, since)
	return day - from + 1 - RoadWeek.days_off(self, from, day)


## Garage hours in a day with the staff you have.
func day_hours() -> float:
	var h := HOURS_PER_DAY
	for s in staff:
		h += STAFF[s].hours
	return h


func wages() -> int:
	var total := 0
	for s in staff:
		total += STAFF[s].wage
	return total


func hire_staff(kind: String) -> String:
	if not STAFF.has(kind):
		return "No such job"
	if staff.has(kind):
		return "You already have one"
	if reputation < STAFF[kind].rep:
		return "Needs reputation %d (you have %d)" % [STAFF[kind].rep, reputation]
	staff.append(kind)
	staff_since[kind] = day
	_log("Hired: " + kind, 0)
	return ""


func fire_staff(kind: String) -> String:
	if not staff.has(kind):
		return "They don't work here"
	staff.erase(kind)
	# The days worked since the last payday, so a week's help is never free.
	var days := days_worked(int(staff_since.get(kind, 0)))
	staff_since.erase(kind)
	_forced_charge(roundi(STAFF[kind].wage * days / 7.0), "Let the %s go (%d days' wages)" % [kind, days])
	return ""


# --- sponsors -------------------------------------------------------------------

func deal(sponsor: String) -> Dictionary:
	for dl in deals:
		if dl.name == sponsor:
			return dl
	return {}


func sign_sponsor(sponsor: String) -> String:
	if not SPONSOR_DEALS.has(sponsor):
		return "No such sponsor"
	if not deal(sponsor).is_empty():
		return "%s already sponsor you" % sponsor
	if deals.size() >= MAX_DEALS:
		return "You have two sponsors already"
	if int(sponsor_wait.get(sponsor, 0)) > day:
		return "%s won't talk to you before day %d" % [sponsor, sponsor_wait[sponsor]]
	if reputation < SPONSOR_DEALS[sponsor].rep:
		return "%s want reputation %d (you have %d)" % [sponsor, SPONSOR_DEALS[sponsor].rep, reputation]
	deals.append({"name": sponsor, "wins": 0, "misses": 0, "fresh": true})
	_log("Signed with " + sponsor, 0)
	return ""


func drop_sponsor(sponsor: String) -> String:
	var dl := deal(sponsor)
	if dl.is_empty():
		return "%s don't sponsor you" % sponsor
	deals.erase(dl)
	reputation = maxi(0, reputation - 2)
	sponsor_wait[sponsor] = day + SPONSOR_WAIT_DAYS
	_log("Dropped " + sponsor, 0)
	return ""


## Payday: sponsors whose weekly wins were met pay; two missed weeks in a row and they leave.
func _sponsors_pay() -> void:
	for dl in deals.duplicate():
		var terms: Dictionary = SPONSOR_DEALS[dl.name]
		if dl.wins >= terms.wins:
			money += terms.pay
			_log("Sponsor: " + dl.name, terms.pay)
			dl.misses = 0
		elif not dl.fresh:
			dl.misses += 1
			_log("%s: %d of %d wins - no pay" % [dl.name, dl.wins, terms.wins], 0)
		dl.fresh = false
		dl.wins = 0
		if dl.misses >= 2:
			deals.erase(dl)
			reputation = maxi(0, reputation - 5)
			sponsor_wait[dl.name] = day + SPONSOR_WAIT_DAYS
			_log(dl.name + " left you", 0)


# --- two-night meets --------------------------------------------------------------

## Why you can't run qualifying now, or "" (Fridays at a region's strip).
func qualifying_refusal(venue_id: String) -> String:
	var v := WorldData.venue(venue_id)
	if v == null or not v.legal or v.region == "finals":
		return "Meets run at the region's strip"
	if weekday() != "Fri":
		return "Qualifying is on Friday nights"
	return ""


func main_event_refusal(venue_id: String) -> String:
	var v := WorldData.venue(venue_id)
	if meet.is_empty():
		return "Qualify first (Friday night at the strip)"
	if v == null or not v.legal or v.region != meet.region:
		return "Your place is at the %s strip" % WorldData.region(meet.region).display_name
	return ""


## A timed qualifying pass; the best one counts.
func qualify_pass(et: float) -> void:
	if night.get("kind") == "qualifying" and et > 0.0:
		night["best_et"] = minf(et, float(night.get("best_et", INF)))


## Ranks your best pass among the region's drivers; the best eight go through.
func _finish_qualifying() -> void:
	var et := float(night.get("best_et", INF))
	var v := WorldData.venue(str(night.venue))
	meet = {}
	if et == INF or v == null:
		meet_note = "no time set - you didn't qualify"
		return
	var runs := [{"id": "player", "et": et}]
	for p in _meet_rivals(v.region):
		var spec := conditions.apply(p.build().to_spec(), Lanes.SOLO)  # one at a time, in the same lane as you
		runs.append({"id": p.id, "et": AiDriver.typical_et(p, spec, v.finish_m) + rng.randf_range(0.0, 0.05)})
	runs.sort_custom(func(a, b): return a.et < b.et)
	var order := runs.map(func(r): return r.id)
	var place := order.find("player") + 1
	if place > MEET_FIELD:
		meet_note = "%.3f s was too slow to qualify" % et
		_log("Didn't qualify (%.3f s)" % et, 0)
		return
	meet = {"region": v.region, "until": day + MEET_DAYS, "et": et, "order": order.slice(0, MEET_FIELD)}
	meet_note = "Qualified #%d with %.3f s - main event next dry night" % [place, et]
	_log("Qualified #%d (%.3f s)" % [place, et], 0)


## Who turns up to qualify: the region's drivers not on your team, and guests from elsewhere so there are
## always at least eight cars to beat.
func _meet_rivals(region_id: String) -> Array[AiProfile]:
	var out: Array[AiProfile] = []
	for p in AiProfile.for_region(region_id):
		if contract(p.id).is_empty():
			out.append(p)
	for r in WorldData.regions():
		if r.id == region_id or r.id == "finals":
			continue
		for p in AiProfile.for_region(r.id):
			if out.size() < MEET_FIELD and contract(p.id).is_empty() and not out.has(p):
				out.append(p)
	return out


static func _clean_meet(m) -> Dictionary:
	if not (m is Dictionary) or not _num(m.get("until")) or not _num(m.get("et")) or not (m.get("order") is Array) \
			or not (m.get("region") is String) or WorldData.region(m.region) == null:
		return {}
	var order := []
	for id in m.order:
		if not (id is String) or order.has(id) or (id != "player" and AiProfile.get_profile(id) == null):
			return {}
		order.append(id)
	if not order.has("player") or order.size() < 2 or order.size() > MEET_FIELD:
		return {}
	return {"region": m.region, "until": int(m.until), "et": float(m.et), "order": order}
