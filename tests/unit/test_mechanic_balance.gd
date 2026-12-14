extends GutTest
## Stage-7b intent: AI dial-ins are honest (they rarely break out by much), and a hired driver
## can pay for themselves.


func _dial_stats() -> Dictionary:
	var errs: Array[float] = []
	var breakouts := 0
	var n := 0
	for p in AiProfile.for_region("harlan"):
		var spec := p.build().to_spec()
		var dial := AiDriver.typical_et(p, spec) + RaceRules.DIAL_MARGIN
		for s in 10:
			var race := AiDriver.simulate([spec] as Array[CarSpec], [p] as Array[AiProfile], 100 + s, ChristmasTree.TreeType.PRO)
			var et := race.lanes[0].timeslip.et_s()
			errs.append(et - dial)
			n += 1
			if et < dial:
				breakouts += 1
	var mean_abs := 0.0
	for e in errs:
		mean_abs += absf(e)
	return {"mean_abs": mean_abs / errs.size(), "breakout_rate": float(breakouts) / n}


func test_report():
	var s := _dial_stats()
	gut.p("AI dial-ins: mean |ET - dial| %.3f s, breakouts %.0f%%" % [s.mean_abs, s.breakout_rate * 100.0])
	for id in ["rookie", "sharp", "hothead"]:
		var p := AiProfile.get_profile(id)
		gut.p("%-12s salary %s/week; bracket win after share %s" % [p.display_name, Career.fmt_money(p.salary),
			Career.fmt_money(roundi(1500 * (1.0 - Career.DRIVER_SHARE)))])
	assert_true(true)


func test_ai_dials_are_honest():
	var s := _dial_stats()
	assert_lt(s.mean_abs, 0.15)
	assert_lt(s.breakout_rate, 0.35)


func test_one_bracket_win_pays_a_hired_drivers_month_or_more():
	for p in AiProfile.for_region("harlan"):
		if p.hireable:
			assert_gt(1500 * (1.0 - Career.DRIVER_SHARE), p.salary * 3.0, p.id)
