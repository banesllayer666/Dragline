extends GutTest

const STOCK := "res://data/cars/vortek_stinger_gt.tres"


func test_encode_decode_roundtrip():
	var msg := {"t": "hello", "name": "Ana", "key": "k", "version": NetProtocol.VERSION}
	var back: Dictionary = NetProtocol.decode(NetProtocol.encode(msg))
	assert_eq(back, msg)


func test_decode_rejects_garbage():
	for text in ["nope", "[1]", "{}", "{\"t\": 3}", ""]:
		assert_eq(NetProtocol.decode(text), {}, "should reject: %s" % text)


func test_spec_roundtrip_reproduces_run():
	var original: CarSpec = load(STOCK)
	var copy := _through_wire(original)
	assert_not_null(copy)
	var a := BotDriver.run_quarter(CarSim.new(original), BotDriver.new())
	var b := BotDriver.run_quarter(CarSim.new(copy), BotDriver.new())
	assert_almost_eq(b.et, a.et, 0.0000001, "written as text a number may lose its last bit")
	assert_eq(b.mph, a.mph)


func test_spec_roundtrip_keeps_nos_by_gear_and_boost():
	var s: CarSpec = load(STOCK).duplicate()
	s.nos_hp_by_gear = PackedFloat32Array([0.0, 100.0, 150.0])
	s.boost_psi = 12.0
	s.spool_rpm = 4000.0
	s.wheelie_bars = true
	var copy := _through_wire(s)
	assert_eq(copy.nos_hp_by_gear, s.nos_hp_by_gear)
	assert_eq(copy.boost_psi, 12.0)
	assert_eq(copy.spool_rpm, 4000.0)
	assert_true(copy.wheelie_bars)


func test_computed_build_spec_roundtrips_exactly():
	var original := AiProfile.get_profile("champ").build().to_spec()
	var copy := _through_wire(original)
	var a := BotDriver.run_quarter(CarSim.new(original), BotDriver.new(3))
	var b := BotDriver.run_quarter(CarSim.new(copy), BotDriver.new(3))
	assert_almost_eq(b.et, a.et, 0.0000001, "written as text a number may lose its last bit")


func _through_wire(s: CarSpec) -> CarSpec:
	var msg := NetProtocol.decode(NetProtocol.encode({"t": "set_car", "car": NetProtocol.spec_to_dict(s)}))
	return NetProtocol.spec_from_dict(msg.get("car"))


func test_spec_from_dict_rejects_bad():
	var good := NetProtocol.spec_to_dict(load(STOCK))
	var missing := good.duplicate(true)
	missing.erase("mass_kg")
	var str_mass := good.duplicate(true)
	str_mass.mass_kg = "heavy"
	var empty_curve := good.duplicate(true)
	empty_curve.torque_curve = []
	var desc_curve := good.duplicate(true)
	desc_curve.torque_curve = [[3000, 300], [2000, 200]]
	var no_gears := good.duplicate(true)
	no_gears.gear_ratios = []
	var zero_mass := good.duplicate(true)
	zero_mass.mass_kg = 0.0
	for bad in [missing, str_mass, empty_curve, desc_curve, no_gears, zero_mass, "x", null]:
		assert_null(NetProtocol.spec_from_dict(bad))


func test_check_result():
	var good := {"rt": 0.45, "et": 13.1, "mph": 105.0, "red_light": false, "foul_s": 0.0, "dnf": false, "reason": ""}
	assert_eq(NetProtocol.check_result(good), "")
	var fast := good.duplicate()
	fast.et = 1.0
	assert_ne(NetProtocol.check_result(fast), "")
	var quick_mph := good.duplicate()
	quick_mph.mph = 900.0
	assert_ne(NetProtocol.check_result(quick_mph), "")
	assert_eq(NetProtocol.check_result({"dnf": true, "red_light": false, "reason": "Forfeit"}), "")
	var typed := good.duplicate()
	typed.et = "13"
	assert_ne(NetProtocol.check_result(typed), "")
