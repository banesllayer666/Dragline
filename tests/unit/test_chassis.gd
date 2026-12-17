extends GutTest
## Stage 21: what the body takes, what stiffens it and what that costs, what a strip asks for, and what breaks behind the engine.

const GT := "vortek_stinger_gt"
const BIG: PackedStringArray = ["et_slick", "drag_shocks", "forged_54", "t61_turbo", "race_fuel", "twin_disc"]


func _car(parts := PackedStringArray(), id := GT) -> CarBuild:
	var m := CarCatalog.get_model(id)
	var b := CarBuild.stock(m)
	for p in parts:
		var q := PartCatalog.equivalent(PartCatalog.get_part(p), m)
		if q != null:
			b.install(q)
			if q.slot == "power_adder":
				b.tune.boost_psi = float(q.effects.boost_max_psi)
	b.apply_clamp()
	return b


func _et(b: CarBuild) -> float:
	return Tuner.pass_of(b.to_spec(false)).et


func test_no_car_twists_as_it_left_the_factory():
	for m in CarCatalog.all():
		assert_lt(Chassis.twist(CarBuild.stock(m)), 0.95, m.id)


func test_first_tyres_dont_twist_the_first_cars():
	for s in Starters.ALL:
		assert_lt(Chassis.twist(_car(["drag_radial"], s.id if s is Dictionary else str(s))), 1.04)


func test_too_much_torque_twists_and_costs_grip():
	var b := _car(BIG)
	assert_gt(Chassis.twist(b), 1.2)
	var loose := b.to_spec(false)
	var stiff := loose.duplicate(true) as CarSpec
	stiff.rigidity_nm = 1000000.0
	assert_gt(Tuner.pass_of(loose).sixty, Tuner.pass_of(stiff).sixty + 0.03, "a twisting car leaves slower")
	var car := CarSim.new(loose)
	BotDriver.run_quarter(car, BotDriver.new())
	assert_gt(car.peak_twist, 1.1)
	assert_true(car.events.any(func(e): return "twisted" in e.text), "and the data log says so")


func test_a_stiffer_chassis_pays_where_it_is_needed_and_costs_where_it_isnt():
	var strong := _car(BIG)
	var plain := _et(strong)
	strong.install(PartCatalog.get_part("roll_cage"))
	assert_lt(_et(strong), plain - 0.03, "with a big turbo the cage is quicker")
	var mild := _car()
	var before := _et(mild)
	mild.install(PartCatalog.get_part("roll_cage"))
	assert_gt(_et(mild), before + 0.03, "in a standard car it is only weight")


func test_more_grip_than_the_body_takes_doesnt_help():
	var radials := _car(["drag_radial", "drag_shocks", "forged_54", "t61_turbo", "race_fuel", "twin_disc"])
	var slicks := _car(["pro_slick", "drag_shocks", "forged_54", "t61_turbo", "race_fuel", "twin_disc"])
	var gain := _et(radials) - _et(slicks)
	for b in [radials, slicks]:
		b.install(PartCatalog.get_part("tube_chassis"))
	assert_gt(_et(radials) - _et(slicks), gain + 0.02, "the dear tyres are worth more on a body that can use them")


func test_newer_cars_take_more():
	assert_gt(Chassis.factory_nm(CarCatalog.get_model("kanzai_oni")), 1.7 * Chassis.factory_nm(CarCatalog.get_model(GT)))
	assert_lt(Chassis.factory_nm(CarCatalog.get_model("kanzai_mame")), Chassis.factory_nm(CarCatalog.get_model("brennwald_stark")))


func test_what_is_cut_out_weakens_it():
	var b := _car()
	var whole: float = b.to_spec().rigidity_nm
	b.install(PartCatalog.get_part("stripped"))
	assert_lt(b.to_spec().rigidity_nm, whole)


func test_twisting_tires_the_shell_until_it_is_welded():
	var b := _car(BIG)
	var fresh: float = b.to_spec().rigidity_nm
	for i in 30:
		Chassis.after_run(b, Chassis.twist(b))
	assert_gt(b.shell, 20.0)
	assert_lt(b.to_spec().rigidity_nm, fresh * 0.97)
	var back := CarSave.parse(JSON.parse_string(JSON.stringify(CarSave.to_dict(b, Livery.new()))))
	assert_almost_eq(back.shell, b.shell, 0.001, "it is saved with the car")
	var calm := _car()
	Chassis.after_run(calm, Chassis.twist(calm))
	assert_eq(calm.shell, 0.0)


func test_welding_it_up_costs_money_and_time():
	Session.start_career("normal", 3)
	Session.build.shell = 40.0
	var g: Node = load("res://src/garage/garage.tscn").instantiate()
	add_child_autofree(g)
	await wait_process_frames(2)
	var money := Session.career.money
	assert_string_contains(g.mend_shell(), "Welded")
	assert_eq(Session.build.shell, 0.0)
	assert_lt(Session.career.money, money)
	assert_string_contains(g.mend_shell(), "straight")


