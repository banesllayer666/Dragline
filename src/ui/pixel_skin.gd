class_name PixelSkin
extends RefCounted
## The game's look for text, buttons, panels, lists and fields, used by every screen. Type and controls are drawn at
## the monitor's own resolution (the pixel art stays pixel art), in Barlow, the face of road signs and number plates.
## Colour means what it means on the starting lights: amber is chosen or waiting, green goes, red costs or is wrong. What the
## keyboard or the gamepad stands on has a white frame.

const C_ASPHALT := Color("14161d")
const C_STEEL := Color("262b38")
const C_STEEL_LIGHT := Color("343b4c")
const C_RAIL := Color("454e62")
const C_TEXT := Color("f2eee3")
const C_DIM := Color("a9b0bf")
const C_ACCENT := Color("ffb22e")
const C_CHOSEN := Color("4a3c22")
const C_GO := Color("43d46c")
const C_BAD := Color("ff6b5e")
const C_PAPER := Color("f4efe1")
const C_INK := Color("1d2029")
const C_PANEL := Color(0.078, 0.086, 0.114, 0.94)
## Text sizes in art pixels: ×4 on a 1080p screen. Nothing is smaller than SMALL.
const SMALL := 7
const FONT_SIZE := 8
const HEAD := 10
const TITLE := 14

static var _theme: Theme = null
static var _fonts := {}


## "text" (default), "strong" (buttons, values) or "head" (titles and big numbers).
static func font(kind := "text") -> Font:
	if not _fonts.has(kind):
		var v := FontVariation.new()
		v.base_font = load("res://art/fonts/" + {"text": "BarlowSemiCondensed-Medium.ttf", "strong": "BarlowSemiCondensed-SemiBold.ttf",
			"head": "BarlowCondensed-Bold.ttf"}[kind])
		v.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}  # figures in columns line up
		_fonts[kind] = v
	return _fonts[kind]


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = FONT_SIZE
	for kind in ["Button", "OptionButton", "CheckBox", "CheckButton", "MenuButton"]:
		for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			t.set_stylebox(state, kind, button_box(state))
		t.set_font("font", kind, font("strong"))
		t.set_color("font_color", kind, C_TEXT)
		t.set_color("font_hover_color", kind, Color.WHITE)
		t.set_color("font_pressed_color", kind, C_ACCENT)
		t.set_color("font_hover_pressed_color", kind, C_ACCENT)
		t.set_color("font_focus_color", kind, Color.WHITE)
		t.set_color("font_disabled_color", kind, Color("7b8394"))
		t.set_constant("h_separation", kind, 4)
	for kind in ["CheckBox", "CheckButton"]:
		for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			t.set_stylebox(state, kind, _empty(1))
		t.set_color("font_pressed_color", kind, C_TEXT)
		t.set_icon("checked", kind, check_icon(true))
		t.set_icon("unchecked", kind, check_icon(false))
	t.set_icon("arrow", "OptionButton", arrow_icon())
	t.set_constant("arrow_margin", "OptionButton", 4)
	t.set_stylebox("panel", "Panel", panel_box(C_PANEL))
	t.set_stylebox("panel", "PanelContainer", panel_box(C_PANEL, 6))
	t.set_stylebox("panel", "PopupMenu", _box(C_STEEL, C_RAIL, 0.5, 3, 3))
	t.set_stylebox("hover", "PopupMenu", flat_box(C_STEEL_LIGHT.lightened(0.1)))
	t.set_color("font_color", "PopupMenu", C_TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_constant("v_separation", "PopupMenu", 2)
	t.set_icon("radio_checked", "PopupMenu", _dot_icon(true))
	t.set_icon("radio_unchecked", "PopupMenu", _dot_icon(false))
	t.set_stylebox("panel", "ItemList", field_box())
	t.set_stylebox("focus", "ItemList", button_box("focus"))
	for state in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		t.set_stylebox(state, "ItemList", _box(C_CHOSEN, C_ACCENT, 0.5, 2, 2))
	t.set_stylebox("hovered", "ItemList", flat_box(C_STEEL_LIGHT))
	t.set_color("font_color", "ItemList", C_TEXT)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	t.set_constant("v_separation", "ItemList", 3)
	for state in ["normal", "read_only"]:
		t.set_stylebox(state, "LineEdit", field_box())
	t.set_stylebox("focus", "LineEdit", button_box("focus"))
	t.set_color("font_color", "LineEdit", C_TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color("7b8394"))
	t.set_color("font_color", "Label", C_TEXT)
	t.set_constant("line_spacing", "Label", 1)
	t.set_stylebox("panel", "TooltipPanel", _box(C_INK, C_RAIL, 0.5, 3, 2))
	t.set_color("font_color", "TooltipLabel", C_TEXT)
	t.set_font_size("font_size", "TooltipLabel", SMALL)
	t.set_stylebox("scroll", "VScrollBar", _box(Color(1, 1, 1, 0.06), Color.TRANSPARENT, 0.0, 1.5, 1.5))
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(state, "VScrollBar", _box(C_ACCENT if state == "grabber_pressed" else Color("6f7a92"), Color.TRANSPARENT, 0.0, 1.5, 1.5))
	t.set_stylebox("slider", "HSlider", _box(Color("0e1016"), C_RAIL, 0.5, 2, 2))
	t.set_stylebox("grabber_area", "HSlider", flat_box(Color(C_ACCENT, 0.7)))
	t.set_stylebox("grabber_area_highlight", "HSlider", flat_box(C_ACCENT))
	t.set_icon("grabber", "HSlider", _grip_icon(C_DIM))
	t.set_icon("grabber_highlight", "HSlider", _grip_icon(Color.WHITE))  # under the pointer or the focus
	for c in ["HBoxContainer", "VBoxContainer"]:
		t.set_constant("separation", c, 4)
	for c in ["HFlowContainer", "GridContainer"]:
		t.set_constant("h_separation", c, 4)
		t.set_constant("v_separation", c, 4)
	_theme = t
	return t


## The button that does the screen's main thing (green), or something that costs or can't be undone (red).
static func make_primary(b: Button, colour := C_GO) -> Button:
	var ink := C_INK if colour != C_BAD else Color.WHITE
	var face := colour.darkened(0.06) if colour != C_BAD else Color("a83a32")
	b.add_theme_stylebox_override("normal", _box(face, Color.TRANSPARENT, 0.0, 6, 3))
	b.add_theme_stylebox_override("hover", _box(face.lightened(0.18), Color.TRANSPARENT, 0.0, 6, 3))
	b.add_theme_stylebox_override("pressed", _box(face.darkened(0.2), Color.TRANSPARENT, 0.0, 6, 3))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, ink)
	return b


