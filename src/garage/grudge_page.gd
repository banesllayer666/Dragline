class_name GrudgePage
extends RefCounted
## Grudge night at the meet (GrudgeNight): who is there and what people say of them, the talk about money and start, and the
## way to the line. On other nights it says what it is and when.

const FACE := Vector2(40, 46)

var _garage: Node
var _box: VBoxContainer
## The driver you talk to, and what you'd offer next.
var rival := ""
var sum := 250
var pink := false
var start := 0
## What they said last.
var said := ""


func _init(garage: Node, box: VBoxContainer) -> void:
	_garage = garage
	_box = box


func refresh() -> void:
	Kit.clear(_box)
	var c := Session.career
	if c == null:
		_box.add_child(Kit.wrapped("Grudge nights are for careers."))
		return
	var v := GrudgeNight.spot(c)
	if not GrudgeNight.is_tonight(c) or not c.can_race_now():
		_explain(c, v)
		return
	var ids := GrudgeNight.crowd(c)
	if ids.is_empty():
		_box.add_child(Kit.wrapped("Nobody is here tonight but your own team."))
		return
	if not rival in ids:
		choose(ids[0])
	var cols := Kit.row(_box)
	var people := Kit.column(cols, 2)
	people.size_flags_horizontal = Control.SIZE_FILL
	people.custom_minimum_size.x = 92
	people.add_child(Kit.wrapped(v.display_name, PixelSkin.C_ACCENT, PixelSkin.HEAD))
	for id in ids:
		var b := Kit.button(people, AiProfile.get_profile(id).display_name, _go_to.bind(id))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.custom_minimum_size.x = 92
		if id == rival:
			b.add_theme_stylebox_override("normal", PixelSkin.button_box("pressed"))
			b.add_theme_color_override("font_color", PixelSkin.C_ACCENT)
		elif GrudgeNight.talk(c, id).state == "no":
			b.add_theme_color_override("font_color", PixelSkin.C_DIM)
	_show_rival(Kit.column(cols, 3), c, v)


func _explain(c: Career, v: Venue) -> void:
	_box.add_child(Kit.heading("No clocks, no times", PixelSkin.C_ACCENT))
	_box.add_child(Kit.wrapped("Every Thursday after midnight one street leaves the clocks at home. One against one: you see who is first, and nobody can say by how much in seconds."))
	var card := Kit.card(_box, "How it goes", 2)
	for s in ["Nobody has numbers for the cars. People talk, and they are right about two times in three.",
			"You settle the money and the start with the other driver, in at most three offers.",
			"They judge your car by what it won around here. Lost races and test runs tell them little.",
			"Both put the money in. The winner takes all of it, and word gets round fast."]:
		card.add_child(Kit.wrapped(s, PixelSkin.C_DIM))
	if v == null:
		_box.add_child(Kit.wrapped("No street in this region is open to you yet.", PixelSkin.C_BAD))
	elif GrudgeNight.is_tonight(c):
		_box.add_child(Kit.wrapped("Tonight, after midnight, at %s." % v.display_name, PixelSkin.C_GO))
	else:
		_box.add_child(Kit.wrapped("Today is %s. Come back on Thursday." % {"Mon": "Monday", "Tue": "Tuesday", "Wed": "Wednesday", "Thu": "Thursday", "Fri": "Friday", "Sat": "Saturday", "Sun": "Sunday"}[c.weekday()], PixelSkin.C_ACCENT))


func _show_rival(col: VBoxContainer, c: Career, v: Venue) -> void:
	var p := AiProfile.get_profile(rival)
	var t := GrudgeNight.talk(c, p.id)
	var head := Kit.row(Kit.card(col), 8)
	head.add_child(Kit.picture(ArtLibrary.portrait(p.id), FACE))
	var who := Kit.column(head, 1)
	who.add_child(Kit.text(p.display_name, PixelSkin.C_TEXT, PixelSkin.HEAD, "strong"))
	who.add_child(Kit.dim(CarCatalog.get_model(p.car_id()).display_name))
	for r in GrudgeNight.rumours(c, p.id):
		who.add_child(Kit.wrapped("\"%s\"" % r.text, PixelSkin.C_TEXT, PixelSkin.SMALL))
	head.add_child(Kit.picture(CarThumb.texture(p.car_id(), p.look(), p.tyres(), p.wheels()), Vector2(78, 36)))
	col.add_child(Kit.wrapped(GrudgeNight.your_name(c, Session.build), PixelSkin.C_DIM))
	var terms := Kit.card(col, "", 2)
	if t.state == "deal":
		terms.add_child(Kit.heading("It's a deal", PixelSkin.C_GO))
		Kit.fact(terms, "Each puts in", GrudgeNight.sum_text(t.sum, t.pink))
		Kit.fact(terms, "The start", GrudgeNight.start_text(t.start))
		terms.add_child(Kit.wrapped(GrudgeNight.start_help(t.start), PixelSkin.C_DIM, PixelSkin.SMALL))
		_stakes(terms, int(t.sum), t.pink, p)
	elif t.state == "no":
		terms.add_child(Kit.heading("No race with them tonight", PixelSkin.C_BAD))
		terms.add_child(Kit.wrapped("Talk to somebody else. They'll be back next Thursday.", PixelSkin.C_DIM))
	else:
		_stepper(terms, "Each puts in", GrudgeNight.sum_text(sum, pink), _more_money, not pink and sum <= GrudgeNight.SUMS[0], pink)
		_stepper(terms, "The start", GrudgeNight.start_text(start), _more_start, start <= -GrudgeNight.STEPS, start >= GrudgeNight.STEPS)
		terms.add_child(Kit.wrapped(GrudgeNight.start_help(start), PixelSkin.C_DIM, PixelSkin.SMALL))
		_stakes(terms, sum, pink, p)
	var words := "%s: \"%s\"" % [p.display_name, said] if said != "" and not said.begins_with("!") else said.trim_prefix("!")
	if t.state == "more":
		Kit.offer(col, words)  # they want something else: that is no refusal
	else:
		Kit.note(col, words, t.state == "deal")
	var foot := Kit.row(col)
	if t.state == "deal":
		Kit.button(foot, "Race", race, true)
	elif t.state != "no":
		var left := GrudgeNight.offers_left(c, p.id)
		Kit.button(foot, "Make the offer (%d left)" % left, make_offer, t.state == "open")
		if t.state == "more":
			Kit.button(foot, "Agree: %s. %s" % [GrudgeNight.sum_text(t.sum, t.pink), GrudgeNight.start_text(t.start)], say_yes, true)


