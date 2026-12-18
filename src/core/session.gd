extends Node
## Autoload "Session": the player's car build and last run, shared by the garage and race scenes.
## The build is saved as versioned JSON; anything invalid on load falls back to the stock build.

const SAVE_VERSION := 5
const CAREER_SAVE := "user://career.json"
const DEFAULT_SAVE := "user://build.json"
const MODEL_PATH := "res://data/cars/models/vortek_stinger_gt.tres"

var save_path := DEFAULT_SAVE
## True once the saved build has been read from disk (the garage does it on first open).
var loaded_from_disk := false
var build: CarBuild
var last_log: DataLog = null
var last_slip_lines: Array[String] = []
## What to do about the breakdown of the last run, or "" (Mishap.after).
var advice := ""
## Set when a save existed but could not be used; the garage shows it.
var load_warning := ""
## The race event in progress (heads-up, bracket, 8-wide), or null for a solo run.
var event: RaceEvent = null
## Garage work done so far (diagnosis tests, replacements); charged once the career exists.
var workshop_money := 0
var workshop_hours := 0.0
## Tonight's weather and track (standard until the player rolls a night).
var conditions := Conditions.standard()
## How your car and your driver look.
var livery := Livery.new()
var driver_look := DriverLook.new()
## The career being played, or null in the sandbox garage.
var career: Career = null
## Contracted driver sent to race your car ("" = you drive).
var driver_id := ""
## The driver picked for tonight, while you are out on a test drive.
var driver_back := ""
## Passes run on tonight's career test night (3 allowed).
var test_passes := 0
## The ghost to race on solo passes (Ghost data), or {}.
var ghost := {}
## Venue picked on the RACE tab ("" = the first one available); kept while scenes change.
var venue_id := ""
## What the last settled race night paid ("" when shown); the garage shows it.
var last_night_message := ""
## You are under the town: the races are the Undermarket's.
var underground := false
## The sandbox has no clock: the time of day you picked.
var sandbox_phase := "night"
## Where you were when you left the garage screen (Places.ALL).
var place := "garage"
## Challenges finished since the garage last told.
var challenge_news: Array[String] = []
## Tonight's event is paid but the night goes on (Career.night_goes_on): back to the meet for another, or home and
## the day ends (close_night). Not saved: a game closed now wakes up in the garage, at night.
var night_open := false
## The day that night belongs to: once the day has ended some other way (travel, sleep), it is over.
var night_open_day := 0


func _init() -> void:
	reset_to_stock()


## The first thing that runs: in a browser, who plays and which career is theirs (Net asks for it next).
func _ready() -> void:
	if Web.on():
		Web.start()
	elif Preview.on() and DisplayServer.get_name() != "headless":
		Preview.bring_career()


func model() -> CarModel:
	return load(MODEL_PATH)


## Loads the saved build the first time it is called; later calls keep the in-memory build.
func ensure_loaded() -> void:
	if loaded_from_disk:
		return
	loaded_from_disk = true
	load_build()


## Wear and maybe a new fault after one of the player's runs (only runs that left the line), then save.
## Returns the new fault id or "".
## Pays for garage work: in a career from its money and today's hours (check can_work first);
## in the sandbox it only adds to the running totals. Saves.
func charge(money: int, hours: float, what := "Workshop", spanning := false) -> void:
	if career != null:
		if money > 0:
			career.spend(money, what)
		if hours > 0.0:
			if spanning:
				career.use_hours_spanning(hours)
				if career.carry_hours > 0.0:
					build.apart = true
			else:
				career.use_hours(hours)
	else:
		workshop_money += money
		workshop_hours += hours
	save_build()


## "" when the work can be done now, else why not (career only; the sandbox has no limits).
## `spanning`: long work may run into tomorrow, it only needs some hours left today.
func can_work(hours: float, money := 0, spanning := false) -> String:
	if career == null:
		return ""
	if career.over:
		return "Career over"
	if not career.friend_stake.is_empty():
		return "Your car is at stake against %s" % career.friend_stake.against
	if career.on_road():
		if money > 0:
			return "No shop and no workshop out here: only what is in the boot"
		if hours > career.hours_left + 1e-6:
			return "Not enough hours left tonight: it takes %.1f h and you have %.1f" % [hours, career.hours_left]
	if (spanning and hours > 0.0 and career.hours_left <= 0.0) or (not spanning and hours > career.hours_left + 1e-6):
		return "Not enough hours left today: it takes %.1f h and you have %.1f. End the day for a fresh start" % [hours, career.hours_left]
	if money > career.money:
		return "Not enough money: %s short. The diner has paying jobs" % Career.fmt_money(money - career.money)
	return ""