static func button_box(state: String) -> StyleBoxFlat:
	match state:
		"focus":  # white: amber is what was chosen, and on a green button it can hardly be seen
			var f := _box(Color.TRANSPARENT, Color.WHITE, 1.0, 6, 3)
			f.draw_center = false
			f.set_expand_margin_all(2.0)  # a dark gap, so it shows on green and red buttons too
			return f
		"hover":
			return _box(C_STEEL_LIGHT.lightened(0.08), Color("6f7a92"), 0.5, 6, 3)
		"pressed", "hover_pressed":  # chosen: filled, never only a frame (that is the focus)
			return _box(C_CHOSEN, Color(C_ACCENT, 0.35), 0.5, 6, 3)
		"disabled":
			return _box(Color(C_STEEL, 0.45), Color(C_RAIL, 0.5), 0.5, 6, 3)
	return _box(C_STEEL_LIGHT, C_RAIL, 0.5, 6, 3)


static func panel_box(face: Color, pad := 0) -> StyleBoxFlat:
	return _box(face, Color(C_RAIL, 0.8), 0.5, pad, pad)


## A sunken dark field, for lists and text boxes.
static func field_box() -> StyleBoxFlat:
	return _box(Color("0e1016"), C_RAIL, 0.5, 4, 3)


## The paper that facts are printed on (the car's sheet, the timeslip).
static func paper_box(pad := 7) -> StyleBoxFlat:
	var b := _box(C_PAPER, Color.TRANSPARENT, 0.0, pad, pad)
	b.shadow_color = Color(0, 0, 0, 0.35)
	b.shadow_size = 2
	b.shadow_offset = Vector2(1, 1)
	return b


static func flat_box(c: Color, pad := 0) -> StyleBoxFlat:
	return _box(c, Color.TRANSPARENT, 0.0, pad, pad)


static func _box(face: Color, edge: Color, width: float, pad_x: float, pad_y: float) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = face
	if width > 0.0:
		b.border_color = edge
		b.set_border_width_all(maxi(1, roundi(width)))
	b.set_corner_radius_all(2)
	b.corner_detail = 4
	b.anti_aliasing_size = 0.25
	b.content_margin_left = pad_x
	b.content_margin_right = pad_x
	b.content_margin_top = pad_y
	b.content_margin_bottom = pad_y
	return b


static func _empty(pad: int) -> StyleBoxEmpty:
	var e := StyleBoxEmpty.new()
	e.set_content_margin_all(pad)
	return e


static func check_icon(on: bool) -> ImageTexture:
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(C_ACCENT if on else Color("0e1016"))
	_frame(img, 0, C_ACCENT if on else Color("6f7a92"))
	if on:
		for p in [Vector2i(2, 4), Vector2i(3, 5), Vector2i(4, 6), Vector2i(5, 5), Vector2i(6, 4), Vector2i(7, 3), Vector2i(3, 4), Vector2i(4, 5), Vector2i(5, 4), Vector2i(6, 3)]:
			img.set_pixelv(p, C_INK)
	return ImageTexture.create_from_image(img)


static func _dot_icon(on: bool) -> ImageTexture:
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	if on:
		img.fill_rect(Rect2i(1, 1, 3, 3), C_ACCENT)
	return ImageTexture.create_from_image(img)


static func _grip_icon(c: Color) -> ImageTexture:
	var img := Image.create(6, 11, false, Image.FORMAT_RGBA8)
	img.fill(c)
	_frame(img, 0, C_INK)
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
