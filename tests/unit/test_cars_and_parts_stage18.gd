extends GutTest
## Cars that differ, parts that matter (docs/superpowers/specs/2026-12-16-stats-campaign-newgame-design.md).


func after_each():
	Session.reset_to_stock()


func _best(b: CarBuild) -> float:
	return Tuner.best(b, Timeslip.QUARTER_M, null, 1).et


func _with(ids: Array, car := "vortek_stinger_gt") -> CarBuild:
	var b := CarBuild.stock(CarCatalog.get_model(car))
	for id in ids:
		assert_eq(b.install(PartCatalog.get_part(id)), "", id)
	return b


func test_cars_are_kinds_of_their_own():
	var drives := {}
	var gears := {}
	var sheets := {}
	var worst := {}
	var best := {}
	for m in CarCatalog.all():
		var st := CarStats.of(CarBuild.stock(m))
		drives[st.drive] = true
		gears[st.gears] = true
		sheets[str(st.figures)] = m.id
		for k in st.figures:
			worst[k] = mini(worst.get(k, 100), st.figures[k])
			best[k] = maxi(best.get(k, 0), st.figures[k])
	assert_eq(CarCatalog.all().size(), 81 - CarCatalog.WAITING_FOR_ART.size())
	assert_eq(drives.size(), 3, "rear, front and all-wheel drive")
	assert_gte(gears.size(), 6, "from one gear to six")
	assert_eq(sheets.size(), CarCatalog.all().size(), "no two sheets are the same")
	for k in worst:
		assert_gt(best[k] - worst[k], 35, "%s tells cars apart (%d to %d)" % [k, worst[k], best[k]])


func test_dearer_cars_are_quicker_on_the_whole():
	var cheap := 0.0
	var dear := 0.0
	var all := CarCatalog.all()
	for i in 15:
		cheap += CarStats.of(CarBuild.stock(all[i])).et / 15.0
		dear += CarStats.of(CarBuild.stock(all[-1 - i])).et / 15.0
	assert_gt(cheap - dear, 4.0)


func test_driven_wheels_matter():
	var s := _with([]).to_spec()
	var et := {}
	for d in 3:
		s.drive = float(d)
		et[d] = Tuner.pass_of(s).sixty
	assert_gt(et[1], et[0] + 0.05, "front-wheel drive gets away worse")
	assert_lt(et[2], et[0] - 0.02, "all-wheel drive gets away better")


func test_handling_holds_a_spinning_car():
	var s := _with(["t76_turbo", "race_fuel", "twin_disc"]).to_spec()
	s.boost_psi = 20.0
	s.handling = 0.2
	var loose: float = Tuner.pass_of(s).et
	s.handling = 0.9
	assert_lt(Tuner.pass_of(s).et, loose - 0.05)


func test_every_place_on_the_car_is_worth_spending_on():
	var turbo := ["t61_turbo", "high_flow_fuel", "drag_radial"]
	for step in [[[], "stock_clutch", turbo + ["twin_disc"], turbo, 0.3], [[], "", ["sequential"], [], 0.3], [[], "", ["quick_change"], [], 0.15], [[], "", ["alloy_58"], [], 0.2],
			[[], "", ["cnc_heads"], [], 0.12], [[], "", ["roller_cam"], [], 0.12], [[], "", ["tunnel_ram"], [], 0.08], [[], "", ["prog_ignition"], [], 0.06], [[], "", ["carbon_panels"], [], 0.1],
			[[], "", ["four_link"], [], 0.1], [[], "", ["tubular_front"], [], 0.08], [[], "", ["pro_slick"], [], 0.3]]:
		var before := _best(_with(step[3]))
		var after := _best(_with(step[2]))
		assert_gt(before - after, step[4], "%s is worth its money (%.3f to %.3f)" % [step[2][-1], before, after])


func test_engine_parts_help_past_the_pumps_limit():
	var turbo := ["t61_turbo", "high_flow_fuel", "twin_disc", "et_slick"]
	var b := _with(turbo)
	b.tune.boost_psi = 12.0
	var more := _with(turbo + ["alloy_58", "cnc_heads"])
	more.tune.boost_psi = 12.0
	assert_gt(CarBuild.peak_hp(more.to_spec()), CarBuild.peak_hp(b.to_spec()) + 20.0)


func test_electric_cars():
	var m := CarCatalog.get_model("nordvik_volt")
	var b := CarBuild.stock(m)
	assert_eq(b.to_spec().gear_count(), 1)
	assert_string_contains(b.install(PartCatalog.get_part("t61_turbo")), "electric")
	assert_eq(b.install(PartCatalog.get_part("ev_short_block_2")), "")
	for slot in Part.SLOTS:
		if not CarBuild.OPTIONAL_SLOTS.has(slot):
			assert_true(b.parts.has(slot), slot)


func test_the_best_tune_is_not_the_same_for_all():
	var afr := {}
	for m in CarCatalog.all():
		var b := CarBuild.stock(m)
		afr["%.2f %.1f" % [b.best_afr(), b.best_adv()]] = true
	assert_gt(afr.size(), 20)
	var t := _with(["t76_turbo", "race_fuel"])
	var calm := t.best_adv()
	t.tune.boost_psi = 22.0
	assert_lt(t.best_adv(), calm - 3.0, "boost wants less advance")


func test_durable_cars_wear_slower():
	var worn := {}
	for id in ["vortek_ox", "vortek_rail"]:
		var b := CarBuild.stock(CarCatalog.get_model(id))
		var log: DataLog = Tuner.pass_of(b.to_spec(), Timeslip.QUARTER_M, 1, 0.0, true).log
		var dice := RandomNumberGenerator.new()
		dice.seed = 3
		for i in 5:
			FaultModel.after_run(b, log, dice)
		worn[id] = float(b.wear.tyres)
	assert_lt(worn.vortek_ox * 2.0, worn.vortek_rail)


func test_a_parts_card_says_what_it_does_for_you():
	var said := CarStats.gains(CarStats.with_part(_with([]), PartCatalog.get_part("et_slick")))
	assert_string_contains(said[0], "quicker")
	assert_true(said.any(func(s): return s.contains("grip")), str(said))


func test_rebuilding_costs_less_than_new_but_never_makes_money():
	var m := CarCatalog.get_model("vortek_stinger_gt")
	for p in PartCatalog.all():
		for line in PartLine.ORDER:
			var cost := Career.renew_cost(p, line, m)
			assert_gt(cost, 0, p.id)
			if p.price > 0:
				assert_lte(cost, PartLine.price(p, line) + 5, p.id)
				# Bought as junk, rebuilt and sold again: never a profit.
				var gain := Career.sell_value(Career.make_item(p.id, 0.0, "", line)) - cost - PartLine.price(p, line) * Career.JUNK_PRICE_MIN
				assert_lte(gain, 0.0, "%s %s" % [line, p.id])
