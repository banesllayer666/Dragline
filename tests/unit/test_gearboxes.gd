extends GutTest
## Between engine and road (0.16): automatic gearboxes, shafts and axles, light wheels, boost and ignition by gear, traction control.

const GT := "vortek_stinger_gt"
const DT := 1.0 / 120.0
const TURBO: PackedStringArray = ["drag_radial", "t61_turbo", "high_flow_fuel", "twin_disc", "frame_connectors"]
const MANUAL: PackedStringArray = ["stock_5spd", "drag_4spd", "sequential"]


func after_each():
	Session.career = null
	Session.event = null
	Session.reset_to_stock()


func _car(parts := PackedStringArray(), id := GT) -> CarBuild:
	var m := CarCatalog.get_model(id)
	var b := CarBuild.stock(m)
	for p in parts:
		var q := PartCatalog.equivalent(PartCatalog.get_part(p), m)
		assert_eq(b.install(q), "", p)
		if q.slot == "power_adder":
			b.tune.boost_psi = float(q.effects.boost_max_psi)
	b.apply_clamp()
	return b


func _best(b: CarBuild, rounds := 1) -> Dictionary:
	var r := Tuner.best(b, Timeslip.QUARTER_M, null, rounds)
	b.tune = r.tune
	return r


func _et(s: CarSpec) -> float:
	return Tuner.pass_of(s).et


## The times of somebody who leaves at the wrong revs and shifts when they remember.
func _careless(s: CarSpec) -> Array:
	var out := []
	var meant := s.launch_rpm
	for by in [-1500.0, -700.0, 0.0, 700.0]:
		s.launch_rpm = clampf(meant + by, s.idle_rpm + 300.0, s.rev_limiter_rpm)
		for late in [-400.0, 0.0, 200.0]:
			out.append(Tuner.pass_of(s, Timeslip.QUARTER_M, 1, late).et)
	s.launch_rpm = meant
	return out


func _mean(a: Array) -> float:
	var sum := 0.0
	for v in a:
		sum += v
	return sum / a.size()


# --- nothing changes by itself ----------------------------------------------------------------

func test_a_car_without_these_parts_has_none_of_it():
	var s := _car(TURBO).to_spec()
	assert_eq(s.automatic, 0.0)
	assert_eq(s.stall_rpm, 0.0)
	assert_eq(s.wheel_inertia_kg, 150.0)
	assert_eq(s.traction_control, 0.0)
	assert_true(s.boost_by_gear.is_empty() and s.torque_by_gear.is_empty())


func test_controllers_at_their_usual_settings_change_nothing():
	var plain := _car(TURBO)
	var fitted := _car(TURBO + PackedStringArray(["boost_controller"]))
	assert_eq(_et(fitted.to_spec()), _et(plain.to_spec()))
	fitted.install(PartCatalog.get_part("timing_box"))
	assert_eq(_et(fitted.to_spec()), _et(plain.to_spec()))


## Version 0.15's times to the last digit: [elapsed time, speed, 60 feet].
func test_the_same_times_as_before():
	for id in OLD:
		var r := Tuner.pass_of(CarBuild.stock(CarCatalog.get_model(id)).to_spec())
		assert_almost_eq(r.et, float(OLD[id][0]), 1e-9, id)
		assert_almost_eq(r.mph, float(OLD[id][1]), 1e-7, id)
		assert_almost_eq(r.sixty, float(OLD[id][2]), 1e-9, id)


const OLD := {"vortek_stinger_gt": [12.806287832924587, 110.95047759389085, 2.2131640485030943],
	"vortek_hauler": [13.550368416155667, 99.03366680708658, 2.063810483515549],
	"brennwald_kurz": [13.161401844587408, 111.1456974139041, 2.3428500540023327],
	"kanzai_shiro": [11.96282921581527, 119.68928083738038, 2.0575886556346648],
	"kanzai_oni": [9.660873961679341, 143.1169153472259, 1.4741149811410101],
	"nordvik_volt": [8.78393863118188, 170.03463985437656, 1.625710810772381]}


