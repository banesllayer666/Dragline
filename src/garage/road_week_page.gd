class_name RoadWeekPage
extends RefCounted
## Road Week on the screen (RoadWeek has the rules): at home the sheet to sign and the boot to pack; on the road the day's page, the
## boot, the table, and the place where the car stands instead of the garage.

## The windows there are on the road. Everything else is at home.
const OPEN: PackedStringArray = ["roadweek", "parts", "tune", "dyno", "service", "log", "car"]

## What the last thing asked for said, when it didn't work.
var said := ""
## What is ticked to go in the boot: ids of RoadWeek.KIT, and places in the storage.
var kit: Array = Array(RoadWeek.USUAL_KIT)
var picks: Array = []

var _garage: Node
var _boxes: Dictionary
var _buttons: Dictionary
var _shelf := 0


static func pages() -> Array:
	return [["today", "Today"], ["boot", "The boot"], ["table", "The table"], ["rules", "How it works"]]


func _init(garage: Node, pages_of: Dictionary) -> void:
	_garage = garage
	_boxes = pages_of.boxes
	_buttons = pages_of.buttons


func _on() -> bool:
	return RoadWeek.is_on(Session.career)


## The window, on one of its pages.
func open(page: String) -> void:
	_garage.show_section("roadweek", page, false)
	_garage.open_window("roadweek")


## Everything after a press: saved, shown, and what it said kept for one look.
func _did(no := "") -> void:
	said = no
	Session.save_build()
	_garage._refresh()
	if _on() and _garage.window_open:
		fill_place(_garage.place_view)  # what is seen behind the window moves on too


func refresh() -> void:
	for id in _boxes:
		Kit.clear(_boxes[id])
	var c := Session.career
	if c == null:
		_boxes.today.add_child(Kit.wrapped("Road Week is for careers."))
		return
	_buttons.today.text = "Day %d" % int(c.road.day) if _on() else "Sign up"
	Kit.note(_boxes.today, said)
	Kit.note(_boxes.boot, said)
	if not _on():
		_sheet(_boxes.today, c)
		_packing(_boxes.boot, c)
	else:
		for s in c.road.said:
			_boxes.today.add_child(_line(s))
		if not c.road.event.is_empty():
			_trouble(_boxes.today, c)
		elif c.road.stage == "morning":
			_morning(_boxes.today, c)
		elif c.road.stage == "track":
			_track(_boxes.today, c)
		else:
			_evening(_boxes.today, c)
		_in_the_boot(_boxes.boot, c)
	_table_page(_boxes.table, c)
	_rules(_boxes.rules)
	said = ""


static func _line(s: String) -> Label:
	return Kit.wrapped(s, PixelSkin.C_ACCENT)


# --- at home: the sheet ---------------------------------------------------------------------------------

func _sheet(box: VBoxContainer, c: Career) -> void:
	var b := Session.build
	var no := RoadWeek.refusal(c, b)
	var cls := RoadWeek.class_of(b)
	box.add_child(Kit.wrapped("Five days, five strips, one car. You drive it there, run it against the clock, and mend it at night with what is in the boot. The average of your five best times decides."))
	if not RoadWeek.known(c) or WorldData.region(c.world.region).number < RoadWeek.FIRST_REGION:
		Kit.note(box, no)
		return
	var top := Kit.row(Kit.card(box), 8)
	Kit.figure(top, cls + " class", "yours, by power and weight", PixelSkin.C_ACCENT)
	Kit.figure(top, Career.fmt_money(RoadWeek.entry(c)), "entry: petrol, bed and breakfast")
	Kit.figure(top, Career.fmt_money(RoadWeek.prize(c.world.region, cls, 1)), "to win, %s for the last of 8" % Career.fmt_money(RoadWeek.prize(c.world.region, cls, 8)), PixelSkin.C_GO)
	var pace := RoadWeek.pace(c.world.region, cls)
	box.add_child(Kit.wrapped("In %s they usually run %.1f to %.1f s on a normal night. Your %s is good for about %.1f s as it stands." % [cls, pace[0], pace[1], b.model.display_name, CarStats.of(b).et], PixelSkin.C_DIM))
	var acts := Kit.row(box, 6)
	var pack := Kit.button(acts, "Pack the boot", _garage.show_section.bind("roadweek", "boot"), true)
	pack.disabled = no != ""
	if no != "":
		acts.add_child(Kit.wrapped(no, PixelSkin.C_BAD))
	var away := Kit.card(box, "While you are away", 2)
	for r in RoadWeek.rules(c):
		var row := Kit.row(away)
		var who := Kit.dim(r[0])
		who.custom_minimum_size.x = 92
		who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		who.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(who)
		row.add_child(Kit.wrapped(r[1]))
	var names := RoadWeek.route(c.world.region).map(func(v): return WorldData.venue(v).display_name)
	Kit.card(box, "The way", 2).add_child(Kit.wrapped(", ".join(names) + "."))


