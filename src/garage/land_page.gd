class_name LandPage
extends RefCounted
## The land next door on the screen (Land has the rules): buying it and building on it, the car stand with its cars and
## today's offers, and the parts shop with its shelves, the bench and the upgrades that could come off your car.

## What the last press said, when it didn't work (or what it did).
var said := ""
var said_good := false

var _garage: Node
var _boxes: Dictionary
var _buttons: Dictionary

const LISTED := "It's on the stand and out of your garage. A buyer who pays your price takes it without asking: they come in the morning."


static func pages() -> Array:
	return [["land", "Your land"], ["stand", "Car stand"], ["shop", "Parts shop"]]


func _init(garage: Node, pages_of: Dictionary) -> void:
	_garage = garage
	_boxes = pages_of.boxes
	_buttons = pages_of.buttons


## Everything after a press: saved, shown, and what it said kept for one look.
func _did(no: String, yes := "") -> void:
	said = no if no != "" else yes
	said_good = no == ""
	if no == "":
		Session.save_build()
	_garage._refresh()


func refresh() -> void:
	for id in _boxes:
		Kit.clear(_boxes[id])
	var c := Session.career
	if c == null:
		_boxes.land.add_child(Kit.wrapped("The land next door is for careers."))
		return
	for id in _boxes:
		Kit.note(_boxes[id], said, said_good)
	said = ""
	_buttons.stand.text = "Car stand (%d)" % c.land.cars.size() if Land.is_open(c, "stand") else "Car stand"
	_buttons.shop.text = "Parts shop (%d)" % c.land.parts.size() if Land.is_open(c, "shop") else "Parts shop"
	_land(_boxes.land, c)
	_stand(_boxes.stand, c)
	_shop(_boxes.shop, c)


# --- the land ---------------------------------------------------------------------------------

func _land(box: VBoxContainer, c: Career) -> void:
	if not Land.owned(c):
		var card := Kit.card(box, "The lot next door")
		card.add_child(Kit.wrapped("An empty lot beside the garage, fenced, with a gate onto the road. Build a car stand on it and people who drive by buy your cars for more than any dealer pays. Build a parts shop and sell the parts you don't need, or rebuild junk on its bench and sell that."))
		Kit.fact(card, "The land", "%s, then %s a week" % [Career.fmt_money(Land.PRICE), Career.fmt_money(int(Land.UPKEEP.land))], PixelSkin.C_ACCENT)
		var all := Land.PRICE
		var weekly := int(Land.UPKEEP.land)
		for what in Land.BUILD:
			Kit.fact(card, "Car stand, built later" if what == "stand" else "Parts shop, built later", "%s, then %s a week" % [Career.fmt_money(int(Land.BUILD[what].price)), Career.fmt_money(int(Land.UPKEEP[what]))])
			all += int(Land.BUILD[what].price)
			weekly += int(Land.UPKEEP[what])
		Kit.fact(card, "All of it", "%s, then %s a week with the bills" % [Career.fmt_money(all), Career.fmt_money(weekly)], PixelSkin.C_ACCENT)
		var r := Kit.row(box)
		var b := Kit.button(r, "Buy the land for %s" % Career.fmt_money(Land.PRICE), func(): _did(Land.buy(c), "The land is yours. Build on it."), true)
		Kit.ask(b, "Buy it? Press again", func(): _did(Land.buy(c), "The land is yours. Build on it."))
		b.disabled = c.money < Land.PRICE
		if b.disabled:
			r.add_child(Kit.dim("You have %s." % Career.fmt_money(c.money)))
		return
	for what in Land.BUILD:
		_building(box, c, what)
	Kit.fact(box, "Upkeep, with Sunday's bills", "%s a week" % Career.fmt_money(Land.upkeep(c)))
	if not c.land.sold.is_empty():
		var card := Kit.card(box, "Sold lately")
		var list: Array = c.land.sold.duplicate()
		list.reverse()
		for s in list:
			Kit.fact(card, "Day %d  %s" % [int(s.day), str(s.what)], Career.fmt_money(int(s.price)), PixelSkin.C_GO)