# --- automatic gearboxes ----------------------------------------------------------------------

func test_the_brake_holds_it_at_the_stall_speed():
	var b := _car(["auto_3"])
	b.tune.stall_rpm = 2400.0
	b.tune.launch_rpm = 6000.0
	b.apply_clamp()
	var s := b.to_spec()
	assert_eq(s.launch_rpm, 2400.0, "what the sheet and the sound go by")
	s.launch_rpm = 6000.0
	var car := CarSim.new(s)
	for i in 240:
		car.step(RunInput.make(1.0, true), DT)
	assert_almost_eq(car.engine_rpm, 2400.0, 1.0)


func test_the_converter_multiplies_until_the_car_has_caught_up():
	var s := _car(["auto_3"]).to_spec()
	assert_almost_eq(s.converter_gain(0.0, s.stall_rpm), 1.9, 0.001)
	assert_between(s.converter_gain(1200.0, s.converter_rpm(1200.0)), 1.1, 1.7)
	assert_eq(s.converter_gain(6000.0, s.converter_rpm(6000.0)), 1.0)
	for out in range(0, 7000, 250):
		var rpm := s.converter_rpm(out)
		assert_gt(rpm, float(out), "the engine is always ahead")
		assert_lt(out / rpm * s.converter_gain(out, rpm), 1.0, "and no power comes from nowhere")
	assert_between(6000.0 / s.converter_rpm(6000.0), 0.94, 0.985, "a few percent are lost for good")


func test_it_doesnt_bog():
	var b := _car(["auto_6"])
	_best(b)
	var car := CarSim.new(b.to_spec())
	for i in 120:
		car.step(RunInput.make(1.0, true), DT)
	var low := INF
	for i in 120:
		car.step(RunInput.make(1.0, false), DT)
		low = minf(low, car.engine_rpm)
	assert_gte(low, car.spec.stall_rpm - 30.0)


func test_it_stays_inside_the_rev_limit():
	var car := CarSim.new(_car(["auto_2"]).to_spec())
	for i in 1200:
		car.step(RunInput.make(1.0, i < 120), DT)
		assert_between(car.engine_rpm, 0.0, car.spec.rev_limiter_rpm + 2.0)
	assert_true(car.limiter_hit)


func test_the_best_stall_speed_is_neither_the_lowest_nor_the_highest():
	var b := _car(["auto_2", "et_slick", "t76_turbo", "race_fuel", "roll_cage"])
	b.tune.shift_light_rpm = b.tune.rev_limiter_rpm - 100.0
	var et := {}
	for stall in [3600.0, 4400.0, 5000.0, 6200.0]:
		b.tune.stall_rpm = stall
		b.apply_clamp()
		et[stall] = _et(b.to_spec())
	gut.p("stall: %s" % et)
	assert_lt(minf(et[4400.0], et[5000.0]), et[3600.0] - 0.02, "too low bogs")
	assert_lt(minf(et[4400.0], et[5000.0]), et[6200.0] - 0.005, "too high wastes")


func test_a_new_automatic_comes_set_to_the_engine():
	var b := _car(["auto_3"])
	assert_between(b.tune.stall_rpm, 1800.0, 2800.0)
	assert_gt(b.tune.stall_rpm, 2500.0, "the V8 pulls hardest above what this box can do")
	b.install(PartCatalog.get_part("drag_4spd"))
	assert_eq(b.tune.stall_rpm, 0.0)
	assert_eq(b.to_spec().automatic, 0.0)


