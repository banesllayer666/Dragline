extends GutTest
## Repairing worn parts (Repair): priced by the part and the wear, always under a new one, takes hours, and no money printer.

const GARAGE := "res://src/garage/garage.tscn"
const SAVE := "user://test_repair.json"
const STINGER := "vortek_stinger_gt"
## What an hour in the workshop pays from customers in the first region (WorkOrders: $36-50 for a service, $28-40 fitting).
const HOUR_PAY := 40

var g: Node


func before_each():
	Session.save_path = SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.workshop_money = 0
	Session.workshop_hours = 0.0


func after_each():
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	Session.workshop_money = 0
	Session.workshop_hours = 0.0
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func _open() -> Node:
	g = add_child_autofree(load(GARAGE).instantiate())
	g.scene_changer = func(_p): pass
	return g


func _stock(slot: String, model := STINGER) -> Part:
	var m := CarCatalog.get_model(model)
	return PartCatalog.get_part(m.stock_parts[slot])


func test_an_engine_costs_more_to_repair_than_a_suspension():
	for id in [STINGER, "brennwald_stark", "corvara_zenit"]:
		var m := CarCatalog.get_model(id)
		for w in [10.0, 50.0, 90.0]:
			var engine := Repair.price(_stock("short_block", id), "standard", w, m)
			var shocks := Repair.price(_stock("suspension_front", id), "standard", w, m)
			assert_gt(engine, shocks, "%s at %d%%" % [id, w])
	assert_gt(Repair.hours(_stock("short_block"), 10.0), Repair.hours(_stock("suspension_front"), 10.0), "and takes longer")


func test_a_new_block_costs_more_than_new_shocks_and_a_car_of_parts_what_it_did():
	var m := CarCatalog.get_model(STINGER)
	assert_gt(Career.renew_cost(_stock("short_block"), "standard", m), Career.renew_cost(_stock("suspension_rear"), "standard", m))
	assert_eq(Career.renew_cost(_stock("tyres"), "standard", m), 150, "tyres as before")
	var total := 0.0
	for slot in ["short_block", "heads", "gearbox", "cams", "clutch", "differential", "tyres", "fuel_system", "intake", "ignition", "suspension_front", "suspension_rear"]:
		total += Repair.weight(slot)
	assert_almost_eq(total / 12.0, 1.0, 0.01, "the factory slots average the old flat price")


func test_cost_and_hours_rise_with_wear():
	var m := CarCatalog.get_model(STINGER)
	for p in PartCatalog.all():
		if not Repair.can_repair(p):
			continue
		var last := 0
		var last_h := 0.0
		for w in range(10, 101, 10):
			var now := Repair.price(p, "standard", float(w), m)
			var h := Repair.hours(p, float(w))
			assert_gte(now, last, "%s at %d%%" % [p.id, w])
			assert_gte(h, last_h, "%s at %d%%" % [p.id, w])
			last = now
			last_h = h
		assert_gt(Repair.price(p, "standard", 90.0, m), Repair.price(p, "standard", 10.0, m) * 4, p.id + ": heavy wear is much dearer")
	assert_eq(Repair.price(_stock("cams"), "standard", 0.5, m), 0, "nothing to repair")
	assert_eq(Repair.hours(_stock("cams"), 0.5), 0.0)


func test_repairing_is_always_cheaper_than_a_new_part():
	for id in [STINGER, "kanzai_mame", "corvara_zenit"]:
		var m := CarCatalog.get_model(id)
		for p in PartCatalog.all():
			if not Repair.can_repair(p):
				continue
			for line in PartLine.ORDER:
				var new := Repair.new_price(p, line, m)
				for w in range(1, 101, 3):
					var cost := Repair.price(p, line, float(w), m)
					assert_lt(cost, new, "%s %s %s at %d%%" % [id, line, p.id, w])
					if p.price <= 0:  # a factory part: at most 60 % of a new one
						assert_lte(cost, ceili(new * 0.6) + 1, "%s %s at %d%%" % [line, p.id, w])
				assert_lte(Repair.price(p, line, 10.0, m), ceili(new * 0.15), "a little wear is a small job: " + p.id)