## How long and how hard the road gets with this much in the boot.
static func _weight_text(kg: float, room: float) -> String:
	return "%d of %d kg. The road takes %d%% longer and wears the car %d%% more" % [roundi(kg), roundi(room), roundi(RoadWeek.LOAD_HOURS * kg), roundi(RoadWeek.LOAD_WEAR * kg)]


func _packed(c: Career) -> float:
	return RoadWeek.weight(kit, picks.map(func(i): return c.inventory[i]))


func toggle_kit(id: String) -> void:
	if kit.has(id):
		kit.erase(id)
	else:
		kit.append(id)
	_did()


func toggle_part(i: int) -> void:
	if picks.has(i):
		picks.erase(i)
	else:
		picks.append(i)
	_did()


func _packing(box: VBoxContainer, c: Career) -> void:
	var now := hash(c.inventory.map(func(x): return [x.part, x.wear]))
	if now != _shelf:  # bought, sold or fitted something since: the places in the storage have moved
		_shelf = now
		picks.clear()
	var b := Session.build
	var kg := _packed(c)
	var room := RoadWeek.boot_kg(b)
	var top := Kit.card(box, "", 2)
	var r := Kit.row(top)
	r.add_child(Meter.new(kg / room, PixelSkin.C_BAD if kg > room else PixelSkin.C_GO, 90))
	r.add_child(Kit.wrapped(_weight_text(kg, room), PixelSkin.C_BAD if kg > room else PixelSkin.C_TEXT))
	var no := RoadWeek.refusal(c, b)
	var sum := RoadWeek.entry(c) + RoadWeek.kit_price(kit)
	if no == "" and kg > room:
		no = "Too much for the boot"
	elif no == "" and c.money < sum:
		no = "Not enough money: %s with what you take along" % Career.fmt_money(sum)
	var go := Kit.row(top)
	var sign := Kit.ask(Kit.button(go, "Sign up, %s" % Career.fmt_money(sum), sign_up, true), "The day ends and you leave at dawn. Press again", sign_up)
	sign.disabled = no != ""
	var bills := RoadWeek.bills_away(c, c.day + 1)
	if no == "" and bills > c.money - sum:
		no = "Sunday's bills are %s, and you have %s left then. The bank would pay the rest%s" % [Career.fmt_money(bills), Career.fmt_money(c.money - sum), "" if c.difficulty == "normal" else ", if it still does"]
	go.add_child(Kit.wrapped(no, PixelSkin.C_BAD) if no != "" else Kit.wrapped("It slows you down on the road. On the strip the boot is empty.", PixelSkin.C_DIM))
	var tools := Kit.card(box, "Tools and stores", 1)
	for id in RoadWeek.KIT:
		var k: Dictionary = RoadWeek.KIT[id]
		_tick(tools, k.name, "%s%s" % [k.what, "" if int(k.price) == 0 else ". " + Career.fmt_money(int(k.price))], float(k.kg), kit.has(id), toggle_kit.bind(id))
	var parts := Kit.card(box, "Spare parts", 1)
	var home := 0
	var shown := 0
	for i in c.inventory.size():
		var item: Dictionary = c.inventory[i]
		var p := PartCatalog.get_part(item.part)
		if not p.fits_car(b.model):
			continue
		if RoadWeek.part_kg(item.part) < 0.0:
			home += 1
			continue
		shown += 1
		var h := maxf(0.5, p.install_hours)
		var slow := p.required_tool != "" and not (p.required_tool == "lift" and kit.has("jack"))
		if slow:
			h = maxf(Career.NO_TOOL_MIN, h * Career.NO_TOOL_FACTOR)
		h *= 1.0 if kit.has("toolbox") else 2.0
		_tick(parts, _garage._item_name(item), "%s, %d%% worn, %s to fit%s" % [PartText.slot(p.slot), roundi(item.wear), _garage._hours(h), "" if h <= RoadWeek.BED - RoadWeek.CLOSES else ": longer than an evening" + (" without a jack" if slow and p.required_tool == "lift" else "")],
			RoadWeek.part_kg(item.part), picks.has(i), toggle_part.bind(i))
	if shown == 0:
		parts.add_child(Kit.wrapped("No spares for this car in your storage. Tyres, a clutch or ignition parts are worth their weight. The shops are in town.", PixelSkin.C_DIM))
	if home > 0:
		parts.add_child(Kit.wrapped("Body panels and chassis parts stay at home.", PixelSkin.C_DIM))


