extends GutTest
## Buying a car, putting new factory parts in it and selling it again: what a careful mechanic makes of it.


## The best they can do: every part is only replaced when that raises the price by more than it costs. [profit, hours]
static func flip(b: CarBuild, price: int, per_part: int) -> Array:
	var spent := price
	var hours := 0.0
	for slot in b.parts.keys():
		if b.parts[slot].price > 0:
			continue
		var before := Career.car_sell_price(b)
		var old := float(b.wear.get(slot, 0.0))
		b.wear[slot] = 0.0
		if Career.car_sell_price(b) - before > per_part:
			spent += per_part
			hours += maxf(0.5, b.parts[slot].install_hours)
		else:
			b.wear[slot] = old
	return [Career.car_sell_price(b) - spent, hours]


## Mean profit and hours over a barn find of this model (the cheapest way to get one).
static func barn(m: CarModel, per_part: int, n := 60) -> Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var sum := 0.0
	var hours := 0.0
	for i in n:
		var b := CarBuild.stock(m)
		b.km = dice.randi_range(90, 220) * 1000
		for slot in b.parts:
			b.wear[slot] = float(dice.randi_range(45, 85))
		var r := flip(b, roundi(Career.car_value(b) * 0.65), per_part)
		sum += r[0]
		hours += r[1]
	return [sum / n, hours / n]


func test_new_parts_do_not_make_money_out_of_a_car():
	for m in CarCatalog.all():
		assert_lt(barn(m, Career.stock_part_cost(m), 25)[0], 100.0, m.id)


func test_cheap_cars_keep_the_flat_price():
	assert_eq(Career.stock_part_cost(CarCatalog.get_model("vortek_stinger_gt")), 150)
	assert_gt(Career.stock_part_cost(CarCatalog.get_model("corvara_zenit")), 2000)


func test_report():
	for m in CarCatalog.all():
		var flat := barn(m, 150)
		var scaled := barn(m, Career.stock_part_cost(m))
		gut.p("%-22s $%6d  flat: %5d in %4.1f h   scaled $%4d: %5d in %4.1f h" % [m.id, m.price, flat[0], flat[1], Career.stock_part_cost(m), scaled[0], scaled[1]])
	assert_true(true)