func test_the_clutch_doesnt_matter_and_doesnt_wear():
	var weak := _car(TURBO + PackedStringArray(["auto_3"]))
	weak.install(PartCatalog.get_part("stock_clutch"))
	var strong := _car(TURBO + PackedStringArray(["auto_3"]))
	assert_eq(_et(weak.to_spec()), _et(strong.to_spec()))
	weak.add_fault("clutch_slip", 100.0)
	assert_eq(_et(weak.to_spec()), _et(strong.to_spec()), "a clutch that slips doesn't either")
	weak.replace_part("clutch")
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	for i in 5:
		FaultModel.after_run(weak, Tuner.pass_of(weak.to_spec(), Timeslip.QUARTER_M, 1, 0.0, true).log, dice)
	assert_eq(float(weak.wear.get("clutch", 0.0)), 0.0)
	assert_gt(float(weak.wear.gearbox), 0.0)
	assert_string_contains(CarStats.gains(CarStats.with_part(weak, PartCatalog.get_part("triple_disc")))[0], "no clutch")


func test_steadier_for_a_careless_driver_but_a_race_gearbox_wins():
	for id in [GT, "kanzai_shiro"]:
		var own := _car(["stock_5spd"], id)
		var race := _car(["drag_4spd"], id)
		var auto := _car(["auto_3"], id)
		var best := {}
		for b in [own, race, auto]:
			best[b] = _best(b).et
		var bad := _careless(auto.to_spec())
		for b in [own, race]:
			var theirs := _careless(b.to_spec())
			assert_lt(bad.max() - bad.min(), (theirs.max() - theirs.min()) * 0.7, "%s: every run much the same" % id)
		assert_lt(best[race], best[auto] - 0.15, "%s: a good driver is quicker by hand" % id)
		gut.p("%s: automatic %.3f to %.3f, best %.3f; race box best %.3f" % [id, bad.min(), bad.max(), best[auto], best[race]])


func test_rivals_can_drive_one():
	var b := _car(["auto_3"])
	_best(b)
	var p: AiProfile = AiProfile.all()[0].duplicate()
	p.shift_error_rpm = 100.0
	p.nos_from_gear = 1
	p.reaction_mean_s = 0.05
	p.reaction_spread_s = 0.0
	assert_almost_eq(AiDriver.typical_et(p, b.to_spec()), _et(b.to_spec()), 0.25)


func test_what_goes_through_it_is_counted():
	var b := _car(["auto_3", "pro_slick", "ladder_bar"])
	var s := b.to_spec(false)
	var car := CarSim.new(s)
	car.tyre_c = s.tyre_opt_c
	BotDriver.run_quarter(car, BotDriver.new(1))
	assert_almost_eq(car.peak_twist, Chassis.twist(b), 0.05, "the sheet says what the launch does")


func test_the_tune_page_doesnt_ask_for_launch_revs():
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	Session.build.install(PartCatalog.get_part("auto_3"))
	g._refresh_tune()
	assert_false(g._spins["launch_rpm"].get_parent().visible)
	Session.build.install(PartCatalog.get_part("stock_5spd"))
	g._refresh_tune()
	assert_true(g._spins["launch_rpm"].get_parent().visible)


# --- shafts, wheels -----------------------------------------------------------------------------

func test_shafts_save_the_gearbox():
	var b := _car(["t61_turbo", "high_flow_fuel", "twin_disc", "et_slick"])
	var before := FaultModel.driveline_wear(b, "gearbox", b.to_spec(false))
	assert_gt(before, 1.3)
	var said := CarStats.gains(CarStats.with_part(b, PartCatalog.get_part("race_axles")))
	assert_true(said.any(func(l): return "wear" in l and "slower" in l), str(said))
	b.install(PartCatalog.get_part("race_axles"))
	for slot in ["gearbox", "differential"]:
		assert_lt(FaultModel.driveline_wear(b, slot, b.to_spec(false)), before * 0.7, slot)
	var calm := _car()
	assert_almost_eq(FaultModel.driveline_wear(calm, "gearbox", calm.to_spec(false)), 1.0, 0.001, "nothing to save in a standard car")


