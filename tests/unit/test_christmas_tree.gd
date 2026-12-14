extends GutTest


func test_pro_tree():
	var tree := ChristmasTree.new(ChristmasTree.TreeType.PRO, 2.0)
	assert_almost_eq(tree.green_time_s(), 2.4, 1e-6)
	assert_almost_eq(tree.reference_time_s(), 2.0, 1e-6)
	assert_eq(tree.lit_lights(1.9), [])
	assert_eq(tree.lit_lights(2.1), ["amber1", "amber2", "amber3"])
	assert_eq(tree.lit_lights(2.5), ["green"])


func test_full_tree():
	var tree := ChristmasTree.new(ChristmasTree.TreeType.FULL, 0.0)
	assert_eq(tree.lit_lights(0.2), ["amber1"])
	assert_eq(tree.lit_lights(0.7), ["amber2"])
	assert_eq(tree.lit_lights(1.2), ["amber3"])
	assert_eq(tree.lit_lights(1.6), ["green"])
	assert_almost_eq(tree.green_time_s(), 1.5, 1e-6)
	assert_almost_eq(tree.reference_time_s(), 1.0, 1e-6)


func test_green_exactly_at_green_time():
	var tree := ChristmasTree.new(ChristmasTree.TreeType.PRO, 1.0)
	assert_eq(tree.lit_lights(tree.green_time_s()), ["green"])