## What is at stake, both ways.
func _stakes(card: VBoxContainer, money: int, cars: bool, p: AiProfile) -> void:
	var r := Kit.row(card, 12)
	Kit.figure(r, "+" + Career.fmt_money(money) if not cars else "their car", "if you win", PixelSkin.C_GO)
	Kit.figure(r, Career.fmt_money(-money) if not cars else "your car", "if you lose", PixelSkin.C_BAD)
	if cars:
		Kit.figure(r, Career.fmt_money(Career.car_value(p.own_car())), "theirs is worth")


## `first`, `last`: it doesn't go further that way.
func _stepper(card: VBoxContainer, what: String, now: String, action: Callable, first: bool, last: bool) -> void:
	var r := Kit.row(card)
	var name := Kit.dim(what)
	name.custom_minimum_size.x = 62
	r.add_child(name)
	Kit.button(r, "<", action.bind(-1)).disabled = first
	var l := Kit.fill(Kit.strong(now))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_child(l)
	Kit.button(r, ">", action.bind(1)).disabled = last


# --- what you can do ------------------------------------------------------------------------

func _go_to(id: String) -> void:
	choose(id)
	_garage._refresh()


func choose(id: String) -> void:
	var t := GrudgeNight.talk(Session.career, id)
	rival = id
	said = ""
	sum = int(t.sum)
	pink = t.pink
	start = int(t.start)


func _more_money(by: int) -> void:
	var all := GrudgeNight.sums(Session.career) + [0]  # the last one is the car
	var at := clampi((all.size() - 1 if pink else all.find(sum)) + by, 0, all.size() - 1)
	pink = at == all.size() - 1
	if not pink:
		sum = all[at]
	_garage._refresh()


func _more_start(by: int) -> void:
	start = clampi(start + by, -GrudgeNight.STEPS, GrudgeNight.STEPS)
	_garage._refresh()


func _usual(p: AiProfile) -> Dictionary:
	Session.venue_id = GrudgeNight.spot(Session.career).id
	return _garage._rival(p)


func make_offer() -> void:
	var c := Session.career
	var p := AiProfile.get_profile(rival)
	var before: int = GrudgeNight.talk(c, rival).n
	var answer := GrudgeNight.offer(c, p, Session.build, _usual(p), sum, pink, start)
	said = answer.text
	if int(GrudgeNight.talk(c, rival).n) == before:
		said = "!" + said  # the rules say it, not the driver
	Session.save_build()
	_garage._refresh()


func say_yes() -> void:
	var p := AiProfile.get_profile(rival)
	var no := GrudgeNight.agree(Session.career, p, Session.build)
	said = "!" + no + "." if no != "" else "Deal. See you at the line."
	Session.save_build()
	_garage._refresh()


## To the line. You drive yourself: they have no quarrel with anybody you pay.
func race() -> String:
	var c := Session.career
	var p := AiProfile.get_profile(rival)
	if not Net.my_room().is_empty():
		said = "!Leave the friends room first."
		_garage._refresh()
		return said
	var you: Dictionary = RaceEvent.human_entrant(Session.driver_look.nickname, Session.build)
	var them := GrudgeNight.entrant(c, p, _usual(p))
	var ev := GrudgeNight.event(c, you, them, _garage._seed())
	var why := GrudgeNight.start_night(c, p, Session.build)
	if why == Career.RAIDED:
		Session.save_build()
		_garage.race_message = "Police! The night is over before it started"
		_garage.open_window("race")
		return why
	if why != "":
		said = "!" + why + "."
		_garage._refresh()
		return why
	var sent := Session.driver_id
	Session.driver_id = ""
	_garage._go_race(ev)
	Session.driver_id = sent  # for the other nights
	return ""
