extends GutTest

const PATH := "user://test_build_session.json"


func before_each():
	Session.reset_to_stock()


func after_each():
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	Session.reset_to_stock()


func _write(text: String) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _stock_dict() -> Dictionary:
	Session.reset_to_stock()
	return Session.build_to_dict()


func test_stock_on_start():
	assert_not_null(Session.build)
	assert_eq(Session.build.parts["intake"].id, "stock_intake")


func test_round_trip():
	Session.build.install(PartCatalog.get_part("t61_turbo"))
	Session.build.install(PartCatalog.get_part("drag_radial"))
	Session.build.tune.boost_psi = 10.0
	Session.build.tune.gear_ratios = PackedFloat32Array([3.1, 2.0, 1.4, 1.0, 0.7])
	Session.build.apply_clamp()
	var before := Session.build_to_dict()
	var torque := Session.build.to_spec().engine_torque_at(6000.0)
	assert_eq(Session.save_build(PATH), OK)
	Session.reset_to_stock()
	assert_true(Session.load_build(PATH))
	assert_eq(Session.build_to_dict(), before)
	assert_almost_eq(Session.build.to_spec().engine_torque_at(6000.0), torque, 1e-3)


func test_load_rejects_bad_files():
	assert_false(Session.load_build("user://does_not_exist.json"))
	assert_eq(Session.build.parts["intake"].id, "stock_intake")

	var cases := ["garbage{", "[]", JSON.stringify({"version": 99})]
	var unknown := _stock_dict()
	unknown.parts.intake = "no_such_part"
	cases.append(JSON.stringify(unknown))
	var wrong_slot := _stock_dict()
	wrong_slot.parts.intake = "t61_turbo"
	cases.append(JSON.stringify(wrong_slot))
	var missing_slot := _stock_dict()
	missing_slot.parts.erase("gearbox")
	cases.append(JSON.stringify(missing_slot))
	var bad_model := _stock_dict()
	bad_model.model = "nope"
	cases.append(JSON.stringify(bad_model))
	for text in cases:
		Session.build.install(PartCatalog.get_part("long_runner"))
		_write(text)
		assert_false(Session.load_build(PATH), "rejected: %s" % text.left(60))
		assert_eq(Session.build.parts["intake"].id, "stock_intake", "stock after: %s" % text.left(60))


func test_loaded_tune_is_clamped():
	var d := _stock_dict()
	d.parts.power_adder = "t61_turbo"
	d.tune.boost_psi = 50.0
	_write(JSON.stringify(d))
	assert_true(Session.load_build(PATH))
	assert_eq(Session.build.tune.boost_psi, 12.0)


func test_save_path_default_is_used():
	var old: String = Session.save_path
	Session.save_path = PATH
	Session.build.install(PartCatalog.get_part("long_runner"))
	assert_eq(Session.save_build(), OK)
	Session.reset_to_stock()
	assert_true(Session.load_build())
	assert_eq(Session.build.parts["intake"].id, "long_runner")
	Session.save_path = old


## A part from another engine family (saves from before families existed) becomes the car's own nearest one.
func test_load_converts_another_familys_part():
	var d := _stock_dict()
	d.parts.intake = "kanzai_i6_manifold"
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	assert_true(Session.load_build(PATH))
	assert_true(Session.build.parts.intake.fits_car(Session.build.model))
	assert_gt(Session.build.parts.intake.price, 0)