func test_light_turning_parts_help_all_the_way():
	var tuned := _car()
	_best(tuned)
	var s := tuned.to_spec()
	var light := s.duplicate(true) as CarSpec
	light.wheel_inertia_kg -= 26.0
	var a := Tuner.pass_of(s)
	var b := Tuner.pass_of(light)
	assert_between(a.et - b.et, 0.02, 0.15)
	assert_gt((a.et - a.eighth) - (b.et - b.eighth), 0.002, "in the second half too")


func test_heavy_steel_costs_a_little():
	var b := _car()
	var before := _et(b.to_spec())
	b.install(PartCatalog.get_part("steel_shaft"))
	assert_gt(_et(b.to_spec()), before)


# --- by gear, traction control -------------------------------------------------------------------

func test_boost_by_gear_calms_first_gear():
	var b := _car(TURBO + PackedStringArray(["boost_controller"]))
	b.tune.boost_by_gear = PackedFloat32Array([0.5])
	b.apply_clamp()
	assert_eq(b.tune.boost_by_gear.size(), 5)
	var s := b.to_spec()
	assert_lt(s.engine_torque_in(5000.0, 1), s.engine_torque_at(5000.0) * 0.85)
	assert_eq(s.engine_torque_in(5000.0, 3), s.engine_torque_at(5000.0))
	assert_lt(Chassis.load_nm(s), Chassis.load_nm(_car(TURBO).to_spec()) + 0.1)
	b.remove("electronics")
	assert_true(b.tune.boost_by_gear.is_empty())


func test_a_degree_costs_about_a_percent():
	var b := _car(["timing_box"])
	b.tune.timing_by_gear = PackedFloat32Array([10.0])
	b.apply_clamp()
	var s := b.to_spec()
	assert_almost_eq(s.engine_torque_in(4000.0, 1) / s.engine_torque_at(4000.0), 0.88, 0.001)
	assert_eq(s.engine_torque_in(4000.0, 2), s.engine_torque_at(4000.0))


func test_by_gear_helps_a_car_that_spins_and_no_other():
	# All of a big turbo's boost, on fuel that takes it: more than first gear can use. (On pump petrol it doesn't get that far.)
	var wild := PackedStringArray(["drag_radial", "t76_turbo", "methanol_fuel", "triple_disc", "roll_cage", "wheelie_bars"])
	var strong := PackedStringArray(["alloy_58", "cnc_heads", "roller_cam", "tunnel_ram", "prog_ignition", "ceramic_clutch", "high_flow_fuel"])
	var gain := {}
	for car in [["wild GT", wild, GT, "boost_controller"], ["wild truck", wild, "vortek_hauler", "boost_controller"], ["strong without a turbo", strong, GT, "timing_box"],
			["as it came", PackedStringArray(), GT, "timing_box"]]:
		var ets := []
		for extra in [PackedStringArray(), PackedStringArray([car[3]])]:
			var b := _car(car[1] + extra, car[2])
			b.tune.fuel = Fuel.RACE if car[1] == wild else Fuel.PUMP
			ets.append(_best(b).et)
		gain[car[0]] = ets[0] - ets[1]
	gut.p("by gear: %s" % gain)
	assert_gt(gain["wild GT"], 0.03)
	assert_gt(gain["wild truck"], 0.15)
	assert_gt(gain["strong without a turbo"], 0.1)
	assert_between(gain["as it came"], -0.001, 0.05, "next to nothing in a car that can use all it has")


func test_traction_control_saves_a_bad_launch_and_costs_a_good_one():
	for car in [[GT, []], ["vortek_hauler", []], ["kanzai_oni", []], [GT, TURBO], ["kanzai_shiro", TURBO], ["vortek_hauler", TURBO]]:
		var b := _car(PackedStringArray(car[1]), car[0])
		_best(b)
		var s := b.to_spec()
		var tc := s.duplicate(true) as CarSpec
		tc.traction_control = 1.0
		var good := _et(s)
		var helped := _et(tc)
		assert_between(helped - good, 0.0, 0.1, "%s: a perfect launch is a little slower with it" % car[0])
		var street := []  # the same launch where the track isn't prepared: far too much
		for x in [s, tc]:
			x.tyre_grip *= Conditions.STREET_GRIP
			street.append(_et(x))
		gut.p("%s %d parts: good %.3f, with help %.3f; too much for the street %.3f, with help %.3f" % [car[0], car[1].size(), good, helped, street[0], street[1]])
		if s.drive == 2.0 or not car[1].is_empty() or car[0] != GT:  # the GT as it came hardly spins there
			assert_lt(street[1], street[0] - 0.1, "%s: where the tyres can't hold it, it helps" % car[0])


