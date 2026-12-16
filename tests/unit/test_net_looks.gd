extends GutTest

const STOCK := "res://data/cars/vortek_stinger_gt.tres"


func test_version():
	assert_eq(NetProtocol.VERSION, "rg-0.10")


func test_look_travels_to_the_other_client():
	var lb := Loopback.new(2)
	lb.join(1, "Ana")
	lb.join(2, "Bo")
	var look := Livery.random_for(5).to_dict()
	lb.send(1, {"t": "set_car", "car": NetProtocol.spec_to_dict(load(STOCK)), "look": look})
	lb.send(1, {"t": "create_room", "format": "wide", "size": 3})
	lb.send(2, {"t": "join_room", "room": lb.room().id})
	lb.send(1, {"t": "start_room"})
	lb.tick()
	var nr: NetRace = lb.clients[2].race
	assert_eq(nr.looks[0], look)
	assert_eq(nr.looks[1], Livery.new().to_dict(), "no look sent: default")
	assert_eq(Livery.from_dict(nr.looks[2]).to_dict(), nr.looks[2], "AI lane has a valid look")


func test_garbage_look_is_default():
	var lobby := Lobby.new("k")
	lobby.handle(1, {"t": "hello", "name": "Ana", "key": "k", "version": NetProtocol.VERSION})
	lobby.handle(1, {"t": "set_car", "car": NetProtocol.spec_to_dict(load(STOCK)), "look": {"kit": "rocket", "body": 5}})
	assert_eq(lobby.players[1].look, Livery.new().to_dict())


func test_net_send_car_includes_look():
	var sent: Array[Dictionary] = []
	Net.transport = func(m): sent.append(m)
	Session.livery = Livery.random_for(8)
	Net.send_car()
	assert_eq(sent[0].look, Session.livery.to_dict())
	Net.transport = Callable()
	Session.livery = Livery.new()


func test_online_scene_lane_looks():
	Net.disconnect_from_server()
	Net.transport = func(_m): pass
	Net.receive({"t": "welcome", "id": 5.0})
	var car := NetProtocol.spec_to_dict(load(STOCK))
	var look := Livery.random_for(12).to_dict()
	Net.receive({"t": "race", "race_id": 1.0, "label": "x", "seed": 1.0, "lanes": [
		{"name": "Me", "peer": 5.0, "profile": "", "car": car, "look": Session.livery.to_dict()},
		{"name": "Bo", "peer": 9.0, "profile": "", "car": car, "look": look}]})
	var scene = add_child_autofree(load("res://src/race/race.tscn").instantiate())
	scene.scene_changer = func(_p): pass
	assert_eq(scene.lane_views[1].livery.to_dict(), look)
	Net.disconnect_from_server()
	Net.transport = Callable()
