extends GutTest

const MODEL := "res://data/cars/models/vortek_stinger_gt.tres"
const BASE := "res://data/cars/vortek_stinger_gt.tres"
const SAVE := "user://test_build_faults.json"


func _stock() -> CarBuild:
	return CarBuild.stock(load(MODEL))


func after_each():
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	Session.workshop_money = 0
	Session.workshop_hours = 0.0
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func test_fresh_build_spec_unchanged():
	var s := _stock().to_spec()
	var mine := NetProtocol.spec_to_dict(s)
	var base := NetProtocol.spec_to_dict(load(BASE))
	assert_eq(mine.rigidity_nm, roundf(Chassis.factory_nm(load(MODEL))), "the body takes what it took at the factory")
	for k in ["clutch_nm", "nos_capacity_s", "tyre_opt_c", "tyre_window_c", "rigidity_nm"]:  # clutch, bottle and tyres are parts; the body is the model's
		mine.erase(k)
		base.erase(k)
	assert_eq(mine, base)
	assert_eq(s.misfire_rpm, 0.0)
	assert_eq(s.cutout_at_m, -1.0)
	assert_eq(s.break_at_m, -1.0)
	assert_false(s.nos_disabled)


func test_power_fault_lowers_torque():
	var b := _stock()
	var before := b.to_spec().torque_at(4000.0)
	b.add_fault("head_gasket", 200.0)
	assert_almost_eq(b.to_spec().torque_at(4000.0), before * 0.88, 0.01)
	assert_true(b.has_fault("head_gasket"))


func test_grip_and_boost_faults():
	var b := _stock()
	b.install(PartCatalog.get_part("t61_turbo"))
	b.tune.boost_psi = 10.0
	var clean := b.to_spec()
	b.add_fault("boost_leak", 100.0)
	b.add_fault("flat_spot", 100.0)
	var s := b.to_spec()
	assert_almost_eq(s.boost_psi, clean.boost_psi * 0.6, 1e-4)
	assert_almost_eq(s.tyre_grip, clean.tyre_grip * 0.94, 1e-4)


func test_misfire_and_cutout_fields():
	var b := _stock()
	b.add_fault("ignition_coil", 0.0)
	b.add_fault("fuel_pump_relay", 210.0)
	b.add_fault("driveshaft_crack", 120.0)
	b.add_fault("nos_solenoid", 0.0)
	var s := b.to_spec()
	assert_almost_eq(s.misfire_rpm, s.rev_limiter_rpm * 0.7, 0.5)
	assert_eq(s.cutout_at_m, 210.0)
	assert_eq(s.break_at_m, 120.0)
	assert_eq(s.break_reason, "driveshaft")
	assert_true(s.nos_disabled)


func test_fault_on_missing_part_ignored():
	var b := _stock()
	b.remove("nos")
	b.add_fault("nos_solenoid", 0.0)
	assert_false(b.to_spec().nos_disabled)


func test_with_faults_false_ignores():
	var b := _stock()
	b.add_fault("head_gasket", 200.0)
	assert_eq(NetProtocol.spec_to_dict(b.to_spec(false)), NetProtocol.spec_to_dict(_stock().to_spec()))


func test_replace_part_clears_and_install_resets():
	var b := _stock()
	b.wear["tyres"] = 80.0
	b.add_fault("flat_spot", 0.0)
	b.add_fault("head_gasket", 0.0)
	b.replace_part("tyres")
	assert_eq(b.wear.get("tyres", 0.0), 0.0)
	assert_false(b.has_fault("flat_spot"))
	assert_true(b.has_fault("head_gasket"))
	b.wear["heads"] = 50.0
	b.install(PartCatalog.get_part("ported_heads"))
	assert_eq(b.wear.get("heads", 0.0), 0.0)
	assert_false(b.has_fault("head_gasket"), "new heads, no leaking gasket")


func test_save_v2_roundtrip():
	Session.save_path = SAVE
	Session.reset_to_stock()
	Session.build.wear["clutch"] = 42.5
	Session.build.add_fault("clutch_slip", 150.0)
	Session.build.faults[0].diagnosed = true
	Session.workshop_money = 120
	Session.workshop_hours = 2.5
	assert_eq(Session.save_build(), OK)
	Session.reset_to_stock()
	Session.workshop_money = 0
	Session.workshop_hours = 0.0
	assert_true(Session.load_build())
	assert_eq(Session.build.wear.clutch, 42.5)
	assert_eq(Session.build.faults.size(), 1)
	assert_eq(Session.build.faults[0].id, "clutch_slip")
	assert_true(Session.build.faults[0].diagnosed)
	assert_eq(Session.build.faults[0].at_m, 150.0)
	assert_eq(Session.workshop_money, 120)
	assert_eq(Session.workshop_hours, 2.5)


func test_v1_save_loads():
	var d := Session.build_to_dict()
	d.version = 1
	d.erase("wear")
	d.erase("faults")
	d.erase("workshop")
	assert_true(Session.build_from_dict(JSON.parse_string(JSON.stringify(d))))
	assert_true(Session.build.wear.is_empty())
	assert_true(Session.build.faults.is_empty())


func test_bad_fault_and_wear_values_sanitised():
	var d := Session.build_to_dict()
	d.wear = {"tyres": 250.0, "clutch": -5, "nonsense": 10, "heads": "x"}
	d.faults = [{"id": "no_such_fault"}, {"id": "flat_spot", "diagnosed": "yes", "at_m": 9999}, 7]
	assert_true(Session.build_from_dict(JSON.parse_string(JSON.stringify(d))))
	assert_eq(Session.build.wear.tyres, 100.0)
	assert_eq(Session.build.wear.clutch, 0.0)
	assert_false(Session.build.wear.has("nonsense"))
	assert_false(Session.build.wear.has("heads"))
	assert_eq(Session.build.faults.size(), 1)
	assert_false(Session.build.faults[0].diagnosed)
	assert_eq(Session.build.faults[0].at_m, Timeslip.QUARTER_M)