func test_tyres_are_bought_and_faults_need_a_new_part():
	Session.start_career("normal", 3)
	_open()
	var b := Session.build
	b.wear["tyres"] = 70.0
	assert_ne(g.repair_part("tyres"), "")
	assert_eq(float(b.wear.tyres), 70.0)
	b.wear["ignition"] = 60.0
	b.add_fault("ignition_coil", 0.0)
	var money := Session.career.money
	var said: String = g.repair_part("ignition")
	assert_true(said.begins_with("Repaired"), said)
	assert_almost_eq(float(b.wear.ignition), 6.0, 0.01, "a repaired part keeps a little wear")
	assert_true(b.has_fault("ignition_coil"), "the fault stays")
	assert_eq(Session.career.money, money - Repair.price(b.parts.ignition, "standard", 60.0, b.model))
	assert_false(Repair.slots_to_repair(b).has("ignition"), "just repaired: not in Repair all")
	b.wear["cams"] = 3.0
	assert_eq(g.repair_part("cams"), "Nothing to repair: it is as good as new")


func test_a_worn_starter_takes_days_not_an_afternoon():
	for id in ["kanzai_mame", "brennwald_stark"]:
		Session.start_career("normal", 3, id)
		_open()
		var c := Session.career
		var all: Array = g.repair_all_cost()
		gut.p("%s: repair all %s in %.1f h (%d parts), with %s" % [id, Career.fmt_money(int(all[0])), all[1], all[2], Career.fmt_money(c.money)])
		assert_gt(float(all[1]), c.day_hours() * 2.0, id + ": more than two days of work")
		assert_lt(int(all[0]), Career.START_MONEY / 5, id + ": but affordable from the start")
		var said: String = g.repair_all()
		assert_true(said.begins_with("Repaired"), said)
		assert_gt(c.carry_hours, 0.0, "the work goes on tomorrow")
		assert_true(Session.build.apart, "the car stays in pieces")
		Session.build.wear["cams"] = 50.0
		assert_string_contains(g.repair_part("cams"), "Not enough hours left today")
		g.queue_free()


func test_one_part_at_a_time_runs_out_of_hours():
	Session.start_career("normal", 3, "brennwald_stark")
	_open()
	var c := Session.career
	var done := 0
	for slot in Repair.slots_to_repair(Session.build):
		if g.repair_part(slot).begins_with("Repaired"):
			done += 1
	assert_lt(done, Repair.slots_to_repair(Starters.build("brennwald_stark")).size(), "not everything on day one")
	assert_eq(c.hours_left, 0.0)
	var still := Session.build.wear.values().filter(func(w): return w > 50.0).size()
	var worn := Starters.build("brennwald_stark").wear.values().filter(func(w): return w > 50.0).size()
	assert_eq(still + done, worn, "the rest wait for tomorrow (and the tyres for new ones)")


func test_no_tool_is_slower():
	Session.start_career("normal", 3)
	var c := Session.career
	var turbo := PartCatalog.get_part("t61_turbo")
	var slow := Repair.hours(turbo, 50.0, c)
	c.tools.append(turbo.required_tool)
	assert_almost_eq(slow, Repair.hours(turbo, 50.0, c) * Career.NO_TOOL_FACTOR, 0.5)


func test_a_new_factory_block_takes_a_day_of_work():
	Session.start_career("normal", 3)
	assert_eq(Session.career.fit_hours(_stock("short_block")), Repair.SLOT_HOURS.short_block * Career.NO_TOOL_FACTOR, "no engine hoist yet: three times as long")
	Session.career.tools.append("engine_hoist")
	assert_eq(Session.career.fit_hours(_stock("short_block")), Repair.SLOT_HOURS.short_block)
	assert_eq(Session.career.fit_hours(_stock("tyres")), 0.5)


