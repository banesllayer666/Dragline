extends GutTest

const MODEL := "res://data/cars/models/vortek_stinger_gt.tres"
const SAVE := "user://test_fault_model.json"


func _stock() -> CarBuild:
	return CarBuild.stock(load(MODEL))


func _rng(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r


func test_tests_use_their_own_user_folder():
	assert_true(OS.get_user_data_dir().get_file().begins_with("redline_garage_tests"), OS.get_user_data_dir())


func test_wear_added_by_slot_and_quality():
	var b := _stock()
	FaultModel.after_run(b, DataLog.new(), _rng(1))
	assert_almost_eq(b.wear.tyres, FaultModel.SLOT_WEAR.tyres * 1.5, 1e-6, "street radials are quality 1")
	assert_almost_eq(b.wear.clutch, FaultModel.SLOT_WEAR.clutch * 1.5, 1e-6)
	var b2 := _stock()
	b2.install(PartCatalog.get_part("drag_radial"))
	FaultModel.after_run(b2, DataLog.new(), _rng(1))
	assert_almost_eq(b2.wear.tyres, FaultModel.SLOT_WEAR.tyres, 1e-6, "quality 2")


func test_stress_grows_with_nos_and_spin():
	var b := _stock()
	var spec := b.to_spec(false)
	var stock_hp := CarBuild.peak_hp(spec)
	var log := DataLog.new()
	assert_almost_eq(FaultModel.stress(log, spec, stock_hp), 1.0, 1e-6)
	for i in 40:
		log.nos.append(true)
		log.wheelspin.append(i < 20)
		log.rpm.append(3000.0)
	assert_almost_eq(FaultModel.stress(log, spec, stock_hp), 1.0 + 0.5 + 0.5, 1e-6)


func test_wear_capped_at_100():
	var b := _stock()
	b.wear.tyres = 99.0
	FaultModel.after_run(b, DataLog.new(), _rng(1))
	assert_eq(b.wear.tyres, 100.0)


func test_fault_chance_follows_wear():
	assert_eq(FaultModel.fault_chance(0.0, 2), 0.0)
	assert_almost_eq(FaultModel.fault_chance(0.0, 1), 0.002, 1e-9)
	assert_almost_eq(FaultModel.fault_chance(90.0, 2), 0.81 * 0.25, 1e-9)
	assert_almost_eq(FaultModel.fault_chance(90.0, 3), 0.81 * 0.25 * 0.7, 1e-9)


func test_worn_car_gets_faults():
	var b := _stock()
	for slot in b.parts:
		b.wear[slot] = 90.0
	var rng := _rng(3)
	for i in 20:
		FaultModel.after_run(b, DataLog.new(), rng)
	assert_gt(b.faults.size(), 0)
	for f in b.faults:
		assert_false(f.diagnosed, "faults start hidden")
		assert_between(f.at_m, 40.0, 380.0)


func test_one_fault_per_run_max():
	var b := _stock()
	for slot in b.parts:
		b.wear[slot] = 100.0
	var id := FaultModel.after_run(b, DataLog.new(), _rng(5))
	assert_ne(id, "")
	assert_eq(b.faults.size(), 1)
	assert_eq(b.faults[0].id, id)


func test_deterministic_for_seed():
	var a := _stock()
	var b := _stock()
	for build in [a, b]:
		for slot in build.parts:
			build.wear[slot] = 70.0
	var ra := _rng(11)
	var rb := _rng(11)
	for i in 10:
		FaultModel.after_run(a, DataLog.new(), ra)
		FaultModel.after_run(b, DataLog.new(), rb)
	assert_eq(a.wear, b.wear)
	assert_eq(a.faults, b.faults)


func test_session_after_run_skips_runs_that_never_left():
	Session.save_path = SAVE
	Session.reset_to_stock()
	var run := DragRun.new(Session.build.to_spec(), ChristmasTree.TreeType.PRO, 1)
	run.disqualify("Didn't stage")
	Session.after_run(run, 1)
	assert_true(Session.build.wear.is_empty())
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)