## Something to tick: its name, what about it, and what it weighs.
func _tick(parent: Control, name: String, what: String, kg: float, on: bool, action: Callable) -> void:
	var r := Kit.row(parent)
	var box := CheckBox.new()
	box.text = name
	box.button_pressed = on
	box.custom_minimum_size.x = 128
	box.clip_text = true
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.pressed.connect(action)
	r.add_child(box)
	r.add_child(Kit.wrapped(what, PixelSkin.C_DIM, PixelSkin.SMALL))
	var w := Kit.strong("%d kg" % roundi(kg))
	w.custom_minimum_size.x = 28
	w.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(w)


func sign_up() -> String:
	var c := Session.career
	if not Net.my_room().is_empty():
		_did("Leave the friends room first")
		return said
	var no := RoadWeek.sign_up(c, Session.build, kit.duplicate(), picks.duplicate())
	if no == "":
		picks.clear()
		Session.driver_id = ""
		Session.place = "garage"
		Session.underground = false
		Session.last_stop = "garage"
		_garage._clear_news()
		_garage.race_message = ""
		FlightLog.mark("road week: signed up in %s" % c.road.get("class", "?"))
		_did()
		_garage.go_to("garage")
		if _on():
			open("today")
		return ""
	_did(no)
	return no


# --- on the road: the day -------------------------------------------------------------------------------------

## A chance, in words everybody has the same picture of.
static func odds_text(p: float) -> String:
	return "trouble: %d in 100" % maxi(1, roundi(p * 100.0))


static func passes_text(n: int) -> String:
	return "too late for a pass" if n < 1 else ("time for 1 pass" if n == 1 else "time for %d passes" % n)


func _morning(box: VBoxContainer, c: Career) -> void:
	var b := Session.build
	var v := RoadWeek.venue(c)
	var w := c.conditions
	box.add_child(Kit.heading("To %s, %d km" % [v.display_name, RoadWeek.leg_km(c)]))
	var about: Array[String] = ["%d°C and dry." % roundi(w.air_c) if not RoadWeek.rained(w) else "%d°C, rain until noon: a slower road, and less grip on the strip." % roundi(w.air_c)]
	if RoadWeek.heat(c, b) > 1.05:
		about.append("The heat wears the engine %d%% more." % roundi((RoadWeek.heat(c, b) - 1.0) * 100.0))
	about.append("%d kg in the boot." % roundi(RoadWeek.load_kg(c)))
	box.add_child(Kit.wrapped(" ".join(about), PixelSkin.C_DIM))
	var laid := RoadWeek.laid_up(c, b)
	if laid != "":  # it broke on yesterday's last pass
		Kit.note(box, "The car doesn't run without another %s. Fit one from the boot, ask who owes you one, or give up." % RoadWeek.noun(laid))
		_favour(Kit.row(box, 6), c)
		_ways(box, c)
		return
	var row := Kit.row(box, 5)
	for how in RoadWeek.PACES:
		var pace: Dictionary = RoadWeek.PACES[how]
		var card := Kit.card(row, "", 1)
		card.custom_minimum_size.x = 100
		card.add_child(Kit.strong(pace.name))
		var at := RoadWeek.arrival(c, b, how)
		card.add_child(Kit.wrapped("%s, there at %s" % [_hm(RoadWeek.leg_hours(c, b, how)), RoadWeek.time_text(at)]))
		var n := RoadWeek.passes_from(at)
		card.add_child(Kit.wrapped(passes_text(n), PixelSkin.C_TEXT if n > 2 else PixelSkin.C_BAD))
		var p: float = RoadWeek.risk(c, b, how).p
		card.add_child(Kit.wrapped(odds_text(p), PixelSkin.C_GO if p < 0.06 else (PixelSkin.C_ACCENT if p < 0.15 else PixelSkin.C_BAD)))
		card.add_child(Kit.wrapped({"easy": "Spares the car: 25% less wear", "steady": "Normal wear", "hurry": "40%% more wear. One in six: a fine of %s" % Career.fmt_money(RoadWeek.fine(c))}[how], PixelSkin.C_DIM, PixelSkin.SMALL))
		Kit.button(card, "Drive", drive.bind(how), how == "steady")
	box.add_child(Kit.wrapped(worry_text(c, b), PixelSkin.C_DIM))
	if RoadWeek.retuned(c, b):
		box.add_child(Kit.wrapped("You changed the engine's settings: half an hour with the laptop before you leave. It is in the times above.", PixelSkin.C_ACCENT))
	_ways(box, c)


