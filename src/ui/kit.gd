class_name Kit
extends RefCounted
## The pieces the garage's screens are built from: text, cards, rows of facts, notes. Everything is sized in art pixels
## (×4 on a 1080p screen) and takes its look from PixelSkin.


static func text(s: String, colour := PixelSkin.C_TEXT, size := PixelSkin.FONT_SIZE, kind := "text") -> Label:
	var l := Label.new()
	l.text = s
	if size != PixelSkin.FONT_SIZE:
		l.add_theme_font_size_override("font_size", size)
	if kind != "text":
		l.add_theme_font_override("font", PixelSkin.font(kind))
	if colour != PixelSkin.C_TEXT:
		l.add_theme_color_override("font_color", colour)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## Secondary text: what something is, when it matters less than its value.
static func dim(s: String, size := PixelSkin.FONT_SIZE) -> Label:
	return text(s, PixelSkin.C_DIM, size)


static func strong(s: String, colour := PixelSkin.C_TEXT, size := PixelSkin.FONT_SIZE) -> Label:
	return text(s, colour, size, "strong")


static func heading(s: String, colour := PixelSkin.C_TEXT) -> Label:
	return text(s, colour, PixelSkin.HEAD, "strong")


## Text that takes the width it is given and wraps.
static func wrapped(s: String, colour := PixelSkin.C_TEXT, size := PixelSkin.FONT_SIZE) -> Label:
	var l := text(s, colour, size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(40, 0)
	return l


## Text that takes the width it is given and ends in "..." when that isn't enough.
static func fill(l: Label) -> Label:
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	l.custom_minimum_size.x = maxf(l.custom_minimum_size.x, 20.0)
	return l


static func row(parent: Control, gap := 5) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	parent.add_child(r)
	return r


static func column(parent: Control, gap := 2) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(c)
	return c


## A plate to put one subject on. Returns the column inside it.
static func card(parent: Control, title := "", gap := 3, box: StyleBox = null) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if box != null:
		p.add_theme_stylebox_override("panel", box)
	parent.add_child(p)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	p.add_child(c)
	if title != "":
		c.add_child(heading(title))
	return c


## A "what: how much" line; on paper in ink.
static func fact(parent: Control, what: String, value: String, colour := PixelSkin.C_TEXT, paper := false) -> void:
	var r := row(parent)
	r.add_child(text(what, PixelSkin.C_INK.lightened(0.3) if paper else PixelSkin.C_DIM))
	var v := fill(text(value, PixelSkin.C_INK if paper and colour == PixelSkin.C_TEXT else colour, PixelSkin.FONT_SIZE, "strong"))
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(v)


## Figures out of 100 as bars, in two columns; with `other`, what they would become ({"power": 60, ...}).
static func bars(parent: Control, figures: Dictionary, names: Dictionary, other := {}) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 1)
	parent.add_child(g)
	for k in names:
		var r := row(g, 3)
		var l := dim(names[k], PixelSkin.SMALL)
		l.custom_minimum_size.x = 46
		r.add_child(l)
		var now := int(figures[k])
		var then := int(other.get(k, now))
		var m := Meter.new(maxi(now, then) / 100.0, PixelSkin.C_GO if then > now else (PixelSkin.C_BAD if then < now else PixelSkin.C_ACCENT), 44)
		m.inner = mini(now, then) / 100.0 if then != now else -1.0
		r.add_child(m)
		var v := strong(str(now) if then == now else "%+d" % (then - now), PixelSkin.C_TEXT if then == now else (PixelSkin.C_GO if then > now else PixelSkin.C_BAD), PixelSkin.SMALL)
		v.custom_minimum_size.x = 16
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(v)


## A number worth reading first, with what it is under it.
static func figure(parent: Control, value: String, what: String, colour := PixelSkin.C_TEXT) -> VBoxContainer:
	var c := column(parent, -1)
	c.add_child(fill(text(value, colour, PixelSkin.TITLE, "head")))
	c.add_child(fill(dim(what, PixelSkin.SMALL)))
	return c


## What just happened or why something didn't: a strip across the screen.
static func note(parent: Control, s: String, good := false) -> void:
	if s == "":
		return
	var colour := PixelSkin.C_GO if good else PixelSkin.C_BAD
	var box := PixelSkin.flat_box(Color(colour.darkened(0.72), 0.95), 5)
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	box.border_color = colour
	box.border_width_left = 2
	card(parent, "", 0, box).add_child(wrapped(s, colour.lightened(0.45)))


## Advice: like a note, but neither good nor bad.
static func tip(parent: Control, s: String) -> void:
	if s != "":
		_amber(parent, "Next: " + s, PixelSkin.SMALL)


## Something worth knowing here, small: like a tip, without "Next".
static func aside(parent: Control, s: String) -> void:
	if s != "":
		_amber(parent, s, PixelSkin.SMALL)


## An answer that is neither yes nor no.
static func offer(parent: Control, s: String) -> void:
	if s != "":
		_amber(parent, s, PixelSkin.FONT_SIZE)


static func _amber(parent: Control, s: String, size: int) -> void:
	var box := PixelSkin.flat_box(Color(PixelSkin.C_ASPHALT, 0.9), 5)
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	box.border_color = PixelSkin.C_ACCENT
	box.border_width_left = 2
	card(parent, "", 0, box).add_child(wrapped(s, PixelSkin.C_TEXT, size))


static func picture(tex: Texture2D, area := Vector2.ZERO) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if area != Vector2.ZERO:
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = area
	else:
		t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t


static func button(parent: Control, label: String, action: Callable, main := false) -> Button:
	var b := Button.new()
	b.text = label
	b.pressed.connect(action)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if main:
		PixelSkin.make_primary(b)
	parent.add_child(b)
	return b


## Makes a button that can't be undone ask first: one press shows `question` on it, a second within four seconds does it.
static func ask(b: Button, question: String, action: Callable) -> Button:
	for c in b.pressed.get_connections():
		b.pressed.disconnect(c.callable)
	var was := b.text
	var ink = b.get_theme_color("font_color") if b.has_theme_color_override("font_color") else null  # (a green button's is dark)
	var later := Timer.new()  # goes with the button when its list is rebuilt
	later.one_shot = true
	later.wait_time = 4.0
	b.add_child(later)
	b.set_meta("risky", true)
	b.pressed.connect(func():
		if b.get_meta("asked", false):
			b.set_meta("asked", false)
			action.call()
			return
		b.set_meta("asked", true)
		b.text = question
		if ink == null:  # on green or red the words stay as they are: red on green can't be read
			b.add_theme_color_override("font_color", PixelSkin.C_BAD.lightened(0.35))
		later.start())
	later.timeout.connect(func():
		b.set_meta("asked", false)
		b.text = was
		if ink != null:
			b.add_theme_color_override("font_color", ink)
		else:
			b.remove_theme_color_override("font_color"))
	return b


## How good somebody is, in words: the font has no stars.
static func of_five(n: int) -> String:
	return "%d of 5" % n


## Empties a container that is filled again on every refresh.
static func clear(box: Node) -> void:
	for ch in box.get_children():
		ch.queue_free()
