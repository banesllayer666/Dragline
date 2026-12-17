extends GutTest

const SAVE := "user://test_looks.json"


func after_each():
	Session.livery = Livery.new()
	Session.driver_look = DriverLook.new()
	Session.save_path = Session.DEFAULT_SAVE
	Session.reset_to_stock()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func test_livery_defaults():
	var l := Livery.new()
	assert_eq(l.number, 11)
	assert_eq(l.kit, "stock")
	assert_eq(l.stripe, "none")
	assert_true(Livery.PALETTE.has(l.body))
	assert_eq(Livery.PALETTE.size(), 24)


func test_livery_roundtrip():
	var l := Livery.random_for(42)
	var back := Livery.from_dict(JSON.parse_string(JSON.stringify(l.to_dict())))
	assert_eq(back.to_dict(), l.to_dict())


func test_bad_fields_fall_back():
	var d := Livery.new().to_dict()
	d.body = "not-a-colour"
	d.kit = "rocket"
	d.ride = 9
	d.number = 500
	d.sponsors = ["Vortex Oil", "Fake Co", "Kanzai Tyres", "Stinger Fuel", "Night Owl Energy"]
	d.wheel_style = 3
	var l := Livery.from_dict(d)
	assert_eq(l.body, Livery.new().body)
	assert_eq(l.kit, "stock")
	assert_eq(l.ride, 2)
	assert_eq(l.number, -1)
	assert_eq(l.sponsors, ["Vortex Oil", "Kanzai Tyres", "Stinger Fuel"] as Array[String])
	assert_eq(l.wheel_style, "five_spoke")
	assert_eq(Livery.from_dict(null).to_dict(), Livery.new().to_dict())


func test_random_for_is_deterministic_and_valid():
	assert_eq(Livery.random_for(7).to_dict(), Livery.random_for(7).to_dict())
	assert_ne(Livery.random_for(7).to_dict(), Livery.random_for(8).to_dict())
	for s in 50:
		var l := Livery.random_for(s)
		assert_eq(Livery.from_dict(l.to_dict()).to_dict(), l.to_dict(), "valid options")


func test_driver_look():
	var d := DriverLook.new()
	assert_eq(d.nickname, "You")
	assert_eq(DriverLook.check_nickname("  Bane  "), "")
	assert_ne(DriverLook.check_nickname(""), "")
	assert_ne(DriverLook.check_nickname("a name that is far too long"), "")
	var x := d.to_dict()
	x.nickname = "Bane"
	x.face = 99
	var back := DriverLook.from_dict(x)
	assert_eq(back.nickname, "Bane")
	assert_eq(back.face, People.FACES, "never a face there is no picture of")


func test_looks_saved_with_the_build():
	Session.save_path = SAVE
	Session.livery = Livery.random_for(3)
	Session.driver_look.nickname = "Bane"
	Session.save_build()
	Session.livery = Livery.new()
	Session.driver_look = DriverLook.new()
	Session.load_build()
	assert_eq(Session.livery.to_dict(), Livery.random_for(3).to_dict())
	assert_eq(Session.driver_look.nickname, "Bane")
	var d := Session.build_to_dict()
	d.erase("livery")
	d.erase("driver")
	Session.build_from_dict(d)
	assert_eq(Session.livery.to_dict(), Livery.new().to_dict(), "old saves get the default look")
