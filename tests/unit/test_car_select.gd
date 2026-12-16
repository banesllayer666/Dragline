extends GutTest
## "When you select a car the game crashes" (2026-12-16): picking cars as a player does, with real mouse and key events
## through the window, then every tab and a race in each. Headless, so it can't catch a graphics driver's crash.

var g: Node
## The garage has a screen of its own: the test runner's panel would catch the clicks on the main one.
var screen: SubViewport


func before_each():
	screen = add_child_autofree(SubViewport.new())
	screen.size = Vector2i(480, 270)


func after_each():
	Session.career = null
	Session.event = null
	Session.venue_id = ""
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	Session.livery = Livery.new()
	for f in [Session.CAREER_SAVE, Session.DEFAULT_SAVE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _open() -> void:
	g = load("res://src/garage/garage.tscn").instantiate()
	screen.add_child(g)
	g.scene_changer = func(_p): pass
	g.select_tab("car")
	if Session.career == null:
		g.show_section("car", "pick")
	await wait_process_frames(2)


func _button(text: String) -> Button:
	for b in g._cars_box.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.is_queued_for_deletion() and not b.disabled and b.text.begins_with(text):
			return b
	return null


func _show(b: Button) -> void:
	var p: Node = b
	while not p is ScrollContainer:
		p = p.get_parent()
	p.ensure_control_visible(b)
	await wait_process_frames(2)


func _click(b: Button, times := 1) -> void:
	var at := b.get_global_rect().get_center()
	for i in times:
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = at
			e.global_position = at
			screen.push_input(e, true)


func _key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		screen.push_input(e, true)


func test_click_every_car_then_every_tab_and_a_race():
	Session.enter_sandbox()
	await _open()
	for m in CarCatalog.all():
		g.select_tab("car")
		await wait_process_frames(2)
		var b := _button(m.display_name)
		assert_not_null(b, m.id)
		await _show(b)
		_click(b)
		await wait_process_frames(2)
		assert_eq(Session.build.model.id, m.id)
		for t in g.TABS:
			g.select_tab(t)
		var race: Node = load("res://src/race/race.tscn").instantiate()
		race.scene_changer = func(_p): pass
		add_child(race)
		await wait_physics_frames(3)
		assert_eq(race.car_view.model_id, m.id)
		race.free()


func test_impatient_clicks_and_keys():
	Session.enter_sandbox()
	await _open()
	for name in ["Kanzai Shiro", "Vortek Hauler", "Corvara Zenit", "Delorme Puce"]:
		var b := _button(name)
		await _show(b)
		_click(b, 5)
		await wait_process_frames(2)
		assert_eq(Session.build.model.display_name, name)
	for name in ["Brennwald Kurz", "Vortek Mauler"]:
		var b := _button(name)
		b.grab_focus()
		_key(KEY_ENTER)
		await wait_process_frames(2)
		assert_eq(Session.build.model.display_name, name)


func test_career_buy_drive_and_sell_by_click():
	for seed in [1, 2, 3]:
		Session.start_career("normal", seed)
		Session.career.money = 500000
		await _open()
		for step in [["used", "Buy $"], ["garage", "Drive"], ["garage", "Sell"], ["new", "Buy new"], ["garage", "Drive"], ["garage", "Sell"]]:
			var what: String = step[1]
			g.open_window("car")  # the dealer closes it after a sale
			g.show_section("car", step[0])
			await wait_process_frames(2)
			var b := _button(what)
			assert_not_null(b, what)
			await _show(b)
			_click(b)
			if what == "Sell":  # asks first
				await wait_process_frames(2)
				_click(b)
			await wait_process_frames(2)
			assert_eq(g.cars_message, "", what)
		assert_eq(Session.career.cars.size(), 0)
		g.free()