static func _hm(h: float) -> String:
	var m := roundi(h * 60.0)
	return "%d min" % m if m < 60 else "%d h %02d" % [m / 60, m % 60]


## Where trouble would come from, so a bad day is no surprise.
static func worry_text(c: Career, b: CarBuild) -> String:
	var r := RoadWeek.risk(c, b)
	var out: Array[String] = []
	for w in r.why:
		if w[1] >= 0.006 and out.size() < 3:
			out.append("%s (%d%% worn)" % [PartText.slot(w[0]).to_lower(), roundi(float(b.wear.get(w[0], 0.0)))])
	var s := "Nothing on the car gives you reason to worry." if out.is_empty() else "Most likely to give in: %s." % ", ".join(out)
	if RoadWeek.strain(b) > 1.5:
		s += " So much more power than the factory meant is hard on the engine, on the road too: less boost for the drive helps."
	if RoadWeek.soft_tyres(b) > 2.0:
		s += " Your tyres are made for the strip: the road wears them %.1f times as fast as street tyres." % RoadWeek.soft_tyres(b)
	if r.hidden:
		s += " And it doesn't sound right. Something is wrong that you haven't found."
	return s


func drive(how: String) -> void:
	var c := Session.career
	var from := c.clock_h()
	var where := RoadWeek.venue(c).display_name
	var no := RoadWeek.drive(c, Session.build, how)
	FlightLog.mark("road week: day %d, %s" % [int(c.road.day), how])
	if no == "" and _garage.is_inside_tree() and DisplayServer.get_name() != "headless":
		Trip.show_over(_garage, where, roundi((c.clock_h() - from) * 60.0), from, c.clock_h(), Session.build.model.id, Session.livery)
		Sound.play("door_close")
	_did(no)


func _trouble(box: VBoxContainer, c: Career) -> void:
	var card := Kit.card(box, "", 4)
	card.add_child(Kit.text(RoadWeek.event_title(c), PixelSkin.C_ACCENT, PixelSkin.TITLE, "head"))
	card.add_child(Kit.wrapped(RoadWeek.event_text(c)))
	card.add_child(Kit.dim("It is %s, and the track closes at %s." % [c.clock_text(), RoadWeek.time_text(RoadWeek.CLOSES)]))
	# What still leaves time for a pass comes first, so that nobody presses the end of the week by habit.
	var all := RoadWeek.choices(c, Session.build)
	var good := func(x) -> bool: return x.id != "home" and RoadWeek.passes_from(c.clock_h() + float(x.hours)) > 0 and RoadWeek.choice_refusal(c, x) == ""
	for x in all.filter(good) + all.filter(func(x): return not good.call(x)):
		var no := RoadWeek.choice_refusal(c, x)
		var at := c.clock_h() + float(x.hours)
		var row := Kit.row(card, 6)
		var b := Kit.button(row, x.label, answer.bind(x.id))
		b.custom_minimum_size.x = 150
		b.disabled = no != ""
		if x.id == "home":
			Kit.ask(b, "Home for good? Press again", answer.bind(x.id))
		var cost: Array[String] = []
		if x.has("price"):
			cost.append(Career.fmt_money(int(x.price)))
		if x.id == "home":
			cost.append("%s for the days that counted" % Career.fmt_money(RoadWeek.consolation(c.road.region, c.road["class"], c.road.mine.size())))
		else:
			cost.append(("no time lost, " if float(x.hours) == 0.0 else _hm(float(x.hours)) + ", ") + "there at %s, %s" % [RoadWeek.time_text(at), passes_text(RoadWeek.passes_from(at))])
		var col := Kit.column(row, -1)
		col.add_child(Kit.wrapped(no if no != "" else ", ".join(cost), PixelSkin.C_BAD if no != "" or (x.id != "home" and RoadWeek.passes_from(at) < 1) else PixelSkin.C_TEXT, PixelSkin.SMALL))
		col.add_child(Kit.wrapped(str(x.hint).left(1).to_upper() + str(x.hint).substr(1), PixelSkin.C_DIM, PixelSkin.SMALL))


