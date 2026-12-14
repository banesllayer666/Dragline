extends GutTest

const REGIONS := ["harlan", "sundown", "minato", "alpenfeld"]


func _median_et(region: String) -> float:
	var ets: Array[float] = []
	for p in AiProfile.for_region(region):
		ets.append(BotDriver.run_quarter(CarSim.new(p.build().to_spec()), BotDriver.new()).et)
	ets.sort()
	return (ets[3] + ets[4]) / 2.0


func test_all_is_unchanged():
	assert_eq(AiProfile.all().size(), 8)
	assert_eq(AiProfile.for_region("harlan").size(), 8)
	for p in AiProfile.all():
		assert_eq(p.region, "")


func test_each_region_has_eight_unique_drivers():
	var ids := {}
	var names := {}
	for r in REGIONS:
		var list := AiProfile.for_region(r)
		assert_eq(list.size(), 8, r)
		for p in list:
			assert_false(ids.has(p.id), p.id)
			assert_false(names.has(p.display_name), p.display_name)
			ids[p.id] = true
			names[p.display_name] = true
			if r != "harlan":
				assert_eq(p.region, r)
				assert_ne(p.personality, "")
	assert_eq(AiProfile.find("viktor_hale").display_name, "Viktor Hale")
	assert_null(AiProfile.find("nobody"))


func test_regions_get_quicker():
	var medians: Array[float] = []
	for r in REGIONS:
		medians.append(_median_et(r))
	gut.p("median bot ET by region: %s" % str(medians))
	for i in range(1, medians.size()):
		assert_lt(medians[i], medians[i - 1], "%s quicker than %s" % [REGIONS[i], REGIONS[i - 1]])


func test_finals_field():
	var field := AiProfile.finals_field()
	assert_eq(field.size(), 7)
	var ids := field.map(func(p): return p.id)
	for r in REGIONS:
		assert_has(ids, AiProfile.for_region(r)[-1].id, r)

func test_get_profile_finds_regional_drivers():
	assert_eq(AiProfile.get_profile("mei_tanabe").region, "minato")
	assert_eq(AiProfile.get_profile("rookie").display_name, "Rusty Dekker")
