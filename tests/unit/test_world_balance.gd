extends GutTest
## Stage-7a intent: rosters get quicker region by region, 1/8 vs 1/4 times, and street heat bites
## when you race the same spot every night.

const STOCK := "res://data/cars/vortek_stinger_gt.tres"


func _raids(spots: Array, nights: int, seed: int) -> int:
	var c := Career.create("normal", seed)
	c.money = 1000000
	var raids := 0
	for n in nights:
		var spot: String = spots[n % spots.size()]
		if c.start_night("heads_up", spot) == Career.RAIDED:
			raids += 1
			c.raid_pay_fine()
		else:
			c.finish_night(2, 2)
	return raids


func test_report():
	for r in ["harlan", "sundown", "minato", "alpenfeld"]:
		var ets: Array[float] = []
		for p in AiProfile.for_region(r):
			ets.append(BotDriver.run_quarter(CarSim.new(p.build().to_spec()), BotDriver.new()).et)
		ets.sort()
		gut.p("%-10s quarter %.2f .. %.2f" % [r, ets[0], ets[-1]])
	var run := DragRun.new(load(STOCK), ChristmasTree.TreeType.PRO, 1)
	run.finish_m = Timeslip.EIGHTH_M
	var bot := NetBot.new()
	while run.phase != DragRun.Phase.FINISHED:
		run.step(bot.input_for(run), 1.0 / 120.0)
	gut.p("stock 1/8: %.3f @ %.1f" % [run.timeslip.et_s(), run.timeslip.mph()])
	var same := 0
	var two := 0
	for s in 20:
		same += _raids(["mill_road"], 28, s)
		two += _raids(["mill_road", "truck_stop"], 28, s)
	gut.p("raids in 28 street nights (avg over 20 seasons): same spot %.1f, two spots %.1f" % [same / 20.0, two / 20.0])
	assert_true(true)


func test_same_spot_every_night_gets_raided_more():
	var same := 0
	var two := 0
	for s in 20:
		same += _raids(["mill_road"], 28, s)
		two += _raids(["mill_road", "truck_stop"], 28, s)
	assert_gt(same, two)
	assert_gt(same / 20.0, 4.0, "racing one spot nightly is risky")
	assert_lt(two / 20.0, same / 20.0)