func answer(id: String) -> void:
	var c := Session.career
	FlightLog.mark("road week: %s" % id)
	var ok := RoadWeek.answer(c, Session.build, id)
	if ok != "" and not _on():
		_home()
		return
	_did("" if ok != "" else "That doesn't work now")


func _track(box: VBoxContainer, c: Career) -> void:
	var b := Session.build
	var n := RoadWeek.passes_left(c, b)
	var best := float(c.road.best)
	var no := RoadWeek.pass_refusal(c, b)
	var top := Kit.row(Kit.card(box), 8)
	Kit.figure(top, "%.3f s" % best if best > 0.0 else "no time", "best of %d today" % int(c.road.passes) if int(c.road.passes) > 0 else "your best pass today counts", PixelSkin.C_ACCENT)
	Kit.figure(top, c.clock_text(), "the strip is open %s to %s" % [RoadWeek.time_text(RoadWeek.OPENS), RoadWeek.time_text(RoadWeek.CLOSES)])
	Kit.figure(top, str(n), "more passes, 1 h each" if n != 1 else "more pass, 1 h", PixelSkin.C_TEXT if n > 0 else PixelSkin.C_BAD)
	var feel := "Air %d°C, track %d°C. Power %+d%%, grip %+d%% against a normal night." % [roundi(c.conditions.air_c), roundi(c.conditions.track_c), roundi((c.conditions.power_factor(0.0) - 1.0) * 100.0), roundi((c.conditions.grip_factor() - 1.0) * 100.0)]
	box.add_child(Kit.wrapped(feel + " It is the same for all eight.", PixelSkin.C_DIM))
	if no != "":
		Kit.note(box, no)
	elif RoadWeek.retuned(c, b):
		box.add_child(Kit.wrapped("You changed the engine's settings: half an hour with the laptop before the next pass.", PixelSkin.C_ACCENT))
	var acts := Kit.row(box, 6)
	Kit.button(acts, "To the line", to_the_line, no == "").disabled = no != ""
	var stop := Kit.button(acts, "Enough for today", close_day, no != "" and best > 0.0)
	if best <= 0.0:
		Kit.ask(stop, "No time means it is over. Press again", close_day)
	elif n > 0:
		Kit.ask(stop, "Pack up with %.3f s? Press again" % best, close_day)
	if RoadWeek.laid_up(c, b) != "":
		_favour(acts, c)
	box.add_child(Kit.wrapped("Every pass wears the car, and tomorrow is another road. You can work on it here too: the clock runs." if int(c.road.day) < RoadWeek.DAYS else "The last day: nothing to save up for, except the drive home on our lorry.", PixelSkin.C_DIM))
	_ways(box, c)


func to_the_line() -> String:
	var c := Session.career
	var no := RoadWeek.go_to_line(c, Session.build)
	if no != "":
		_did(no)
		return no
	Session.venue_id = str(c.night.venue)
	Session.driver_id = ""
	Session.test_passes = 0
	_garage._go_race(null)
	return ""


func close_day() -> void:
	RoadWeek.close_day(Session.career, Session.build)
	if not _on():
		_home()
		return
	_did()


func _evening(box: VBoxContainer, c: Career) -> void:
	var rows := RoadWeek.table(c)
	var place := RoadWeek.place_of(rows)
	var last := int(c.road.day) >= RoadWeek.DAYS
	var top := Kit.row(Kit.card(box), 8)
	Kit.figure(top, "%s of 8" % RoadWeek.nth(place), "in %s after day %d" % [c.road["class"], int(c.road.day)], PixelSkin.C_ACCENT)
	Kit.figure(top, "%.3f s" % float(c.road.mine[-1]), "today, %.3f on average" % RoadWeek.average(c.road.mine))
	Kit.figure(top, c.clock_text(), "%.1f h of work until midnight" % c.hours_left)
	for e in c.road.field:
		if int(e.out) == int(c.road.day):
			box.add_child(Kit.wrapped("%s is out: %s." % [AiProfile.get_profile(e.id).display_name, e.why], PixelSkin.C_DIM))
	var acts := Kit.row(box, 6)
	var bed := Kit.button(acts, "To the prize-giving" if last else "Sleep", sleep, true)
	if not last and c.hours_left >= 2.0:
		Kit.ask(bed, "Leave %d h unused? Press again" % int(c.hours_left), sleep)
	if not last:
		_favour(acts, c)
		_ways(box, c)
	_rows(Kit.card(box, "", 1), rows)


