class_name TodayScreen
extends Control
## Today's run from the title screen, without any career.

signal closed
signal started

var page: TodayPage
var back: Button
var _scroll: ScrollContainer


func _init() -> void:
	theme = PixelSkin.theme()
	size = Vector2(480, 270)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	var dark := ColorRect.new()
	dark.color = Color(0.03, 0.035, 0.06, 0.75)
	dark.size = size
	add_child(dark)
	var plate := Panel.new()
	plate.position = Vector2(36, 5)
	plate.size = Vector2(408, 261)
	add_child(plate)
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.position = Vector2(44, 9)
	scroll.size = Vector2(392, 232)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 3)
	scroll.add_child(pad)
	var box := VBoxContainer.new()
	pad.add_child(box)
	back = Button.new()
	back.text = "Back"
	back.position = Vector2(44, 246)
	back.pressed.connect(close)
	add_child(back)
	page = TodayPage.new(box, start, redraw)
	redraw()


func start() -> void:
	page.said = Session.begin_today("res://src/menu/title.tscn")
	if page.said == "":
		started.emit()
	else:
		redraw()


func redraw() -> void:
	page.refresh()
	(page.start_button if page.start_button != null else back).grab_focus.call_deferred()


## Where there is nothing to stand on the page still moves.
func _unhandled_input(event: InputEvent) -> void:
	for a in [["ui_down", 22], ["ui_up", -22], ["ui_page_down", 160], ["ui_page_up", -160]]:
		if event.is_action_pressed(a[0], true):
			_scroll.scroll_vertical += a[1]


func _process(_delta: float) -> void:
	page.watch()


func close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
