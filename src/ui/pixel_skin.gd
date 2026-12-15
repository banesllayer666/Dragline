class_name PixelSkin
extends RefCounted
## The game's look for buttons, panels, lists and fields: one pixel-art theme, drawn here (no files), used by the
## title, the garage and the race panels. Night-blue steel with warm lamp-orange accents.

const C_TEXT := Color("e8e4d8")
const C_DIM := Color("8a8c9a")
const C_ACCENT := Color("ff9a3c")
const C_EDGE := Color("0c0c14")
const C_PANEL := Color(0.078, 0.082, 0.118, 0.9)
const C_BUTTON := Color("2c3244")
const FONT_SIZE := 8

static var _theme: Theme = null


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = FONT_SIZE
	for kind in ["Button", "OptionButton", "CheckBox", "CheckButton", "MenuButton"]:
		for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			t.set_stylebox(state, kind, button_box(state))
		t.set_color("font_color", kind, C_TEXT)
		t.set_color("font_hover_color", kind, Color.WHITE)
		t.set_color("font_pressed_color", kind, C_ACCENT)
		t.set_color("font_hover_pressed_color", kind, C_ACCENT)
		t.set_color("font_focus_color", kind, Color.WHITE)
		t.set_color("font_disabled_color", kind, Color("5c5e6c"))
	for kind in ["CheckBox", "CheckButton"]:
		for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			var flat := StyleBoxEmpty.new()
			flat.set_content_margin_all(1)
			t.set_stylebox(state, kind, flat)
		t.set_icon("checked", kind, check_icon(true))
		t.set_icon("unchecked", kind, check_icon(false))
	t.set_icon("arrow", "OptionButton", arrow_icon())
	t.set_stylebox("panel", "Panel", panel_box(C_PANEL))
	t.set_stylebox("panel", "PanelContainer", panel_box(Color(C_PANEL, 0.96), 4))
	t.set_stylebox("panel", "PopupMenu", panel_box(Color("1a1c2a"), 3))
	t.set_stylebox("hover", "PopupMenu", flat_box(Color("46506c")))
	t.set_color("font_color", "PopupMenu", C_TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_stylebox("panel", "ItemList", field_box())
	t.set_stylebox("focus", "ItemList", button_box("focus"))
	for state in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		t.set_stylebox(state, "ItemList", flat_box(Color("46506c")))
	t.set_stylebox("hovered", "ItemList", flat_box(Color("2c3244")))
	t.set_color("font_color", "ItemList", C_TEXT)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	for state in ["normal", "read_only"]:
		t.set_stylebox(state, "LineEdit", field_box())
	t.set_stylebox("focus", "LineEdit", button_box("focus"))
	t.set_color("font_color", "LineEdit", C_TEXT)
	t.set_color("font_color", "Label", C_TEXT)
	t.set_stylebox("scroll", "VScrollBar", flat_box(Color(0, 0, 0, 0.35), 2))
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(state, "VScrollBar", flat_box(C_ACCENT if state == "grabber_pressed" else Color("5a647e"), 2))
	_theme = t
	return t


## A bevelled steel plate with notched corners; pressed sinks, focus is an orange frame, disabled fades.
static func button_box(state: String) -> StyleBoxTexture:
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	if state == "focus":
		_frame(img, 0, C_ACCENT)
		_notch(img)
		return _box(img, 3, 3, 1)
	var face: Color = {"normal": C_BUTTON, "hover": Color("3c4660"), "pressed": Color("1e2230"), "hover_pressed": Color("262c3e"),
		"disabled": Color("1e202a")}[state]
	var sunk := state in ["pressed", "hover_pressed"]
	img.fill(face)
	for x in 12:
		img.set_pixel(x, 1, face.darkened(0.35) if sunk else face.lightened(0.22 if state != "disabled" else 0.06))
		img.set_pixel(x, 10, face.lightened(0.12) if sunk else face.darkened(0.35))
		img.set_pixel(x, 9, face.darkened(0.0 if sunk else 0.14))
	_frame(img, 0, C_EDGE)
	if state == "hover":
		for x in range(1, 11):
			img.set_pixel(x, 10, C_ACCENT.darkened(0.2))
	_notch(img)
	return _box(img, 3, 4, 1)


## A dark plate with a thin light inner edge, for panels.
static func panel_box(face: Color, pad := 0) -> StyleBoxTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(face)
	_frame(img, 1, Color("3a4056"))
	_frame(img, 0, C_EDGE)
	for c in [Vector2i(2, 2), Vector2i(13, 2), Vector2i(2, 13), Vector2i(13, 13)]:
		img.set_pixelv(c, Color("6a728c"))  # rivets
	_notch(img)
	return _box(img, 4, pad, pad)


## A sunken dark field, for lists and text boxes.
static func field_box() -> StyleBoxTexture:
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color("10121c"))
	_frame(img, 1, Color("1a1e2c"))
	_frame(img, 0, Color("39405a"))
	for x in 12:
		img.set_pixel(x, 0, C_EDGE)
	return _box(img, 3, 4, 2)


static func flat_box(c: Color, pad := 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_content_margin_all(pad)
	return b


static func check_icon(on: bool) -> ImageTexture:
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color("10121c"))
	_frame(img, 0, Color("5a647e"))
	if on:
		for p in [Vector2i(2, 4), Vector2i(3, 5), Vector2i(4, 6), Vector2i(5, 4), Vector2i(5, 5), Vector2i(6, 3), Vector2i(6, 2), Vector2i(3, 4), Vector2i(4, 5)]:
			img.set_pixelv(p, C_ACCENT)
	return ImageTexture.create_from_image(img)


static func arrow_icon() -> ImageTexture:
	var img := Image.create(7, 5, false, Image.FORMAT_RGBA8)
	for y in 4:
		for x in range(y, 7 - y):
			img.set_pixel(x, y, C_ACCENT)
	return ImageTexture.create_from_image(img)


static func _frame(img: Image, inset: int, c: Color) -> void:
	var w := img.get_width() - 1 - inset
	var h := img.get_height() - 1 - inset
	for x in range(inset, w + 1):
		img.set_pixel(x, inset, c)
		img.set_pixel(x, h, c)
	for y in range(inset, h + 1):
		img.set_pixel(inset, y, c)
		img.set_pixel(w, y, c)


## Cuts the corner pixels away, so plates look cut from steel.
static func _notch(img: Image) -> void:
	var w := img.get_width() - 1
	var h := img.get_height() - 1
	for c in [Vector2i(0, 0), Vector2i(w, 0), Vector2i(0, h), Vector2i(w, h)]:
		img.set_pixelv(c, Color(0, 0, 0, 0))


static func _box(img: Image, margin: int, pad_x: int, pad_y: int) -> StyleBoxTexture:
	var b := StyleBoxTexture.new()
	b.texture = ImageTexture.create_from_image(img)
	b.set_texture_margin_all(margin)
	b.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	b.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	b.content_margin_left = pad_x
	b.content_margin_right = pad_x
	b.content_margin_top = pad_y
	b.content_margin_bottom = pad_y
	return b