## Repair your starter and sell it at its best (the stand, Land.best_price): what the repairs add pays less than the same
## hours of customer work. (Repair.restore picks the repairs that pay.)
func test_repairing_then_selling_your_car_pays_less_than_working():
	for s in Starters.ALL:
		var b := Starters.build(s.id)
		var before := Land.best_price(b)
		var r := Repair.restore(b)
		if r.slots.is_empty():
			continue
		var gain: int = int(r.sell) - before - int(r.money)
		gut.p("%s: +%s for %.1f h at the stand, $%.0f an hour" % [s.id, Career.fmt_money(gain), r.hours, gain / maxf(0.5, r.hours)])
		assert_lt(gain, float(r.hours) * HOUR_PAY, s.id)


## Every repair adds to a car's worth about what it costs with its hours (Career.put_right), for a $2k car as for a
## supercar: at the stand, no single repair pays better than customer work.
func test_no_single_repair_pays_better_than_working():
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for m in CarCatalog.all():
		var b := CarBuild.stock(m)
		for slot in b.parts:
			b.wear[slot] = float(dice.randi_range(10, 95))
		for slot in Repair.slots_to_repair(b):
			var t := CarSave.twin(b)
			var p: Part = t.parts[slot]
			var w := float(t.wear[slot])
			var before := Land.best_price(t)
			Repair.apply(t, slot)
			var gain := Land.best_price(t) - before - Repair.price(p, t.line_of(slot), w, m)
			assert_lt(gain, Repair.hours(p, w) * HOUR_PAY + 2.0, "%s %s at %d%%" % [m.id, slot, w])


## Cars from the market (inspected, at the asking price), repaired as well as it pays and sold at the stand a little over
## what its buyers think (or to the dealer): never more than the hours would have paid at customer work.
func test_market_cars_cannot_be_flipped_with_repairs():
	Session.start_career("normal", 5)
	var c := Session.career
	var best := -1e9
	for day in 20:
		c.roll_car_offers()
		for i in c.car_offers.size():
			c.hours_left = 10.0
			c.inspect_offer(i)
			var o: Dictionary = c.car_offers[i]
			var b := CarSave.parse(o.car)
			var r := Repair.restore(b)
			var profit: int = int(r.sell) - int(o.price) - int(r.money)
			best = maxf(best, profit - float(r.hours) * HOUR_PAY)
			assert_lt(profit, float(r.hours) * HOUR_PAY, "%s %s" % [o.kind, b.model.id])
			assert_lt(Career.car_sell_price(b) - int(o.price), 0, "nor straight to the dealer")
		c.day += 1
	gut.p("best market flip, over the hours' pay: %d" % best)


## The barn find is a bargain to race, but repairing and selling it on at the stand pays no more than the hours.
func test_barn_finds_cannot_be_flipped_with_repairs():
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for m in CarCatalog.all():
		for i in 4:
			var b := CarBuild.stock(m)
			b.km = dice.randi_range(90, 220) * 1000
			for slot in b.parts:
				b.wear[slot] = float(dice.randi_range(45, 85))
			var price := DayEvents.barn_price(b)
			assert_lt(price, Career.car_value(b), m.id + ": cheaper than the market")
			var r := Repair.restore(b)
			assert_lte(int(r.sell) - price - int(r.money), roundi(float(r.hours) * HOUR_PAY), m.id)


## A junkyard part fitted, repaired and taken off again, sold to the dealer or at a parts shop: the hours it takes pay
## worse than customer work (Career.part_floor prices junk so).
func test_junk_parts_repaired_pay_less_than_working():
	Session.start_career("normal", 5)
	var c := Session.career
	for day in 30:
		c.roll_junk_offers()
		for o in c.junk_offers:
			var p := PartCatalog.get_part(o.part)
			if not Repair.worn(p, float(o.wear)):
				continue
			var cost := Repair.price(p, o.get("line"), float(o.wear))
			var fixed := Career.make_item(p.id, Repair.after(float(o.wear)), str(o.fault), o.get("line"))
			var hours := Repair.hours(p, float(o.wear)) + 1.5 * Repair.labour_hours(p)
			var gain := maxf(Career.sell_value(fixed), Land.part_fair(fixed) * Land.BEST_ASK) - int(o.price) - cost
			assert_lt(gain, hours * HOUR_PAY, "%s %s at %d%%" % [o.get("line", "standard"), p.id, o.wear])
		c.day += 1