## Somebody who owes you one, and what they would give you for your car.
func _favour(acts: Control, c: Career) -> void:
	if c.road.favour == "":
		return
	var gift := RoadWeek.favour_part(c, Session.build)
	var who := AiProfile.get_profile(c.road.favour).display_name
	if gift.is_empty():
		acts.add_child(Kit.wrapped("%s still owes you one." % who, PixelSkin.C_DIM))
		return
	Kit.button(acts, "Ask %s for a part" % who, ask_favour)
	acts.add_child(Kit.wrapped("They have this: %s" % PartCatalog.get_part(gift.part).display_name, PixelSkin.C_DIM, PixelSkin.SMALL))


func ask_favour() -> void:
	var c := Session.career
	RoadWeek._say(c, RoadWeek.call_favour(c, Session.build))
	_did()


func sleep() -> void:
	RoadWeek.sleep(Session.career, Session.build)
	if not _on():
		_home()
		return
	_did()


## The ways to the car's other pages, and out.
func _ways(box: VBoxContainer, c: Career) -> void:
	var r := Kit.row(box, 4)
	for w in [["Fit parts", "parts", ""], ["Service", "service", ""], ["Tune", "tune", ""], ["Notebook", "dyno", "notebook"]]:
		Kit.button(r, w[0], _garage.open_window.bind(w[1], w[2]))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(gap)
	var pay := RoadWeek.consolation(c.road.region, c.road["class"], c.road.mine.size())
	Kit.ask(Kit.button(r, "Give up", give_up), "Home, with %s? Press again" % Career.fmt_money(pay), give_up)


func give_up() -> void:
	RoadWeek.give_up(Session.career, Session.build)
	_home()


## Home again: what it was worth, and what came meanwhile.
func _home() -> void:
	var c := Session.career
	_garage._clear_news()
	_garage.race_message = RoadWeek.result_text(c.road.get("last", {}))
	_garage._tell_the_night()
	FlightLog.mark("road week: home, " + _garage.race_message)
	Session.place = "garage"
	Session.venue_id = ""
	_garage._told = false
	_did()
	_garage.go_to("garage")
	if not c.over:
		open("table")


# --- the boot on the road ----------------------------------------------------------------------------------------------

func _in_the_boot(box: VBoxContainer, c: Career) -> void:
	var b := Session.build
	box.add_child(Kit.wrapped(_weight_text(RoadWeek.load_kg(c), RoadWeek.boot_kg(b)) + ".", PixelSkin.C_DIM))
	var tools := Kit.card(box, "Tools and stores", 1)
	for id in c.road.kit:
		var left := ""
		if id == "spares":
			left = " (%d left)" % int(c.road.patches)
		elif id == "water" and not c.road.water:
			left = " (used up)"
		var r := Kit.row(tools)
		var name := Kit.strong(RoadWeek.KIT[id].name + left)
		name.custom_minimum_size.x = 128
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.add_child(name)
		r.add_child(Kit.wrapped(RoadWeek.KIT[id].what, PixelSkin.C_DIM, PixelSkin.SMALL))
	if c.road.kit.is_empty():
		tools.add_child(Kit.wrapped("Nothing. You have nerve.", PixelSkin.C_DIM))
	for i in c.inventory.size():
		var row: HBoxContainer = _garage._part_row(box, c.inventory[i])
		var p := PartCatalog.get_part(c.inventory[i].part)
		Kit.button(row, "Fit it, %s" % _garage._hours(c.fit_hours(p)), _garage._to_the_bench.bind(p.slot), true).disabled = not p.fits_car(b.model)
	if c.inventory.is_empty():
		box.add_child(Kit.wrapped("No spare parts.", PixelSkin.C_DIM))


## A known fault under Service, on the road: mended with hoses and fuses, or with a spare.
func fault_row(card: VBoxContainer, f: Fault) -> void:
	var c := Session.career
	var r := Kit.row(card)
	if RoadWeek.mendable(f) and int(c.road.patches) > 0:
		r.add_child(Kit.wrapped("Small enough for hoses, belts and fuses (%d left)." % int(c.road.patches), PixelSkin.C_DIM))
		Kit.button(r, "Mend it, %s" % _garage._hours(RoadWeek.patch_hours(c)), patch.bind(f.id), true)
	else:
		r.add_child(Kit.wrapped("It takes another %s." % RoadWeek.noun(f.slot), PixelSkin.C_DIM))
		Kit.button(r, "Look in the boot", _garage._to_the_bench.bind(f.slot))