func test_a_legal_strip_asks_for_a_bar_then_a_cage():
	assert_eq(Chassis.protection_for(12.0), 0)
	assert_eq(Chassis.protection_for(11.2), Chassis.BAR)
	assert_eq(Chassis.protection_for(9.5), Chassis.CAGE)
	assert_eq(Chassis.strip_refusal(_car()), "")
	var quick := _car(BIG)
	if _et(quick) <= Chassis.BAR_ET:
		assert_string_contains(Chassis.strip_refusal(quick), "roll")
		quick.install(PartCatalog.get_part("roll_cage"))
		assert_eq(Chassis.strip_refusal(quick), "")
	assert_eq(Chassis.protection(_car([], "kanzai_oni")), Chassis.BAR, "a modern car is safe enough to 9.99")


func test_rivals_have_the_chassis_their_torque_needs():
	for p in AiProfile.all():
		assert_lt(Chassis.twist(p.build()), 1.12, p.id)


func test_grip_and_torque_wear_a_factory_gearbox():
	var b := _car(BIG)
	assert_gt(FaultModel.driveline_wear(b, "gearbox", b.to_spec(false)), 1.3)
	b.install(PartCatalog.get_part("sequential"))
	assert_eq(FaultModel.driveline_wear(b, "gearbox", b.to_spec(false)), 1.0)
	var stock := _car()
	assert_eq(FaultModel.driveline_wear(stock, "gearbox", stock.to_spec(false)), 1.0)


func test_engine_weight_sits_on_the_engine():
	var b := _car()
	var rear := b.to_spec().rear_weight_fraction
	b.install(PartCatalog.get_part("roots_blower"))
	assert_lt(b.to_spec().rear_weight_fraction, rear, "a blower on the nose takes weight off the driven wheels")


func test_a_snapshot_keeps_all_of_it():
	var s := _car(BIG).to_spec()
	var back := NetProtocol.spec_from_dict(NetProtocol.decode(NetProtocol.encode({"t": "car", "spec": NetProtocol.spec_to_dict(s)})).spec)
	for f in ["rigidity_nm", "track_c", "tyre_opt_c", "tyre_window_c"]:
		assert_eq(back.get(f), s.get(f), f)


# --- what the review found ------------------------------------------------------------------

func test_the_shift_lamp_doesnt_fool_the_inspectors():
	var b := _car(BIG)
	var honest := Chassis.strip_et(b)
	b.tune.shift_light_rpm = 3000.0
	b.apply_clamp()
	assert_almost_eq(Chassis.strip_et(b), honest, 0.12)


func test_a_tired_shell_counts_everywhere():
	var b := _car(BIG)
	var fresh := Chassis.twist(b)
	b.shell = 60.0
	assert_gt(Chassis.twist(b), fresh * 1.1)
	assert_almost_eq(float(CarStats.of(b).twist), Chassis.twist(b), 0.001)
	b.install(PartCatalog.get_part("tube_chassis"))
	assert_eq(b.shell, 0.0, "a tube chassis doesn't need the old shell")


func test_a_tired_shell_lowers_the_price():
	var b := _car()
	var straight := Career.car_value(b)
	b.shell = 80.0
	assert_lt(Career.car_value(b), straight - 500)


func test_the_sheet_counts_warm_tyres():
	var b := _car(["et_slick", "drag_shocks", "t61_turbo", "race_fuel", "twin_disc"])
	b.install(PartCatalog.get_part("roll_bar"))
	var car := CarSim.new(b.to_spec(false))
	car.tyre_c = car.spec.tyre_opt_c
	BotDriver.run_quarter(car, BotDriver.new())
	assert_lt(car.peak_twist, Chassis.twist(b) + 0.03, "no more than the sheet says, even after a burnout")


func test_no_customer_brings_a_chassis():
	Session.start_career("normal", 3)
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for i in 300:
		var w := WorkOrders.make("fit", Session.career, dice)
		assert_ne(PartCatalog.get_part(w.part).slot, "frame")


func test_old_ghosts_survive():
	var car := NetProtocol.spec_to_dict(_car().to_spec())
	for f in ["rigidity_nm", "track_c", "tyre_opt_c", "tyre_window_c"]:
		car.erase(f)
	assert_null(NetProtocol.spec_from_dict(car), "over the network it has to be complete")
	NetProtocol.fill_old(car)
	assert_not_null(NetProtocol.spec_from_dict(car))


func test_nowhere_else_to_go_in_the_finals():
	var quick := _car(["pro_slick", "four_link", "t76_turbo", "race_fuel", "alloy_58", "cnc_heads", "triple_disc", "drag_4spd"])
	assert_string_contains(Chassis.strip_refusal(quick), "street")
	assert_false("street" in Chassis.strip_refusal(quick, false))
