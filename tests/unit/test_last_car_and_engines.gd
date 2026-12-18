extends GutTest
## Hardcore asks twice before your last car goes on a pink slip, and a new factory engine takes as long as any other.

var g: Node


func before_each():
	Session.start_career("hardcore", 5)
	Session.career.money = 20000
	Session.career.conditions = Conditions.standard()
	g = load("res://src/garage/garage.tscn").instantiate()
	g.scene_changer = func(_p): pass
	add_child_autofree(g)


func after_each():
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


## Somebody at the street who would race for the car.
func _taker() -> String:
	for id in Session.career.world.present_at("mill_road"):
		var p := AiProfile.get_profile(id)
		if Session.career.stake_refusal({"type": "pink"}, "mill_road", p, Session.build, g.odds_against(p)) == "":
			return id
	return ""


func test_hardcore_asks_twice_before_the_last_car():
	var c := Session.career
	c.tools.append("bay_3")
	g.select_venue("mill_road")
	g.set_stake("pink")
	var who := _taker()
	assert_ne(who, "", "somebody takes the bet")
	var said: String = g.start_heads_up(who)
	assert_string_contains(said, "last car")
	assert_true(c.night.is_empty(), "nothing has started")
	assert_eq(g.start_heads_up(who), "", "the second press races")
	assert_eq(c.night.get("stake", {}).get("type"), "pink")


func test_with_another_car_it_asks_nothing():
	var c := Session.career
	c.cars.append(CarSave.to_dict(CarBuild.stock(CarCatalog.get_model("kanzai_kite")), Livery.new()))
	c.tools.append("bay_3")
	g.select_venue("mill_road")
	g.set_stake("pink")
	var who := _taker()
	assert_ne(who, "", "somebody takes the bet")
	assert_eq(g.start_heads_up(who), "")


func test_a_new_factory_engine_takes_a_day():
	var c := Session.career
	var block: Part = Session.build.parts.short_block
	assert_eq(block.price, 0)
	assert_eq(c.fit_hours(block), Career.FACTORY_HOURS.short_block * Career.NO_TOOL_FACTOR, "without a hoist, three times that")
	c.tools.append("engine_hoist")
	assert_eq(c.fit_hours(block), Career.FACTORY_HOURS.short_block)
	assert_eq(c.fit_hours(Session.build.parts.tyres), 0.5, "tyres are as quick as ever")
	assert_string_contains(g._fit_text(block), "%.1f h" % Career.FACTORY_HOURS.short_block)
