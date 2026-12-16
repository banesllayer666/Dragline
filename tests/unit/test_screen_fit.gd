extends GutTest
## The game follows the monitor's resolution.

const FILE := "user://test_settings.json"


func after_each():
	Settings.fullscreen = true
	KeyBinds.reset()
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)


func test_window_takes_the_biggest_size_that_fits():
	var frame := Vector2i(16, 39)
	for c in [[Vector2i(1366, 728), Vector2i(1200, 675)], [Vector2i(1920, 1032), Vector2i(1680, 945)], [Vector2i(2560, 1392), Vector2i(2400, 1350)],
			[Vector2i(3840, 2112), Vector2i(3600, 2025)], [Vector2i(3440, 1392), Vector2i(2400, 1350)], [Vector2i(1280, 752), Vector2i(1200, 675)]]:
		assert_eq(ScreenFit.window_size(c[0], frame), c[1], str(c[0]))
	assert_eq(ScreenFit.window_size(Vector2i(300, 200)), Vector2i(480, 270), "never smaller than the art")


func test_window_stays_on_its_monitor():
	var frame := Vector2i(16, 39)
	for free in [Rect2i(0, 0, 1366, 728), Rect2i(1920, 0, 2560, 1392), Rect2i(-1920, 200, 1920, 1032)]:
		var size := ScreenFit.window_size(free.size, frame)
		var at := ScreenFit.window_position(free, size, frame)
		var outer := Rect2i(at - Vector2i(8, 31), size + frame)
		assert_true(free.encloses(outer), "%s in %s" % [outer, free])


func test_the_picture_fills_any_screen():
	assert_eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items", "text is drawn at the monitor's own resolution, not blown up")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/aspect", "keep"), "keep")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/scale_mode"), "fractional", "whole steps would leave a border on 1440p")


func test_choice_is_saved():
	Settings.fullscreen = false
	Settings.save(FILE)
	Settings.fullscreen = true
	Settings.load_from(FILE)
	assert_false(Settings.fullscreen)


func test_f11_and_alt_enter_switch_and_are_not_controls():
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = KEY_F11
	e.physical_keycode = KEY_F11
	assert_true(ScreenFit.is_toggle(e))
	assert_null(KeyBinds.code_of(e))
	e.keycode = KEY_ENTER
	assert_false(ScreenFit.is_toggle(e))
	e.alt_pressed = true
	assert_true(ScreenFit.is_toggle(e))


func test_the_settings_screen_has_the_choice():
	var s: ControlsScreen = add_child_autofree(ControlsScreen.new())
	await wait_process_frames(2)
	assert_true(s.boxes["Full screen"].button_pressed)
	s.boxes["Full screen"].button_pressed = false
	assert_false(Settings.fullscreen)
	assert_true(Rect2(30, 12, 420, 246).encloses(s.boxes["Full screen"].get_global_rect()))
	if FileAccess.file_exists(Settings.PATH):
		DirAccess.remove_absolute(Settings.PATH)
