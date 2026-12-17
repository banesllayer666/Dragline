class_name TodayPage
extends RefCounted
## The page of today's run: what is driven today, the board with the ghosts, your three tries, who to race, and the days in a row.
## The garage shows it in a window, the title screen on a plate of its own (TodayScreen).

const CUP := ["d4f2ff", "5aa8dc", "1f5078"]
const PICTURE := Vector2(96, 33)

var _box: VBoxContainer
## Start a try, and build the page anew (the host keeps the focus).
var _start: Callable
var _redraw: Callable
## Opens the page with the friends server, where there is one.
var _connect: Callable
## Why the last try couldn't start.
var said := ""
var start_button: Button = null
var _seen := ""
var _asked := ""
var _wait := 0

static var _cup: Texture2D = null


func _init(box: VBoxContainer, start: Callable, redraw: Callable, connect := Callable()) -> void:
	_box = box
	_start = start
	_redraw = redraw
	_connect = connect


## Call it every frame while the page is open: news come in, and the house ghosts are driven one by one, so that the page is there at
## once.
func watch() -> void:
	_wait -= 1
	var late := _wait < 0 and not TodaysRun.has_house(TodaysRun.today()) and TodaysRun.drive_one(TodaysRun.today())
	if late or _state() != _seen:
		_redraw.call()


func _state() -> String:
	return "%d|%d|%d" % [TodaysRun.today(), Net.state, Net.day_news]


func refresh() -> void:
	for ch in _box.get_children():  # gone at once: what is still there would push the new page down, and the scroll with it
		_box.remove_child(ch)
		ch.queue_free()
	_seen = _state()
	var day := TodaysRun.today()
	var ask := "%d|%d" % [day, Net.state]
	if ask != _asked:
		_asked = ask
		Net.post_day(day)
		Net.ask_day(day)
	var head := Kit.row(_box, 8)
	head.add_child(Kit.heading("Today's run", PixelSkin.C_ACCENT))
	head.add_child(Kit.dim(TodaysRun.date_text(day)))
	Kit.note(_box, said)
	_start_row(day)
	_box.add_child(Kit.wrapped("Everybody gets the same car, strip and weather. A try is used as soon as you line up. Your time starts when you leave, so only a red light can spoil it. There is no money in it, and your own car stays as it is.", PixelSkin.C_DIM))
	var cols := Kit.row(_box, 6)
	var left := Kit.column(cols, 4)
	left.size_flags_stretch_ratio = 0.9
	var right := Kit.column(cols, 4)
	_car(left, TodaysRun.plan(day))
	_days(left, day)
	_tries(right, day)
	_board(right, day)
	_wait = 2


func _car(col: VBoxContainer, p: Dictionary) -> void:
	var b := TodaysRun.build(p)
	var card := Kit.card(col, "", 2)
	card.add_child(Kit.picture(CarThumb.texture(p.car, TodaysRun.look(p.day)), PICTURE))
	card.add_child(Kit.wrapped(b.model.display_name, PixelSkin.C_TEXT, PixelSkin.HEAD))
	var s := b.to_spec()
	card.add_child(Kit.wrapped("%d hp, %d kg" % [roundi(CarBuild.peak_hp(s)), roundi(s.mass_kg)]))
	card.add_child(Kit.wrapped("Fitted: " + ", ".join(p.parts.map(func(id): return PartCatalog.get_part(id).display_name)), PixelSkin.C_DIM, PixelSkin.SMALL))
	var at := WorldData.venue(p.venue)
	card.add_child(Kit.wrapped("%s, %s" % [at.display_name, Units.distance(p.finish_m)]))
	card.add_child(Kit.wrapped(p.cond.summary(), PixelSkin.C_DIM, PixelSkin.SMALL))


func _tries(col: VBoxContainer, day: int) -> void:
	var book := TodayBook.mine()
	var card := Kit.card(col, "Your tries", 1)
	var best := book.best_et(day)
	for i in TodaysRun.TRIES:
		var r := Kit.row(card)
		r.add_child(Kit.dim("Try %d" % (i + 1)))
		var t: Dictionary = book.tries(day)[i] if i < book.tries(day).size() else {}
		var what := "Not used yet"
		var colour := PixelSkin.C_DIM
		if not t.is_empty() and t.why == "":
			what = "%.3f s at %.0f km/h" % [t.et, Units.kmh(t.mph)]
			colour = PixelSkin.C_TEXT
			if t.et == best:
				what = "Best: " + what
				colour = PixelSkin.C_ACCENT
		elif not t.is_empty():
			what = TodayBook.WHY[t.why]
			colour = PixelSkin.C_BAD
		var l := Kit.wrapped(what, colour)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(l)