func test_traction_control_calms_a_launch_with_too_many_revs():
	var b := _car()
	_best(b)
	var s := b.to_spec()
	s.launch_rpm += 1000.0
	var plain := _et(s)
	s.traction_control = 1.0
	assert_lt(_et(s), plain - 0.05)


func test_it_is_on_once_fitted():
	var b := _car(["traction_box"])
	assert_eq(b.to_spec().traction_control, 1.0)
	b.tune.traction_control = 0.3
	b.apply_clamp()
	assert_almost_eq(b.to_spec().traction_control, 0.3, 0.001)
	b.remove("electronics")
	assert_eq(b.to_spec().traction_control, 0.0)


func test_legal_strips_send_it_home_and_the_street_doesnt():
	var b := _car(["traction_box"])
	assert_string_contains(Under.strip_refusal(b), "traction control")
	assert_string_contains(Under.strip_refusal(b), "street")
	assert_false("street" in Under.strip_refusal(b, false))
	b.remove("electronics")
	assert_eq(Under.strip_refusal(b), "")


# --- words and wires ----------------------------------------------------------------------------

func test_the_parts_say_what_they_do():
	for say in [["auto_3", "no clutch"], ["auto_3", "1800 to 2800"], ["auto_3", "more lost"], ["race_axles", "take 80% more"], ["carbon_wheels", "26 kg less to spin up"],
			["race_ecu", "for each gear"], ["traction_box", "not allowed on legal strips"], ["drag_4spd", "less lost"]]:
		assert_string_contains(PartText.effects(PartCatalog.get_part(say[0])), say[1], say[0])


func test_a_snapshot_runs_the_same():
	var b := _car(TURBO + PackedStringArray(["auto_6", "traction_box", "carbon_wheels"]))
	b.tune.timing_by_gear = PackedFloat32Array([6.0, 2.0])
	b.apply_clamp()
	var s := b.to_spec()
	var back := NetProtocol.spec_from_dict(NetProtocol.decode(NetProtocol.encode({"t": "car", "spec": NetProtocol.spec_to_dict(s)})).spec)
	for f in ["automatic", "stall_rpm", "converter_mult", "wheel_inertia_kg", "traction_control", "torque_by_gear"]:
		assert_eq(back.get(f), s.get(f), f)
	assert_almost_eq(_et(back), _et(s), 1e-6)


func test_saved_with_the_car():
	var b := _car(["auto_3"])
	b.tune.stall_rpm = 2100.0
	var back := CarSave.parse(JSON.parse_string(JSON.stringify(CarSave.to_dict(b, Livery.new()))))
	assert_eq(back.tune.stall_rpm, 2100.0)


func test_the_pit_says_why_it_cant_change_the_launch():
	Session.save_path = "user://test_gearboxes.json"
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.build.install(PartCatalog.get_part("auto_3"))
	Session.event = RaceEvent.best_of_3(RaceEvent.human_entrant("You", Session.build), RaceEvent.ai_entrant(AiProfile.get_profile("rookie")), 4)
	var scene: Node = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.scene_changer = func(_p): pass
	Session.event.report([0, 1])
	scene._results_shown = true
	assert_string_contains(scene.pit_set("launch_rpm", 4000.0), "converter")
	assert_string_contains("\n".join(scene.pit_lines()), "Launch %d rpm" % roundi(Session.build.tune.stall_rpm))
	Session.save_path = Session.DEFAULT_SAVE