## Tonight's weather: the career's forecast, or the sandbox night.
## The next race is the lesson (Lesson); afterwards the saved career goes on, if that is where it came from.
var lesson := false
var lesson_then_career := false


func begin_lesson(then_career: bool) -> void:
	var mine := build
	var look := livery
	enter_sandbox()
	if then_career:  # in the car you just chose; nothing of this is saved
		build = mine
		livery = look
	event = null
	test_drive_m = 0.0
	Net.pending_race = {}
	lesson = true
	lesson_then_career = then_career


## Back to where the lesson was started from: the scene to go to.
func end_lesson() -> String:
	lesson = false
	if lesson_then_career and load_career():
		return "res://src/garage/garage.tscn"
	enter_sandbox()  # its own car again
	return "res://src/menu/title.tscn"


## A test drive over this many metres (TestGround); 0 = no, a race or a test night.
var test_drive_m := 0.0
## Best of this session's test drives: "model metres" -> {"et", "mph"}.
var test_bests := {}


## Keeps a test drive's time if it is the best of this car over that distance.
func note_test(run: DragRun) -> void:
	if run == null or run.timeslip == null or not run.timeslip.is_complete():
		return
	var key := "%s %d" % [build.model.id, roundi(run.finish_m)]
	var et := run.timeslip.et_s()
	if et > 0.0 and (not test_bests.has(key) or et < float(test_bests[key].et)):
		test_bests[key] = {"et": et, "mph": run.timeslip.mph(), "ghost": Ghost.of(run, livery, true).merged({"name": "You"}, true)}


func test_best(m: float) -> Dictionary:
	return test_bests.get("%s %d" % [build.model.id, roundi(m)], {}) if build != null else {}


## The ghost in test drives: NextGhost.NOBODY, BEST or NEXT.
var test_against := NextGhost.NOBODY


# --- today's run (TodaysRun) -----------------------------------------------------------

## What is put aside while you drive the car of the day: nothing of yours is touched, and nothing is saved until it is back.
const ASIDE: PackedStringArray = ["build", "livery", "career", "conditions", "event", "ghost", "venue_id", "driver_id", "test_drive_m", "last_log", "last_slip_lines",
	"advice", "underground", "sandbox_phase", "test_passes", "lesson"]
## {"day", "back": the scene to go back to, "kept": {...}} while it is on.
var _today := {}


func is_today() -> bool:
	return not _today.is_empty()


## The date being driven, or -1.
func today_day() -> int:
	return _today.get("day", -1)


func today_back() -> String:
	return _today.get("back", "res://src/menu/title.tscn")


## Puts the car of the day in the place of yours. `back`: the scene to come back to. "" or why not.
func begin_today(back: String) -> String:
	if is_today():
		end_today()
	if not Net.my_room().is_empty():
		return "Leave the friends room first"
	var day := TodaysRun.today()
	if TodayBook.mine().tries_left(day) <= 0:
		return "No tries left today"
	var kept := {}
	for f in ASIDE:
		kept[f] = get(f)
	_today = {"day": day, "back": back, "kept": kept}
	var p := TodaysRun.plan(day)
	career = null
	event = null
	lesson = false
	driver_id = ""
	test_drive_m = 0.0
	ghost = {}
	underground = false
	sandbox_phase = "night"
	build = TodaysRun.build(p)
	livery = TodaysRun.look(day)
	conditions = p.cond
	venue_id = p.venue
	return ""


## Everything of yours is back as it was. Whether there was anything to bring back.
func end_today() -> bool:
	if not is_today():
		return false
	for f in ASIDE:
		set(f, _today.kept[f])
	_today = {}
	Net.send_car()  # friends see yours again
	return true