## Everybody's best of the day, the house ghosts between them: [{"name", "et", "mph", "you"}], quickest first.
static func rows(day: int) -> Array:
	var out := []
	var book := TodayBook.mine()
	var mine := book.best_et(day)
	var board := Net.board_of(day)
	var me := Net.player_name(Net.my_id) if not board.is_empty() else ""
	if mine > 0.0:
		out.append({"name": "You", "et": mine, "mph": float(book.days[day].best.mph), "you": true})
	for r in board.get("rows", []):
		if r.name != me or mine <= 0.0:
			out.append({"name": r.name, "et": r.et, "mph": r.mph, "you": r.name == me})
	if TodaysRun.has_house(day):
		for g in TodaysRun.house(day):
			out.append({"name": g.name, "et": float(g.et), "mph": float(g.mph), "you": false})
	out.sort_custom(func(a, b): return a.et < b.et)
	return out


## Whose times these are, said plainly.
static func whose(day: int) -> String:
	if Net.state != Net.State.ONLINE:
		return "Only your own times are on this board. The three ghosts come with the game. To see your friends here, connect to their server."
	var board := Net.board_of(day)
	if board.is_empty():
		return "Only your own times are on this board: the server has sent none for today. The three ghosts come with the game."
	if board.place > 0:
		return "From the friends server. You are number %d of %d." % [board.place, board.of]
	return "From the friends server. Drivers so far: %d." % board.of


func _board(col: VBoxContainer, day: int) -> void:
	var card := Kit.card(col, "The board", 1)
	card.add_child(Kit.wrapped(whose(day), PixelSkin.C_DIM, PixelSkin.SMALL))
	var ready := TodaysRun.has_house(day)
	var next := TodayTry.ghost_for(day) if ready and TodayBook.mine().tries_left(day) > 0 else {}
	var list := rows(day)
	for i in list.size():
		var r: Dictionary = list[i]
		var line := Kit.row(card)
		var no := Kit.dim("%d." % (i + 1))
		no.custom_minimum_size.x = 12
		line.add_child(no)
		line.add_child(Kit.wrapped(r.name, PixelSkin.C_ACCENT if r.you else PixelSkin.C_TEXT))
		if not next.is_empty() and absf(float(next.et) - r.et) < 0.0005 and next.name == r.name:
			line.add_child(Kit.text("you race this one", PixelSkin.C_GO, PixelSkin.SMALL))
		line.add_child(Kit.strong("%.3f s" % r.et, PixelSkin.C_ACCENT if r.you else PixelSkin.C_TEXT))
	if not ready:
		card.add_child(Kit.wrapped("The three ghosts are on their way to the strip.", PixelSkin.C_DIM))
	var before: Array = Net.board_of(day).get("before", [])
	if not before.is_empty():
		var old := Kit.card(col, "The quickest before", 1)
		for r in before:
			Kit.fact(old, TodaysRun.date_text(r.day), "%s, %.3f s" % [r.name, r.et])
	if Net.state != Net.State.ONLINE and _connect.is_valid():
		Kit.button(card, "Connect to friends", _connect)


func _start_row(day: int) -> void:
	var book := TodayBook.mine()
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	_box.add_child(row)
	start_button = null
	if book.tries_left(day) <= 0:
		row.add_child(Kit.text("No tries left today. The next run comes in %d h %d min." % [TodaysRun.seconds_left() / 3600, TodaysRun.seconds_left() % 3600 / 60], PixelSkin.C_ACCENT))
		return
	start_button = Kit.button(row, "Start try %d of %d" % [book.tries(day).size() + 1, TodaysRun.TRIES], _start, true)
	row.add_child(Kit.dim("Race against"))
	row.add_child(choice(book.against, func(how):
		book.against = how
		book.save()
		_redraw.call()))


## The list of who to race, also for test drives.
static func choice(now: String, picked: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for c in NextGhost.CHOICES:
		o.add_item(c[1])
		if c[0] == now:
			o.select(o.item_count - 1)
	o.item_selected.connect(func(i): picked.call(NextGhost.CHOICES[i][0]))
	return o


func _days(left: VBoxContainer, day: int) -> void:
	var book := TodayBook.mine()
	var r := Kit.row(Kit.card(left), 8)
	var cup := Kit.picture(cup_picture())
	cup.modulate = Color.WHITE if book.trophies > 0 else Color(0.35, 0.35, 0.4)
	r.add_child(cup)
	var col := Kit.column(r, 0)
	var row := book.row_on(day)
	col.add_child(Kit.wrapped("Trophies: %d" % book.trophies))
	col.add_child(Kit.wrapped("Days in a row with a time: %d" % row))
	col.add_child(Kit.wrapped("Seven make a trophy. " + ("Your missed day is forgiven." if row > 0 and book.missed else "One missed day is forgiven."), PixelSkin.C_DIM, PixelSkin.SMALL))


static func cup_picture() -> Texture2D:
	if _cup == null:
		_cup = ImageTexture.create_from_image(RoadCups._cup(CUP))
	return _cup
