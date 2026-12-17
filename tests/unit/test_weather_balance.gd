extends GutTest
## Stage-5 design intent, measured with the scripted bot: what weather, burnouts and faults cost.

const MODEL := "res://data/cars/models/vortek_stinger_gt.tres"
const TURBO_STREET := ["street_cam", "ported_heads", "long_runner", "perf_ignition", "drag_radial",
	"t61_turbo", "high_flow_fuel", "drag_shocks"]


func _build(ids: Array) -> CarBuild:
	var b := CarBuild.stock(load(MODEL))
	for id in ids:
		var p := PartCatalog.get_part(id)
		b.install(p)
		if p.slot == "power_adder":
			b.tune.boost_psi = float(p.effects.boost_max_psi)
	b.apply_clamp()
	return b


func _night(air: float, hum: float, alt: float, track: float) -> Conditions:
	var c := Conditions.standard()
	c.air_c = air
	c.humidity_pct = hum
	c.altitude_m = alt
	c.track_c = track
	return c


func _et(spec: CarSpec, heat := 0.0) -> Dictionary:
	var car := CarSim.new(spec)
	if heat > 0.0:
		car.tyre_c = spec.tyre_opt_c
	return BotDriver.run_quarter(car, BotDriver.new())


func _nights() -> Dictionary:
	var wet := Conditions.standard().street()
	wet.wet = true
	return {"standard": Conditions.standard(), "hot humid": _night(35, 85, 0, 45),
		"high (1500 m)": _night(25, 40, 1500, 38), "cold track": _night(8, 60, 0, 12),
		"cold dense": _night(5, 30, 0, 32), "street": Conditions.standard().street(), "wet street": wet}


func test_report():
	var stock := _build([]).to_spec()
	var turbo := _build(TURBO_STREET).to_spec()
	var nights := _nights()
	for k in nights:
		var a := _et(nights[k].apply(stock))
		var b := _et(nights[k].apply(turbo))
		gut.p("%-14s stock %.3f @ %.1f  60ft %.3f | turbo %.3f @ %.1f  60ft %.3f" % [k, a.et, a.mph, a.sixty_ft, b.et, b.mph, b.sixty_ft])
	var warm := _et(stock, 1.0)
	gut.p("burnout (stock) %.3f  60ft %.3f" % [warm.et, warm.sixty_ft])
	var base := _et(stock)
	for f in FaultCatalog.all():
		var b := _build([])
		if f.slot == "power_adder":
			b = _build(TURBO_STREET)
		b.add_fault(f.id, 200.0)
		var clean := _et(b.to_spec(false))
		var r := _et(b.to_spec())
		gut.p("fault %-17s %s" % [f.id, "DNF" if r.et < 0.0 else "%+.3f s  %+.1f mph" % [r.et - clean.et, r.mph - clean.mph]])
	assert_gt(base.et, 0.0)


func test_hot_night_costs_one_to_four_percent_na():
	var stock := _build([]).to_spec()
	var std: float = _et(stock).et
	var hot: float = _et(_night(35, 85, 0, 40).apply(stock)).et
	assert_between(hot / std, 1.01, 1.04)


func test_turbo_less_affected_than_na_at_altitude():
	var high := _night(25, 40, 1500, 38)
	var stock := _build([]).to_spec()
	var turbo := _build(TURBO_STREET).to_spec()
	var na_loss: float = _et(high.apply(stock)).et / _et(stock).et
	var turbo_loss: float = _et(high.apply(turbo)).et / _et(turbo).et
	assert_lt(turbo_loss, na_loss)


func test_wet_street_much_slower():
	var wet := Conditions.standard().street()
	wet.wet = true
	var turbo := _build(TURBO_STREET).to_spec()
	assert_gt(_et(wet.apply(turbo)).et, _et(turbo).et + 1.0)


func test_burnout_helps_a_spinning_car():
	var turbo := _build(TURBO_STREET).to_spec()
	assert_lt(_et(turbo, 1.0).et, _et(turbo).et)


func test_faults_cost_time():
	for id in ["head_gasket", "valve_float", "ignition_coil", "sensor_fault", "fuel_pump_relay", "worn_bearings", "clutch_slip"]:
		var b := _build([])
		b.add_fault(id, 200.0)
		assert_gt(_et(b.to_spec()).et, _et(b.to_spec(false)).et + 0.03, id)