## The last place you were at, for how long the drive to the next one is.
var last_stop := "garage"


func tonight() -> Conditions:
	return career.conditions if career != null else conditions


## "morning", "day", "evening" or "night".
func phase() -> String:
	return career.phase() if career != null else sandbox_phase


## Tonight's weather as it is at a venue: prepared at a strip, not on the street, and always the same under the ground.
func night_at(v: Venue) -> Conditions:
	if v == null or v.legal:
		return tonight()
	if not v.roofed:
		return tonight().street()
	var c := Conditions.standard()
	c.lane_grip = tonight().lane_grip.duplicate()
	c.lane_bump = tonight().lane_bump.duplicate()
	c.air_c = 14.0
	c.humidity_pct = 70.0
	c.track_c = 24.0
	c.prepped = false
	return c


## Ends a career race night once: prize money by the human's real result (an eliminated player
## still gets their place: the AI-only rest of the event is run now), then the day ends and it saves.
## Returns {"kind", "pay"}, or {} when no night is pending.
## `keep`: the night goes on if it can (Career.night_goes_on), for the player to choose: the meet, or home.
func settle_career_night(keep := false) -> Dictionary:
	if career == null or career.night.is_empty() or not career.night.has("kind") or not career.pending_raid.is_empty():
		return {}
	keep = keep and career.night_goes_on()
	if career.night.kind == "road_week":  # passes on Road Week end no day
		RoadWeek.back(career)
		save_build()
		return {}
	var place := 0
	var field := 1
	if event != null:
		if not event.is_done() and not event.human_alive():
			event.pending_human_race()
		place = event.human_place()
		field = event.entrants.size()
	var kind: String = career.night.kind
	var wins := event.human_race_wins if event != null else 0
	var broke := event.human_broke if event != null else false
	var drv := event.driver_id if event != null else ""
	var pink: bool = career.night.get("stake", {}).get("type") == "pink"
	var rival := AiProfile.get_profile(str(career.night.get("opponent", "")))
	var raced: bool = career.night.get("raced", false)
	var on_day := career.day
	var at := str(career.night.get("venue", ""))
	var v := WorldData.venue(at)
	var ladder: String = v.region if v != null and career.world.ladders.has(v.region) else ""
	var rank := career.world.rank_of_player(ladder) if ladder != "" else 0
	var open := career.world.unlocked.size()
	var champion := career.world.won
	var stake: Dictionary = career.night.get("stake", {})
	var share := career.later_pay()
	var had_climbed := career.climbed_tonight
	var nth := career.races_tonight + 1
	var pay := career.finish_night(place, field, wins, broke, drv, livery.sponsors, keep)
	night_open = keep
	night_open_day = career.day
	if kind == GrudgeNight.KIND and place == 1:
		pay = int(stake.get("amount", 0))  # (the bet paid it)
	if not keep:
		place_after_night()
	var climbed := ""
	if ladder != "" and career.world.rank_of_player(ladder) < rank:
		climbed = ". You are now number %d of %d in %s" % [career.world.rank_of_player(ladder), career.world.ladders[ladder].size(), WorldData.region(ladder).display_name]
	elif had_climbed and place == 1 and Career.is_ladder(at) and kind in ["bracket", "heads_up"]:
		climbed = ". No new place on the ladder: one a night"
	if career.event.get("id") == "black_card" and (career.world.unlocked.size() > open or career.world.won and not champion):
		career.world.found_under = false  # one thing at a time: it comes tomorrow
	if not career.over and career.world.unlocked.size() > open:
		career.event = {"id": "new_region", "n": 0, "name": WorldData.region(career.world.unlocked[-1]).display_name}
	elif not career.over and career.world.won and not champion:
		career.event = {"id": "champion", "n": 0, "name": ""}
	if raced and kind != "test":
		career.records.races[-1].pay = pay
	elif not raced and (event != null or not kind in ["test", "qualifying", "speed_run", "road_week"]):  # left before the line, or closed the game: it counts as lost
		career.records.add_race({"round": career.round_no, "day": on_day, "venue": at, "kind": kind, "rival": rival.id if rival != null else "", "won": false, "place": field, "of": field, "et": -1.0,
			"rt": -1.0, "mph": -1.0, "finish": event.finish_m if event != null else (v.finish_m if v != null else Timeslip.QUARTER_M), "car": build.model.id, "pay": 0})
	last_night_message = ("Race over (%s): %s" if keep else "Night over (%s): %s") % [kind.replace("_", "-"), "won " + Career.fmt_money(pay) if pay > 0 else ("lost, and paid " + Career.fmt_money(career.last_loss) if career.last_loss > 0 else "no prize money")]
	if pay > 0 and share < 1.0 and kind != "speed_run":
		last_night_message += (" (%d %%: second race tonight)" if nth == 2 else " (%d %%: third race tonight)") % roundi(share * 100.0)
	if kind == GrudgeNight.KIND:
		last_night_message = GrudgeNight.message(place == 1, stake, rival)
	if career.last_bank > 0:
		last_night_message += ". The bank kept %s of it for your loan" % Career.fmt_money(career.last_bank)
	last_night_message += climbed
	if kind == "qualifying":
		last_night_message = "Night over: " + career.meet_note
	if pink:
		last_night_message += _settle_pink(place == 1, rival)
	save_build()
	return {"kind": kind, "pay": pay, "night_on": keep}