## A bought part is repaired on the same curve as a factory one: cheap when a little worn, dear when worn out, and at
## most 60 % of its rebuild (Replace), so repairing a worn-out forged block is clearly the cheaper choice.
func test_bought_parts_follow_the_curve():
	var m := CarCatalog.get_model(STINGER)
	for id in ["forged_54", "t61_turbo", "drag_shocks"]:
		var p := PartCatalog.get_part(id)
		var new := Repair.new_price(p, "standard", m)
		assert_lte(Repair.price(p, "standard", 90.0, m), ceili(new * 0.52), id + ": at 90 % about half of Replace")
		assert_lte(Repair.price(p, "standard", 10.0, m), ceili(new * 0.06), id + ": at 10 % a small job")
		assert_gt(Repair.price(p, "standard", 90.0, m), Repair.price(p, "standard", 50.0, m) * 2, id + ": a curve, not a line")


## A car in pieces can't be sold or sent to friends until the work is done.
func test_a_car_in_pieces_is_not_sold():
	Session.start_career("normal", 3)
	var c := Session.career
	c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_mame")), Livery.new()))
	c.cars[0]["apart"] = true
	var money := c.money
	assert_eq(Session.sell_car(0), "That car is still in pieces")
	assert_eq(c.money, money)
	assert_eq(c.cars.size(), 1)
	c.cars[0].erase("apart")
	assert_eq(Session.sell_car(0), "")


func test_the_service_tab_shows_repair_and_new_prices():
	Session.start_career("normal", 3, "kanzai_mame")
	_open()
	g.select_tab("service")
	await wait_process_frames(1)
	var texts := []
	_collect(g, texts)
	var joined := "\n".join(texts)
	assert_string_contains(joined, "Repair all 12 worn parts")
	assert_true(texts.any(func(t): return t.begins_with("Repair $")), "a repair price on each worn part")
	assert_true(texts.any(func(t): return t.begins_with("Replace $")), "and the new price next to it")


func _collect(n: Node, out: Array) -> void:
	if n is Button and n.is_visible_in_tree():
		out.append(n.text)
	for c in n.get_children():
		_collect(c, out)


func test_report():
	var m := CarCatalog.get_model(STINGER)
	var rows := []
	for slot in ["short_block", "heads", "gearbox", "cams", "suspension_front", "ignition"]:
		rows.append(_stock(slot))
	rows.append_array([PartCatalog.get_part("forged_54"), PartCatalog.get_part("t61_turbo"), PartCatalog.get_part("drag_shocks")])
	gut.p("%-18s %6s | %-14s | %-14s | %-14s" % ["part (Stinger GT)", "new", "10 %", "50 %", "90 %"])
	for p in rows:
		var cells := []
		for w in [10.0, 50.0, 90.0]:
			cells.append("$%d, %.1f h" % [Repair.price(p, "standard", w, m), Repair.hours(p, w)])
		gut.p("%-18s %6s | %-14s | %-14s | %-14s" % [p.id, "$%d, %.1f h" % [Repair.new_price(p, "standard", m), maxf(0.5, Repair.labour_hours(p))], cells[0], cells[1], cells[2]])
		for w in [10.0, 50.0, 90.0]:
			assert_lt(Repair.price(p, "standard", w, m), Repair.new_price(p, "standard", m), p.id)
	assert_eq(Repair.price(rows[0], "standard", 10.0, m), 19, "the note's table: a factory block at 10 %")
	assert_eq(Repair.price(rows[4], "standard", 10.0, m), 5, "and front suspension")
