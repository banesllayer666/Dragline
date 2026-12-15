extends GutTest
## New parts come in lines (brands) that trade price, performance and reliability.

const ENGINE := ["short_block", "cams", "heads", "intake", "fuel_system", "ignition"]


func _build() -> CarBuild:
	return CarBuild.stock(load(Session.MODEL_PATH))


## The stock build with the part in `slot` refitted in `line`.
func _with(slot: String, line: String) -> CarBuild:
	var b := _build()
	assert_eq(b.install(b.parts[slot], line), "")
	return b


func test_line_prices_round_to_5():
	var p := Part.new()
	p.price = 900
	assert_eq(PartLine.price(p, "rusk"), 585)
	assert_eq(PartLine.price(p, "standard"), 900)
	assert_eq(PartLine.price(p, "endura"), 1215)
	assert_eq(PartLine.price(p, "apex"), 1350)
	assert_eq(PartLine.price(p, "kessler"), 1980)
	p.price = 0
	assert_eq(PartLine.price(p, "kessler"), 0)


func test_unknown_line_is_standard():
	assert_false(PartLine.valid("nope"))
	assert_eq(PartLine.get_line("nope"), PartLine.get_line("standard"))
	var b := _with("tyres", "nope")
	assert_eq(b.line_of("tyres"), "standard")


func test_standard_car_is_unchanged():
	var a := _build().to_spec()
	var b := _with("tyres", "standard").to_spec()
	assert_eq(a.torque_curve, b.torque_curve)
	assert_eq(a.tyre_grip, b.tyre_grip)
	assert_eq(a.shift_time_s, b.shift_time_s)
	assert_eq(a.nos_hp, b.nos_hp)


func test_each_engine_part_moves_torque_by_half_the_figure():
	var base := _build().effects().torque_mult as float
	for slot in ENGINE:
		assert_almost_eq(_with(slot, "apex").effects().torque_mult as float, base * 1.01, 0.0001, slot)
		assert_almost_eq(_with(slot, "rusk").effects().torque_mult as float, base * 0.99, 0.0001, slot)


func test_tyres_gearbox_nos_and_chassis_lines():
	var s := _build().to_spec()
	assert_almost_eq(_with("tyres", "apex").to_spec().tyre_grip, s.tyre_grip * 1.02, 0.0001)
	assert_almost_eq(_with("gearbox", "kessler").to_spec().shift_time_s, s.shift_time_s * 0.98, 0.0001)
	assert_almost_eq(_with("nos", "apex").to_spec().nos_hp, s.nos_hp * 1.02, 0.001)
	assert_almost_eq(_with("suspension_rear", "rusk").to_spec().weight_transfer_mult, s.weight_transfer_mult * 0.99, 0.0001)


func test_reliable_line_has_standard_performance():
	var b := _build()
	for slot in b.parts.keys():
		b.install(b.parts[slot], "endura")
	var s := _build().to_spec()
	var e := b.to_spec()
	assert_eq(e.torque_curve, s.torque_curve)
	assert_eq(e.tyre_grip, s.tyre_grip)


func test_refitting_in_another_line_is_a_new_part():
	var b := _build()
	b.wear["tyres"] = 60.0
	b.install(b.parts["tyres"], "endura")
	assert_eq(float(b.wear.get("tyres", 0.0)), 0.0)
	b.wear["tyres"] = 30.0
	b.install(b.parts["tyres"], "endura")
	assert_eq(float(b.wear.get("tyres", 0.0)), 30.0, "same line: nothing changes")


func test_removing_a_part_forgets_its_line():
	var b := _with("nos", "apex")
	b.remove("nos")
	assert_eq(b.line_of("nos"), "standard")


func _log() -> DataLog:
	return DataLog.new()


func test_lines_change_wear():
	var wear := {}
	for line in PartLine.ORDER:
		var b := _with("tyres", line)
		FaultModel.after_run(b, _log(), RandomNumberGenerator.new())
		wear[line] = b.wear["tyres"]
	assert_almost_eq(wear.endura, wear.standard * 0.6, 0.001)
	assert_almost_eq(wear.kessler, wear.standard * 0.6, 0.001)
	assert_almost_eq(wear.rusk, wear.standard * 1.5, 0.001)
	assert_almost_eq(wear.apex, wear.standard * 1.25, 0.001)


func test_lines_change_fault_chance():
	var c := FaultModel.fault_chance(80.0, 1)
	assert_almost_eq(FaultModel.fault_chance(80.0, 1, "endura"), c * 0.5, 0.00001)
	assert_almost_eq(FaultModel.fault_chance(80.0, 1, "rusk"), c * 1.5, 0.00001)