## Home after a night that could have gone on: the day ends.
func close_night() -> void:
	if not night_open:
		return
	night_open = false
	if career != null and career.night.is_empty() and not career.over and career.day == night_open_day:
		career.end_day()
		place_after_night()
		save_build()


## The car you drive won a race: one more for its record and the marks on its side. `fame`: CarWins.fame_for.
func count_win(fame: float) -> void:
	CarWins.add(build, fame)
	livery.wins = build.wins


## A race ends the day: you wake up at home.
func place_after_night() -> void:
	place = "garage"
	underground = false


## A race of the career is over: into the statistics, and the challenges look at it. `info`: "kind", "rival" (driver id),
## "won", "place", "of", "margin" (s to the next car), "event_won". Returns the challenges it finished.
func record_race(run: DragRun, info: Dictionary) -> Array[String]:
	if career == null or run == null:
		return [] as Array[String]
	var slip := run.timeslip
	var finished := slip != null and slip.is_complete()
	var venue := str(career.night.get("venue", ""))
	var v := WorldData.venue(venue)
	var timed: bool = not info.get("no_times", false)  # on a grudge night nobody knows
	var et := slip.et_s() if finished and timed else -1.0
	var before := career.records.best(run.finish_m)
	career.records.add_race({"round": career.round_no, "day": career.day, "venue": venue, "kind": info.kind, "rival": info.get("rival", ""), "won": info.get("won", false),
		"place": int(info.get("place", 0)), "of": int(info.get("of", 1)), "et": et, "rt": slip.reaction_time_s() if slip != null and slip.has_left() and timed else -1.0,
		"mph": slip.mph() if finished and timed else -1.0, "finish": float(info.get("finish", run.finish_m)), "car": build.model.id, "pay": 0})
	if not career.night.is_empty():  # a test drive or a lesson has no night to mark
		career.night["raced"] = true
	if slip != null and slip.has_left() and not slip.red_light() and run.tree != null and run.tree.type != ChristmasTree.TreeType.FLAG and not info.get("hired", false):
		RivalMemory.note_start(career, run.launch_time_s() - run.tree.green_time_s() - AiDriver.LIGHT_REACTION_S)  # how quick you are at the lights
	var ups := run.car.shift_log.filter(func(s): return s.quality != "down")
	var rival := AiProfile.get_profile(info.get("rival", "")) if info.get("rival", "") != "" else null
	var done := Challenges.race(career, {"hired": info.get("hired", false), "won": info.get("won", false), "street": v != null and not v.legal, "rival_skill": rival.skill if rival != null else 0,
		"finished": finished, "red_light": slip == null or slip.red_light(), "reaction": slip.reaction_time_s() if slip != null and slip.has_left() and timed else 9.0,
		"used_nos": run.data_log.nos.has(true), "shifts": ups.size(), "perfect": ups.all(func(s): return s.quality == "perfect"), "km": build.km,
		"origin": build.origin, "category": build.model.category, "kind": info.kind, "margin": float(info.get("margin", 9.0)), "event_won": info.get("event_won", false),
		"best": finished and timed and not before.is_empty() and et < float(before.et)})
	if not done.is_empty():
		save_build()  # what was announced is paid, whatever happens next
	return done


