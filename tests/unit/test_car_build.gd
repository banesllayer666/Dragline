extends GutTest

const MODEL_PATH := "res://data/cars/models/vortek_stinger_gt.tres"
const BASE_SPEC_PATH := "res://data/cars/vortek_stinger_gt.tres"

var build: CarBuild


func before_each():
	build = CarBuild.stock(load(MODEL_PATH))


## Asserts every script variable of two CarSpecs is equal.
func assert_specs_equal(a: CarSpec, b: CarSpec) -> void:
	for p in a.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name not in ["clutch_nm", "nos_capacity_s", "tyre_opt_c", "tyre_window_c", "rigidity_nm"]:  # these come with parts, or from the model
			var va = a.get(p.name)
			var vb = b.get(p.name)
			if typeof(va) == TYPE_FLOAT:
				assert_almost_eq(va, vb, 1e-4, p.name)
			else:
				assert_eq(va, vb, p.name)


func test_stock_build_reproduces_base_spec():
	var s := build.to_spec()
	assert_specs_equal(s, load(BASE_SPEC_PATH))
	assert_eq(s.rigidity_nm, roundf(Chassis.factory_nm(build.model)))
	for k in ["tyre_opt_c", "tyre_window_c"]:
		assert_eq(s.get(k), build.parts.tyres.effects[k], k)


func test_to_spec_does_not_touch_the_model():
	build.install(PartCatalog.get_part("t61_turbo"))
	build.to_spec()
	assert_eq(build.model.base_spec.mass_kg, 1400.0)


func test_catalog_loads_and_effect_keys_valid():
	var all := PartCatalog.all()
	assert_gt(all.size(), 0)
	var ids := {}
	for p in all:
		assert_true(p.invalid_effect_keys().is_empty(), "%s has unknown effects %s" % [p.id, p.invalid_effect_keys()])
		assert_true(Part.SLOTS.has(p.slot), "%s slot %s" % [p.id, p.slot])
		assert_false(ids.has(p.id), "duplicate id %s" % p.id)
		ids[p.id] = true


func test_install_and_remove_turbo():
	assert_eq(build.install(PartCatalog.get_part("t61_turbo")), "")
	assert_eq(build.parts["power_adder"].id, "t61_turbo")
	assert_eq(build.to_spec().mass_kg, 1420.0)
	assert_eq(build.remove("power_adder"), "")
	assert_false(build.parts.has("power_adder"))
	assert_eq(build.to_spec().mass_kg, 1400.0)


func test_install_refuses_incompatible():
	var p := PartCatalog.get_part("kanzai_i6_manifold")
	assert_not_null(p)
	assert_eq(build.install(p), "Made for the Kanzai engine - the Vortek Stinger GT has a Vortek engine")
	assert_eq(build.parts["intake"].id, "stock_intake")


func test_cannot_remove_required_slot():
	assert_eq(build.remove("gearbox"), "gearbox can't be left empty")
	assert_true(build.parts.has("gearbox"))


func test_for_slot_filters_family_and_sorts_by_price():
	var intakes := PartCatalog.for_slot("intake", "vortek_v8")
	for p in intakes:
		assert_ne(p.id, "kanzai_i6_manifold")
	for i in range(1, intakes.size()):
		assert_lte(intakes[i - 1].price, intakes[i].price)


func test_unknown_part_is_null():
	assert_null(PartCatalog.get_part("no_such_part"))