func _building(box: VBoxContainer, c: Career, what: String) -> void:
	var title := "Car stand" if what == "stand" else "Parts shop"
	var r := Kit.row(Kit.card(box), 8)
	r.add_child(Kit.picture(Icons.get_icon("offer" if what == "stand" else "shop"), Vector2(26, 26)))
	var col := Kit.column(r, 0)
	col.add_child(Kit.fill(Kit.strong(title)))
	col.add_child(Kit.wrapped("Room for %d cars. Buyers come by every day and pay what a car is worth, and more if they like it." % Land.STAND_PLACES if what == "stand"
		else "%d shelves for parts, and a bench to rebuild worn ones. Buyers pay a little over half a new part's price, less for wear." % Land.SHELVES, PixelSkin.C_DIM, PixelSkin.SMALL))
	if Land.is_open(c, what):
		r.add_child(Kit.strong("It is open", PixelSkin.C_GO))
		Kit.button(r, "Go in", func(): _garage.show_section("lot", what), true)
	elif Land.building(c, what):
		r.add_child(Kit.text("Open on day %d" % int(c.land[what]), PixelSkin.C_ACCENT))
	else:
		var cost: Dictionary = Land.BUILD[what]
		var b := Kit.button(r, "Build: %s, %d days" % [Career.fmt_money(int(cost.price)), int(cost.days)], func(): _did(Land.build(c, what), "The builders start tomorrow."), true)
		Kit.ask(b, "Build it? Press again", func(): _did(Land.build(c, what), "The builders start tomorrow."))
		b.disabled = c.money < int(cost.price)
		col.add_child(Kit.dim("Upkeep %s a week" % Career.fmt_money(int(Land.UPKEEP[what])), PixelSkin.SMALL))


func _not_open(box: VBoxContainer, c: Career, what: String) -> bool:
	if Land.is_open(c, what):
		return false
	var title := "car stand" if what == "stand" else "parts shop"
	if Land.building(c, what):
		box.add_child(Kit.wrapped("The builders are at work. Your %s opens on day %d." % [title, int(c.land[what])], PixelSkin.C_ACCENT))
	else:
		box.add_child(Kit.wrapped("There is no %s yet. Buy the land next door and build one." % title, PixelSkin.C_DIM))
		Kit.button(box, "Your land", func(): _garage.show_section("lot", "land"), true)
	return true


## +-5 % of what buyers think it is worth, to the nearest `step`.
static func _step(price: int, fair: float, by: int, step: int) -> int:
	return clampi(roundi((price + by * fair * 0.05) / step) * step, Land.MIN_PRICE, Land.MAX_PRICE)


static func _chance_text(p: float) -> String:
	if p <= 0.0:
		return "nobody pays that"
	if p >= 0.5:
		return "a buyer most days"
	return "a buyer every %d days or so" % maxi(1, roundi(1.0 / p))


# --- the car stand -----------------------------------------------------------------------------

func _stand(box: VBoxContainer, c: Career) -> void:
	if _not_open(box, c, "stand"):
		return
	for l in c.land.cars:
		if int(l.offer) > 0:
			var name := CarCatalog.get_model(str(l.car.model)).display_name
			Kit.offer(box, "A buyer offers %s for your %s (you ask %s). The offer is good until tonight." % [Career.fmt_money(int(l.offer)), name, Career.fmt_money(int(l.price))])
			var r := Kit.row(box)
			var take := Kit.button(r, "Take %s" % Career.fmt_money(int(l.offer)), func(): pass, true)
			Kit.ask(take, "Sell it for %s? Press again" % Career.fmt_money(int(l.offer)), func(): _did(Land.accept_offer(c, int(l.id)), "Sold. The money is yours."))
			var no := Kit.button(r, "No", func(): pass)
			Kit.ask(no, "Send them away? Press again", func(): _did(Land.decline_offer(c, int(l.id)), "They shrug and leave."))
	box.add_child(Kit.heading("On the stand: %d of %d" % [c.land.cars.size(), Land.STAND_PLACES]))
	if c.land.cars.is_empty():
		box.add_child(Kit.wrapped("Nothing on the stand. Put a car from your garage on it below.", PixelSkin.C_DIM))
	for l in c.land.cars:
		var fair := Land.car_fair(l.car)
		var r: HBoxContainer = _garage._car_row(box, l.car)
		Kit.button(r, "Take back", func(): _did(Land.unlist_car(c, int(l.id)), "Back in your garage."))
		var info := Kit.row(box, 4)
		info.add_child(Kit.fill(Kit.text("Asking %s, %d%% of what buyers pay, %d days here: %s." % [Career.fmt_money(int(l.price)), roundi(100.0 * int(l.price) / fair),
			c.day - int(l.since), _chance_text(Land.car_chance(c, l))], PixelSkin.C_TEXT, PixelSkin.SMALL)))
		Kit.button(info, "-5%", func(): _did(Land.price_car(c, int(l.id), _step(int(l.price), fair, -1, 50))))
		Kit.button(info, "+5%", func(): _did(Land.price_car(c, int(l.id), _step(int(l.price), fair, 1, 50))))
	box.add_child(Kit.heading("In your garage"))
	if c.cars.is_empty():
		box.add_child(Kit.wrapped("Only the car you drive is at home, and that one isn't for sale. Drive another and this one can go on the stand.", PixelSkin.C_DIM))
	for i in c.cars.size():
		var b := CarSave.parse(c.cars[i])
		if b == null:
			continue
		var fair := Land.car_fair(c.cars[i])
		var asking := roundi(fair / 50.0) * 50
		var r: HBoxContainer = _garage._car_row(box, c.cars[i])
		var col := Kit.column(r, 0)
		col.add_child(Kit.dim("Buyers pay about %s" % Career.fmt_money(roundi(fair)), PixelSkin.SMALL))
		col.add_child(Kit.dim("A dealer pays %s" % Career.fmt_money(Career.car_sell_price(b)), PixelSkin.SMALL))
		var put := Kit.button(r, "Put up for %s" % Career.fmt_money(asking), func(): pass, true)
		Kit.ask(put, "Out of your garage? Press again", func(): _did(Land.list_car(c, i, asking), LISTED))
		put.disabled = c.land.cars.size() >= Land.STAND_PLACES or b.origin == "hot"
		if put.disabled:
			col.add_child(Kit.dim("No papers: not for the stand" if b.origin == "hot" else "The stand is full", PixelSkin.SMALL))
	box.add_child(Kit.wrapped("Buyers come in the morning. At what it's worth a car usually goes within a week; ask more and you wait longer, and some offer less. Weekends are busier.", PixelSkin.C_DIM, PixelSkin.SMALL))