## The car changes hands after a pink-slip race. Returns what to tell the player.
func _settle_pink(won: bool, rival: AiProfile) -> String:
	if won and rival != null:
		career.take_rival_car(rival)
		return " - %s's car is yours" % rival.display_name
	if won:
		return ""
	var lost := build.model.display_name
	var next := career.lose_car(rival, lost)
	if next.is_empty():
		return " - you lost the %s%s" % [lost, ", your last car" if career.over else ""]
	_drive(next)
	return " - you lost the %s" % lost


func _drive(car: Dictionary) -> void:
	build = CarSave.parse(car)
	livery = Livery.from_dict(car.get("livery"))
	livery.wins = build.wins


# --- stakes against friends -------------------------------------------------------

## Why you can't race a friend for this stake, or "".
func friend_stake_refusal(stake: Dictionary) -> String:
	if career == null or career.over:
		return "Stakes are for careers - load yours first"
	if not career.night.is_empty() or not career.pending_raid.is_empty():
		return "Finish tonight's business first"
	if not career.friend_stake.is_empty():
		return "Your car is already at stake against %s" % career.friend_stake.against
	if career.impounded():
		return "Your car is impounded until the end of day %d" % career.world.impound_until
	if career.on_road():
		return "You are away on Road Week"
	if stake.get("type") == "bet":
		return "" if career.can_afford(int(stake.amount)) else "Not enough money for that bet"
	if career.cars.is_empty() and career.difficulty != "hardcore":
		return "You need a second car, and a free place for theirs (the speed shop sells a bay)"
	return "" if career.has_free_bay() else "No free garage place for their car"


## What you agree to when you accept a stake: this career and this car, as they are now.
func stake_ticket(stake: Dictionary) -> Dictionary:
	return {"stake": stake, "career": career, "car": CarSave.for_stake(CarSave.to_dict(build, livery))}


## The server wants to start a race for a stake. If everything is still as agreed the car is locked, bet money is put
## aside and it is saved at once (so closing the game can't undo it). Returns "" or why it can't be held.
func begin_friend_stake(msg: Dictionary, ticket: Dictionary) -> String:
	if not (msg.get("id") is String) or ticket.is_empty() or career == null or ticket.career != career:
		return "That stake was agreed with another garage"
	var st: Dictionary = ticket.stake
	var amount := int(st.get("amount", 0))
	if msg.get("type") != st.type or int(msg.get("amount", 0)) != amount:
		return "The stake isn't the one you agreed to"
	if CarSave.for_stake(CarSave.to_dict(build, livery)) != ticket.car:
		return "You agreed to race another car"
	var why := friend_stake_refusal(st)
	if why != "":
		return why
	career.friend_stake = {"id": msg.id, "server": str(msg.get("server", "")), "type": st.type, "amount": amount,
		"me": str(msg.get("you", "")), "against": str(msg.get("against", "?"))}
	if amount > 0:
		career.spend(amount, "Bet against %s" % career.friend_stake.against)
	if save_build() != OK:
		if amount > 0:
			career.earn(amount, "Bet called off")
		career.friend_stake = {}
		return "The game couldn't be saved"
	return ""


## The server's word on a stake. Returns what to tell the player ("" = not ours, or settled before).
func settle_friend_stake(msg: Dictionary) -> String:
	if career == null or career.friend_stake.is_empty() or not (msg.get("id") is String) or msg.id != career.friend_stake.id:
		return ""
	var void_it: bool = msg.get("void") is bool and msg.void
	if not void_it and not (msg.get("winner") is String):
		return ""
	var st := career.friend_stake
	career.friend_stake = {}
	var note := ""
	if void_it:
		if st.amount > 0:
			career.earn(st.amount, "Bet called off")
		note = "The race against %s was called off - everyone keeps theirs" % st.against
	elif str(msg.get("winner", "")).to_lower() == st.me.to_lower():
		note = "You won the bet against %s: %s" % [st.against, Career.fmt_money(st.amount)]
		if st.type == "bet":
			career.earn(st.amount * 2, "Won the bet against " + st.against)
		else:
			var car := Career.clean_car(msg.get("car"))
			if not car.is_empty():
				car.erase("fame")  # its wins came with it, its name stays where it was made (CarWins)
				career.cars.append(car)
			note = "You won %s's car" % st.against
	elif st.type == "bet":
		note = "You lost the bet against %s" % st.against
	else:
		var lost := build.model.display_name
		var next := career.lose_car(null, lost, st.against)
		if not next.is_empty():
			_drive(next)
		note = "You lost the %s to %s" % [lost, st.against]
	save_build()
	return note


