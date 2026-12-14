extends GutTest

const STOCK := "res://data/cars/vortek_stinger_gt.tres"


func _setup(lb: Loopback, names: Array, format: String, size: int) -> void:
	for i in names.size():
		lb.join(i + 1, names[i])
	lb.send(1, {"t": "create_room", "format": format, "size": size})
	for i in range(1, names.size()):
		lb.send(i + 1, {"t": "join_room", "room": lb.room().id})
	lb.send(1, {"t": "start_room"})


func _race_msg(lb: Loopback, peer: int) -> Dictionary:
	for m in lb.clients[peer].inbox:
		if m.t == "race":
			return m
	return {}


func test_version_bumped():
	assert_eq(NetProtocol.VERSION, "rg-0.5")


func test_race_message_carries_conditions():
	var lb := Loopback.new(4)
	_setup(lb, ["Ana"], "heads_up", 2)
	lb.tick()
	var c := Conditions.from_dict(_race_msg(lb, 1).get("cond"))
	assert_not_null(c)
	assert_eq(c.to_dict(), lb.room().conditions.to_dict())


func test_net_race_applies_conditions():
	var hot := Conditions.standard()
	hot.air_c = 35.0
	hot.humidity_pct = 90.0
	hot.altitude_m = 1500.0
	var car := NetProtocol.spec_to_dict(load(STOCK))
	var def := {"race_id": 1, "label": "x", "seed": 3, "cond": hot.to_dict(), "lanes": [
		{"name": "Me", "peer": 2, "profile": "", "car": car},
		{"name": "AI", "peer": 0, "profile": "regular", "car": car},
		{"name": "Bo", "peer": 7, "profile": "", "car": car}]}
	var nr := NetRace.new(def, 2)
	var raw: CarSpec = load(STOCK)
	for lane in nr.lanes:
		assert_lt(lane.car.spec.torque_at(4000.0), raw.torque_at(4000.0) * 0.9)
	var plain := NetRace.new({"race_id": 1, "seed": 3, "lanes": def.lanes}, 2)
	assert_eq(plain.lanes[0].car.spec.torque_at(4000.0), raw.torque_at(4000.0), "no cond = standard night")


func test_legal_online_events_are_dry_street_is_street():
	for seed in 40:
		var lb := Loopback.new(seed)
		_setup(lb, ["Ana"], "bracket" if seed % 2 == 0 else "wide", 4)
		var c: Conditions = lb.room().conditions
		if seed % 2 == 0:
			assert_false(c.wet, "seed %d" % seed)
			assert_true(c.prepped)
		else:
			assert_false(c.prepped)


func test_faulty_car_snapshot_reaches_both_sides():
	var lb := Loopback.new(2)
	var s: CarSpec = load(STOCK).duplicate()
	s.misfire_rpm = 4500.0
	lb.join(1, "Ana", s)
	lb.join(2, "Bo")
	lb.send(1, {"t": "create_room", "format": "heads_up", "size": 2})
	lb.send(2, {"t": "join_room", "room": lb.room().id})
	lb.send(1, {"t": "start_room"})
	lb.tick()
	assert_eq(lb.clients[1].race.lanes[0].car.spec.misfire_rpm, 4500.0, "own lane runs the faulty car")
	assert_eq(lb.clients[2].race.lanes[0].car.spec.misfire_rpm, 4500.0)
	assert_true(lb.run_until(func(): return lb.is_done(1), 60.0))
	var notes: Array = lb.clients[1].race.my_run().data_log.events
	assert_eq(notes.size(), 1)
	assert_eq(notes[0].text, "Misfire above 4500 rpm")