# --- the parts shop ----------------------------------------------------------------------------

func _shop(box: VBoxContainer, c: Career) -> void:
	if _not_open(box, c, "shop"):
		return
	box.add_child(Kit.heading("On the shelves: %d of %d" % [c.land.parts.size(), Land.SHELVES]))
	if c.land.parts.is_empty():
		box.add_child(Kit.wrapped("Empty shelves. Put spare parts on them below.", PixelSkin.C_DIM))
	for l in c.land.parts:
		var fair := Land.part_fair(l)
		var r: HBoxContainer = _garage._part_row(box, l)
		Kit.button(r, "Take back", func(): _did(Land.unlist_part(c, int(l.id)), "Back in your storage."))
		var info := Kit.row(box, 4)
		info.add_child(Kit.fill(Kit.text("Asking %s, %d%% of what buyers pay: %s." % [Career.fmt_money(int(l.price)), roundi(100.0 * int(l.price) / fair),
			_chance_text(Land.part_chance(c, l))], PixelSkin.C_TEXT, PixelSkin.SMALL)))
		Kit.button(info, "-5%", func(): _did(Land.price_part(c, int(l.id), _step(int(l.price), fair, -1, 5))))
		Kit.button(info, "+5%", func(): _did(Land.price_part(c, int(l.id), _step(int(l.price), fair, 1, 5))))
	box.add_child(Kit.heading("Your storage"))
	if c.inventory.is_empty():
		box.add_child(Kit.wrapped("No spare parts. The junkyard sells them as found; rebuilt here they sell for more.", PixelSkin.C_DIM))
	for i in c.inventory.size():
		var item: Dictionary = c.inventory[i]
		var p := PartCatalog.get_part(str(item.part))
		var r: HBoxContainer = _garage._part_row(box, item)
		if p.price <= 0:
			r.add_child(Kit.dim("Factory part"))
			continue
		var acts := Kit.row(box, 4)
		var fair := Land.part_fair(item)
		var asking := maxi(Land.MIN_PRICE, roundi(fair / 5.0) * 5)
		acts.add_child(Kit.fill(Kit.text("Buyers pay about %s" % Career.fmt_money(roundi(fair)), PixelSkin.C_DIM, PixelSkin.SMALL)))
		if float(item.wear) > Land.REBUILT_WEAR and Repair.can_repair(p):
			var cost: Array = Land.rebuild_cost(item)
			var fix := Kit.button(acts, "Rebuild: %s, %s" % [Career.fmt_money(int(cost[0])), _hours(float(cost[1]))], func(): pass)
			Kit.ask(fix, "Pay %s? Press again" % Career.fmt_money(int(cost[0])), func(): _did(_rebuild(c, i), "Rebuilt: like new, and looked over."))
			fix.disabled = c.money < int(cost[0]) or c.hours_left + 1e-6 < float(cost[1])
			if fix.disabled:
				fix.tooltip_text = "Not enough money" if c.money < int(cost[0]) else "Not enough hours left today"
				acts.add_child(Kit.dim(fix.tooltip_text, PixelSkin.SMALL))
		var put := Kit.button(acts, "On a shelf for %s" % Career.fmt_money(asking), func(): _did(Land.list_part(c, i, asking), "On the shelf. Buyers come in the morning."), true)
		put.disabled = c.land.parts.size() >= Land.SHELVES
	_off_the_car(box, c)