## The server never answers: the stake counts as lost.
func give_up_friend_stake() -> String:
	if career == null or career.friend_stake.is_empty():
		return ""
	return settle_friend_stake({"id": career.friend_stake.id, "winner": ""})


## Why cars can't be swapped or traded now, or "".
func _garage_closed() -> String:
	if career == null:
		return "Career only"
	if career.over:
		return "Career over"
	if not career.friend_stake.is_empty():
		return "Your car is at stake against %s" % career.friend_stake.against
	if not career.night.is_empty():
		return "Your car is entered in tonight's race"
	if career.on_road():
		return "You are away on Road Week"
	return ""


## Swaps the car you drive with stored car `i`.
func drive_car(i: int) -> String:
	var why := _garage_closed()
	if why == "" and (i < 0 or i >= career.cars.size()):
		why = "No such car"
	if why != "":
		return why
	var next: Dictionary = career.cars[i]
	career.cars[i] = CarSave.to_dict(build, livery)
	_drive(next)
	save_build()
	return ""


## Sells stored car `i` (the one you drive can't be sold).
func sell_car(i: int) -> String:
	var why := _garage_closed()
	if why == "" and (i < 0 or i >= career.cars.size()):
		why = "No such car"
	if why == "" and career.cars[i].get("apart", false):
		why = "That car is still in pieces"
	if why != "":
		return why
	var b := CarSave.parse(career.cars[i])
	career.cars.remove_at(i)
	career.earn(Career.car_sell_price(b), "Sold the " + b.model.display_name)
	save_build()
	return ""


## Buys today's car offer `i` into a free garage place.
func buy_car(i: int) -> String:
	var why := _garage_closed()
	if why == "" and (i < 0 or i >= career.car_offers.size()):
		why = "No such offer"
	if why == "" and not career.has_free_bay():
		why = "No free garage place - sell a car or buy a bay in the speed shop"
	if why == "":
		why = can_work(0.0, int(career.car_offers[i].price))
	if why != "":
		return why
	var o: Dictionary = career.car_offers[i]
	career.car_offers.remove_at(i)
	career.spend(int(o.price), "Bought a %s (%s)" % [CarCatalog.get_model(o.car.model).display_name, o.kind])
	career.cars.append(o.car)
	save_build()
	return ""


## Buys a new car from the dealer into a free garage place, in the paint on show.
func buy_new_car(id: String) -> String:
	var why := _garage_closed()
	var m := CarCatalog.get_model(id)
	if why == "" and m == null:
		why = "No such car"
	if why == "" and not career.has_free_bay():
		why = "No free garage place - sell a car or buy a bay in the speed shop"
	if why == "":
		why = can_work(0.0, Career.new_car_price(m))
	if why != "":
		return why
	var b := CarBuild.brand_new(m)
	b.warranty_day = career.day + Career.WARRANTY_DAYS
	career.spend(Career.new_car_price(m), "Bought a new " + m.display_name)
	career.cars.append(CarSave.to_dict(b, CarThumb.factory_paint(id)))
	save_build()
	return ""


## Has today's car offer `i` looked over before buying.
func inspect_car(i: int) -> String:
	var why := _garage_closed()
	if why == "":
		why = career.inspect_offer(i)
	if why == "":
		save_build()
	return why