func patch(fault: String) -> void:
	var no := RoadWeek.patch(Session.career, Session.build, fault)
	Session.save_build()
	_garage._set_service_result([no if no != "" else "Mended. It holds."] as Array[String])


# --- the table -------------------------------------------------------------------------------------------------------------

func _table_page(box: VBoxContainer, c: Career) -> void:
	var last: Dictionary = c.road.get("last", {})
	if _on():
		_rows(Kit.card(box, "%s after %d of %d days" % [c.road["class"], c.road.mine.size(), RoadWeek.DAYS], 1), RoadWeek.table(c))
		box.add_child(Kit.wrapped("The average of the daily bests counts. Who has a day without a time is out, and stands below everybody who is still in it.", PixelSkin.C_DIM))
	elif not last.is_empty():
		var top := Kit.row(Kit.card(box), 8)
		if int(last.place) > 0:
			top.add_child(Kit.picture(RoadCups.picture(int(last.place)), Vector2(28, 40)))
		var col := Kit.column(top)
		col.add_child(Kit.text("%s of 8 in %s" % [RoadWeek.nth(int(last.place)), last["class"]] if int(last.place) > 0 else "Day %d was the last" % (int(last.days) + 1), PixelSkin.C_ACCENT, PixelSkin.TITLE, "head"))
		col.add_child(Kit.wrapped("Home again. %s%s" % ["The cup stands in the garage, and the car's sheet has a new line. " if int(last.place) in [1, 2, 3] else ("The plate hangs in the garage, and the car's sheet has a new line. " if int(last.place) > 0 else "It ended like this: %s. " % last.why), "%s for you." % Career.fmt_money(int(last.pay))]))
		_rows(Kit.card(box, "", 1), last.rows)
	else:
		box.add_child(Kit.wrapped("No Road Week yet. The table is written every evening.", PixelSkin.C_DIM))
	if not c.records.cups.is_empty() and not _on():
		var shelf := Kit.card(box, "On the shelf", 1)
		var cups := c.records.cups.duplicate()
		cups.reverse()
		for cup in cups:
			Kit.fact(shelf, "Day %d, %s" % [int(cup.day), CarCatalog.get_model(cup.car).display_name if CarCatalog.get_model(cup.car) != null else "?"], "%s in %s, %.3f s on average" % [RoadWeek.nth(int(cup.place)), cup["class"], float(cup.avg)])


func _rows(card: VBoxContainer, rows: Array) -> void:
	var head := Kit.row(card, 3)
	_cell(head, "", 14)
	_cell(head, "", 94)
	for d in RoadWeek.DAYS:
		_cell(head, "Day %d" % (d + 1), 33)
	_cell(head, "Average", 46)
	for i in rows.size():
		var x: Dictionary = rows[i]
		var me: bool = x.id == "you"
		var out: bool = int(x.out) > 0
		var colour := PixelSkin.C_ACCENT if me else (PixelSkin.C_DIM if out else PixelSkin.C_TEXT)
		var r := Kit.row(card, 3)
		_cell(r, "" if out else str(i + 1), 14, colour)
		var name := _cell(r, x.name, 94, colour, "strong" if me else "text")
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		for d in (x.times.size() if out else RoadWeek.DAYS):
			_cell(r, "%.2f" % float(x.times[d]) if d < x.times.size() else "", 33, colour)
		if out:
			var why := Kit.fill(Kit.text("out on day %d: %s" % [int(x.out), x.why], PixelSkin.C_BAD, PixelSkin.SMALL))
			r.add_child(why)
		else:
			_cell(r, "%.3f" % float(x.avg) if not x.times.is_empty() else "", 46, colour, "strong")


static func _cell(r: Control, s: String, width: float, colour := PixelSkin.C_DIM, kind := "text") -> Label:
	var l := Kit.text(s, colour, PixelSkin.FONT_SIZE if kind != "" else PixelSkin.SMALL, kind)
	l.custom_minimum_size.x = width
	l.clip_text = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(l)
	return l