func _rebuild(c: Career, i: int) -> String:
	if i >= 0 and i < c.inventory.size():
		var p := PartCatalog.get_part(str(c.inventory[i].part))
		var cost: Array = Land.rebuild_cost(c.inventory[i])
		var why := Session.can_work(float(cost[1]), int(cost[0]))
		if why != "":
			return why
		if p != null and _garage.has_method("_show_work"):
			_garage._show_work("Rebuilding: %s" % Land._part_name(c.inventory[i]), p, float(cost[1]))
	return Land.rebuild(c, i)


## Upgrades on the car you drive that could come off for the shop.
func _off_the_car(box: VBoxContainer, c: Career) -> void:
	var b := Session.build
	var slots := Land.strippable(b)
	box.add_child(Kit.heading("Off your %s" % b.model.display_name))
	if slots.is_empty():
		box.add_child(Kit.wrapped("Nothing on it but factory parts.", PixelSkin.C_DIM))
		return
	box.add_child(Kit.wrapped("Take an upgrade off and it goes to your storage with its wear. Where the car can't do without, a new factory part goes in.", PixelSkin.C_DIM, PixelSkin.SMALL))
	for slot in slots:
		var r := Kit.row(Kit.card(box), 8)
		r.add_child(Kit.picture(ArtLibrary.part(b.parts[slot].id), Vector2(30, 26)))
		var col := Kit.column(r, 0)
		col.add_child(Kit.fill(Kit.strong(PartLine.part_name(b.parts[slot], b.line_of(slot)))))
		col.add_child(Kit.fill(Kit.dim("%s, %d%% worn" % [PartText.slot(slot), roundi(float(b.wear.get(slot, 0.0)))], PixelSkin.SMALL)))
		var cost: Array = Land.strip_cost(c, b, slot)
		var label := "Take off, %s" % _hours(float(cost[1])) if int(cost[0]) == 0 else "Take off: factory part %s, %s" % [Career.fmt_money(int(cost[0])), _hours(float(cost[1]))]
		var off := Kit.button(r, label, func(): _did(_strip(c, slot), "It's in your storage now."))
		var long := float(cost[1]) > c.hours_left + 1e-6 and c.hours_left > 0.0
		if long:
			col.add_child(Kit.fill(Kit.text("Takes more than today: the car is in pieces until day %d" % c.ready_day(float(cost[1])), PixelSkin.C_ACCENT, PixelSkin.SMALL)))
		Kit.ask(off, "In pieces until day %d. Press again" % c.ready_day(float(cost[1])) if long else "Take it off? Press again", func(): _did(_strip(c, slot), "It's in your storage now." if c.carry_hours <= 0.0 else "It's in your storage. The car is in pieces until day %d." % c.ready_day()))


func _strip(c: Career, slot: String) -> String:
	var b := Session.build
	if not b.parts.has(slot):
		return "Nothing fitted there"
	var cost: Array = Land.strip_cost(c, b, slot)
	var why := Session.can_work(float(cost[1]), int(cost[0]), true)
	if why != "":
		return why
	if _garage.has_method("_show_work"):
		_garage._show_work("Taking off: %s" % PartLine.part_name(b.parts[slot], b.line_of(slot)), b.parts[slot], float(cost[1]))
	why = Land.strip(c, b, slot)
	if why == "" and Net.state == Net.State.ONLINE:
		Net.send_car()  # friends race the car as it is now
	return why


static func _hours(h: float) -> String:
	return "%d h" % roundi(h) if absf(h - roundf(h)) < 0.05 else "%.1f h" % h


# --- at the garage ------------------------------------------------------------------------------

## A sign on the lot as it is seen through the garage window: for sale, or what is on it.
static func dress(spot: Control, c: Career) -> void:
	var sign := PanelContainer.new()
	var box := PixelSkin.flat_box(Color("f4efe1") if not Land.owned(c) else Color("1d2029"), 2)
	box.border_color = PixelSkin.C_BAD if not Land.owned(c) else PixelSkin.C_ACCENT
	box.set_border_width_all(1)
	box.content_margin_left = 2
	box.content_margin_right = 2
	box.content_margin_top = 0
	box.content_margin_bottom = 0
	sign.add_theme_stylebox_override("panel", box)
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := "FOR SALE"
	if Land.owned(c):
		words = "STAND" if Land.is_open(c, "stand") else ("SHOP" if Land.is_open(c, "shop") else "SOLD")
		if Land.is_open(c, "stand") and Land.is_open(c, "shop"):
			words = "CARS + PARTS"
	var l := Kit.text(words, PixelSkin.C_BAD if not Land.owned(c) else PixelSkin.C_ACCENT, PixelSkin.SMALL, "strong")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.add_child(l)
	spot.add_child(sign)
	sign.reset_size()
	sign.position = Vector2(roundf((spot.size.x - sign.size.x) / 2.0), spot.size.y - sign.size.y - 4.0)