## The part in `slot` is replaced free: a known fault in a factory part of a car under warranty.
func under_warranty(slot: String) -> bool:
	if career == null or build.warranty_day < career.day or not build.parts.has(slot) or build.model.stock_parts.get(slot) != build.parts[slot].id:
		return false
	return build.faults.any(func(f): return f.diagnosed and FaultCatalog.get_fault(f.id).slot == slot)


## A new career: fresh stock car, paint and driver, its own save file.
## `starter`: which of the four first cars (Starters), "" = the first.
func start_career(difficulty: String, seed := -1, starter := "") -> void:
	if career_exists() and peek_career() == null:
		DirAccess.copy_absolute(CAREER_SAVE, CAREER_SAVE + ".bad")  # a save this version can't read may still be saved by hand
	livery = Livery.new()
	driver_look = DriverLook.new()
	venue_id = ""
	driver_id = ""
	reset_to_stock()
	career = Career.create(difficulty, seed if seed >= 0 else Time.get_ticks_usec())
	career.steps = Steps.enabled
	if starter != "":
		build = Starters.build(starter)
		livery = Starters.look(starter)
		career.money += int(Starters.of(starter).cash)
	workshop_money = 0
	workshop_hours = 0.0
	event = null
	underground = false
	challenge_news.clear()
	last_night_message = ""
	night_open = false
	place = "garage"
	last_stop = "garage"
	save_path = CAREER_SAVE
	loaded_from_disk = true
	save_build()


## After the Grand Finals: the ladders from the bottom again, with the car you drive, your tools, your look and your statistics.
## Everything else stays behind. "" or why not.
func start_new_game_plus(seed := -1) -> String:
	if career == null or not career.world.won or career.over:
		return "Win the Grand Finals first"
	if not career.night.is_empty() or not career.friend_stake.is_empty():
		return "Finish what is at stake first"
	if career.on_road():
		return "Come home from Road Week first"
	var old := career
	career = Career.create(Legend.DIFFICULTY, seed if seed >= 0 else Time.get_ticks_usec())
	career.round_no = old.round_no + 1
	career.money = Legend.MONEY
	career.tools = old.tools.duplicate()
	career.records = old.records
	build.warranty_day = 0
	build.apart = false
	venue_id = ""
	driver_id = ""
	event = null
	challenge_news.clear()
	last_night_message = ""
	place = "garage"
	save_build()
	return ""


func career_exists() -> bool:
	return SafeFile.exists(CAREER_SAVE)


## The saved career without loading it (null if missing or damaged).
func peek_career() -> Career:
	if not career_exists():
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(CAREER_SAVE)) != OK or not (json.data is Dictionary) or _too_new(json.data):
		return null
	return Career.from_dict(json.data.get("career"))


## Whether the career save was written by a newer version of the game: it is never read, nor saved over (start_career
## keeps it as .bad).
func career_too_new() -> bool:
	if not career_exists():
		return false
	var json := JSON.new()
	return json.parse(FileAccess.get_file_as_string(CAREER_SAVE)) == OK and _too_new(json.data)


static func _too_new(d) -> bool:
	return d is Dictionary and (d.get("version") is float or d.get("version") is int) and int(d.version) > SAVE_VERSION


## Loads the career save; false (and no career) if it is missing or damaged.
func load_career() -> bool:
	venue_id = ""
	driver_id = ""
	career = null
	if not career_exists():
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(CAREER_SAVE)) != OK or not (json.data is Dictionary):
		return false
	var c := Career.from_dict(json.data.get("career"))
	if c == null or not build_from_dict(json.data):
		reset_to_stock()
		return false
	career = c
	event = null
	underground = false
	night_open = c.races_tonight > 0 and c.night.is_empty() and c.pending_raid.is_empty() and not c.over  # saved between two events: the meet, or home
	night_open_day = c.day
	save_path = CAREER_SAVE
	loaded_from_disk = true
	return true


## The free sandbox garage (its own save).
func enter_sandbox() -> void:
	venue_id = ""
	driver_id = ""
	career = null
	event = null
	underground = false
	night_open = false
	save_path = DEFAULT_SAVE
	loaded_from_disk = false
	livery = Livery.new()  # a first visit doesn't take the career's paint and driver along
	driver_look = DriverLook.new()
	ensure_loaded()


