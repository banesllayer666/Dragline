extends GutTest

var spec: CarSpec


func before_each():
	spec = load("res://data/cars/vortek_stinger_gt.tres")


func test_torque_interpolates():
	assert_almost_eq(spec.torque_at(1500.0), 285.0, 0.001)
	assert_almost_eq(spec.torque_at(4000.0), 410.0, 0.001)


func test_torque_clamps_outside_curve():
	assert_almost_eq(spec.torque_at(500.0), 250.0, 0.001)
	assert_almost_eq(spec.torque_at(9000.0), 300.0, 0.001)


func test_starter_car_loads():
	assert_eq(spec.display_name, "Vortek Stinger GT")
	assert_eq(spec.gear_count(), 5)
