extends GutTest

const TESTS := ["inspect", "compression", "multimeter", "scan"]
const CATEGORIES := ["mechanical", "electrical", "tyres"]


func test_twelve_faults_load():
	var ids := []
	for f in FaultCatalog.all():
		ids.append(f.id)
	assert_eq(ids.size(), 12)
	for id in ["head_gasket", "valve_float", "driveshaft_crack", "clutch_slip", "worn_bearings", "ignition_coil",
			"sensor_fault", "nos_solenoid", "fuel_pump_relay", "flat_spot", "heat_damage", "boost_leak"]:
		assert_has(ids, id)


func test_fields_valid():
	for f in FaultCatalog.all():
		assert_has(Part.SLOTS, f.slot, f.id)
		assert_has(TESTS, f.test, f.id)
		assert_has(CATEGORIES, f.category, f.id)
		assert_ne(f.display_name, "", f.id)
		assert_ne(f.clue, "", f.id)
		assert_false(f.effects.is_empty(), f.id)
		for k in f.effects:
			assert_has(Fault.EFFECT_KEYS, k, f.id)


func test_for_slot():
	var tyres := FaultCatalog.for_slot("tyres").map(func(f): return f.id)
	tyres.sort()
	assert_eq(tyres, ["flat_spot", "heat_damage"])
	assert_eq(FaultCatalog.for_slot("intake").size(), 0)
	assert_eq(FaultCatalog.get_fault("head_gasket").effects.power_mult, 0.88)
	assert_null(FaultCatalog.get_fault("nope"))