## Your car as it goes to the line: on pump petrol when there is no money for the fuel it is tuned for.
func race_spec() -> CarSpec:
	var want := build.tune.fuel
	build.tune.fuel = Fuel.burns(build, career)
	var s := build.to_spec()
	build.tune.fuel = want
	return s


## `night`, `venue` and `by` (a hired driver's name) go into the car's notebook with the times.
func after_run(run: DragRun, seed := -1, night: Conditions = null, venue := "", by := "") -> String:
	advice = ""
	if is_today() or run == null or run.timeslip == null or not run.timeslip.has_left():
		return ""
	if not lesson and (event == null or not event.no_times):
		Notebook.write(build, run, night if night != null else tonight(), venue, career.day if career != null else 0, by)
	if career != null and by == "" and not lesson and run.timeslip.is_complete():
		career.records.note_row(run, career.day, build.model.id, venue)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed if seed >= 0 else Time.get_ticks_usec()
	var want := build.tune.fuel
	build.tune.fuel = Fuel.burns(build, career)
	if career != null and Fuel.price(build.tune.fuel, career) > 0:
		career.spend(Fuel.price(build.tune.fuel, career), "Fuel: " + str(Fuel.of(build.tune.fuel).name))
	var id := FaultModel.after_run(build, run.data_log, rng)
	advice = Mishap.after(build, run)
	build.plugs = Plugs.after(build, run.car.spec)
	build.tune.fuel = want
	save_build()
	return id


func reset_to_stock() -> void:
	build = CarBuild.stock(model())


func build_to_dict() -> Dictionary:
	var d := CarSave.to_dict(build, livery)
	d["version"] = SAVE_VERSION
	d["workshop"] = {"money": workshop_money, "hours": workshop_hours}
	d["conditions"] = conditions.to_dict()
	d["driver"] = driver_look.to_dict()
	if career != null:
		d["career"] = career.to_dict()
	return d


## Replaces the build with `d`; on any problem keeps a stock build and returns false.
func build_from_dict(d) -> bool:
	var loaded := _parse(d)
	if loaded == null:
		reset_to_stock()
		return false
	build = loaded
	livery = Livery.from_dict(d.get("livery"))
	livery.wins = build.wins
	driver_look = DriverLook.from_dict(d.get("driver"))
	var c := Conditions.from_dict(d.get("conditions"))
	conditions = c if c != null else Conditions.standard()
	var w = d.get("workshop")
	workshop_money = 0
	workshop_hours = 0.0
	if w is Dictionary:
		if (w.get("money") is float or w.get("money") is int) and is_finite(float(w.money)):
			workshop_money = maxi(0, int(w.money))
		if (w.get("hours") is float or w.get("hours") is int) and is_finite(float(w.hours)):
			workshop_hours = maxf(0.0, float(w.hours))
	return true


func save_build(path := "") -> Error:
	if is_today():
		return OK  # that car and that night aren't yours to keep
	var to := path if path != "" else save_path
	var text := JSON.stringify(build_to_dict(), "  ")
	var err := SafeFile.write(to, text)
	if err == OK and to == CAREER_SAVE:
		Web.career_saved(text)
	return err


func load_build(path := "") -> bool:
	var p := path if path != "" else save_path
	if not SafeFile.exists(p):
		reset_to_stock()
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(p)) == OK and build_from_dict(json.data):
		load_warning = ""
		return true
	# Keep the unusable file so the next autosave can't destroy it.
	if FileAccess.file_exists(p + ".bad"):
		DirAccess.remove_absolute(p + ".bad")
	DirAccess.rename_absolute(p, p + ".bad")
	load_warning = "Saved build couldn't be loaded - using stock (kept as %s.bad)" % p.get_file()
	reset_to_stock()
	return false


## The car in a save of a version this build knows, or null.
func _parse(d) -> CarBuild:
	if not (d is Dictionary):
		return null
	var version = d.get("version")
	# Version 1 had no wear, faults or workshop totals; version 3 no stored cars; version 4 (0.18) no land, wins or night
	# events; they load with none. A newer version is refused (and kept as .bad by load_build).
	if not (version is float or version is int) or int(version) < 1 or int(version) > SAVE_VERSION:
		return null
	return CarSave.parse(d)