func _rules(box: VBoxContainer) -> void:
	for p in Glossary.PAGES:
		if p[0] == "roadweek":
			for s in p[2]:
				box.add_child(Kit.wrapped(s.trim_prefix("* "), PixelSkin.C_DIM if s.begins_with("* ") else PixelSkin.C_TEXT))


# --- the place --------------------------------------------------------------------------------------------------------------

func place_title() -> String:
	var c := Session.career
	if not c.road.event.is_empty():
		return "On the road"
	return "Road Week" if c.road.stage == "morning" else RoadWeek.venue(c).display_name


## Where the car stands now: last night's strip in the morning, today's by day, and the same under its lamps in the evening.
func fill_place(view: PlaceView) -> void:
	var c := Session.career
	var held := view.chosen()
	var morning: bool = c.road.stage == "morning"
	var on_the_way: bool = not c.road.event.is_empty()
	var v := RoadWeek.venue(c, maxi(1, int(c.road.day) - 1)) if morning else RoadWeek.venue(c)
	var tex: Texture2D = TestGround.picture("day" if on_the_way else "morning") if on_the_way or (morning and int(c.road.day) == 1) else (RoadStrip.picture(v.id) if morning else ArtLibrary.backdrop(v.id))
	var ground := PixelSkin.C_ASPHALT
	if tex != null:
		var img := tex.get_image()
		ground = img.get_pixel(img.get_width() / 2, img.get_height() - 1)
	view.set_picture(tex, -64.0, ground)
	view.parking.venue_id = TestGround.ID if on_the_way else v.id
	view.life.show_place("meet", "evening" if c.road.stage == "evening" else "day")
	view.speech.hush()
	var bay := MeetGround.bay(0)
	var mine := view.add_car(Session.build.model.id, Session.livery, bay.nose, bay.scale, {"id": "mine", "name": "Your %s" % Session.build.model.display_name, "hint": "Its sheet", "open": "car", "page": "mine"})
	mine.tyre_part = Session.build.parts.tyres.id
	mine.wheel_part = Session.build.parts.wheels.id if Session.build.parts.has("wheels") else ""
	view.add_person(People.you(Session.driver_look), bay.nose + Vector2(9, 1), bay.scale, true)
	if on_the_way:
		if c.road.event.kind == "stranded":
			var p := AiProfile.get_profile(c.road.event.id)
			_park(view, p, 1, {})
	elif not morning or int(c.road.day) > 1:
		var rows := RoadWeek.table(c)
		var at := 1
		for i in rows.size():
			if rows[i].id == "you" or int(rows[i].out) > 0:
				continue
			var p := AiProfile.get_profile(rows[i].id)
			_park(view, p, at, {"id": "rival_" + p.id, "name": p.display_name, "hint": "%s%s" % [RoadWeek.STYLES[rows[i].style].name.left(1).to_upper() + RoadWeek.STYLES[rows[i].style].name.substr(1), ". %s, %.3f s on average" % [RoadWeek.nth(i + 1), rows[i].avg] if not rows[i].times.is_empty() else ""], "open": "roadweek", "page": "table"})
			at += 1
	view.sort_by_depth()
	for s in [["Day %d of 5" % int(c.road.day), "today"], ["The boot", "boot"], ["The table", "table"], ["Fit parts", "parts"], ["Service", "service"], ["Tune", "tune"]]:
		var sign := view.add_sign(s[0], open.bind(s[1]) if _boxes.has(s[1]) else _garage.open_window.bind(s[1]))
		if s[1] == "today":
			PixelSkin.make_primary(sign)
			if held < 0 and not _garage.window_open:
				view._hold.call_deferred(sign)
	if held >= 0 and not _garage.window_open:
		view.hold.call_deferred(held)


func _park(view: PlaceView, p: AiProfile, at: int, thing: Dictionary) -> void:
	var bay := MeetGround.bay(at)
	var left: bool = bay.side > 0.0
	var car := view.add_car(p.car_id(), p.look(), bay.nose, bay.scale, thing, left)
	car.tyre_part = p.tyres()
	car.wheel_part = p.wheels()
	var feet: Vector2 = bay.nose + Vector2(-float(bay.side) * 8.0 * bay.scale, 1.0)
	view.add_person(People.body(p.id), feet, bay.scale, left)
	if not thing.is_empty():
		view.things[-1]["tag"] = feet + Vector2(float(bay.side) * 7.0 * bay.scale, -30.0 * bay.scale)
		view.things[-1]["side"] = bay.side
