class_name PlaceView
extends Control
## A place on screen: its picture, the things in it and the cars standing there. Every thing is a button (so mouse,
## keyboard and gamepad all work) with its name on a tag; the one pointed at is framed and says what it does.

signal picked(thing: Dictionary)

## Things on show: {"id", "name", "hint", "at": Rect2, ...}, and the button of each.
var things: Array[Dictionary] = []
var buttons: Array[Button] = []
## Cars standing here: {"view": CarView, "thing": index}.
var cars: Array[CarView] = []
## People standing about, breathing.
var people: Array[Sprite2D] = []
## Those who walk through: {"body", "from", "to", "speed", "wait"}.
var walkers: Array[Dictionary] = []
var life := PlaceLife.new()
var speech := Speech.new()
var _t := 0.0
## The tarmac of a meet ("" = this place has its own floor).
var parking: MeetGround
var _pic: TextureRect
var _ground: ColorRect
var _cars_box: Node2D
var _frame: PlaceFrame
var _signs: HBoxContainer
## The middle of the row of signs.
var signs_at := 240.0


func _init() -> void:
	size = Vector2(480, 270)
	theme = PixelSkin.theme()
	_ground = ColorRect.new()
	_ground.size = size
	_ground.color = PixelSkin.C_ASPHALT
	add_child(_ground)
	_pic = TextureRect.new()
	_pic.size = size
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pic)
	parking = MeetGround.new()
	add_child(parking)
	add_child(life)
	_cars_box = Node2D.new()
	add_child(_cars_box)
	_frame = PlaceFrame.new()
	_frame.place = self
	add_child(_frame)
	_signs = HBoxContainer.new()
	_signs.alignment = BoxContainer.ALIGNMENT_CENTER  # keeps itself in the middle, whatever comes and goes
	_signs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_signs.add_theme_constant_override("separation", 6)
	add_child(_signs)
	add_child(speech)


## Empties the place and hangs up its picture. `shift` moves it (the meet shows more ground than the race does).
func set_picture(tex: Texture2D, shift := 0.0, ground := PixelSkin.C_ASPHALT) -> void:
	_pic.texture = tex
	_pic.position.y = shift
	_ground.color = ground
	parking.venue_id = ""
	parking.shadows.clear()
	parking.queue_redraw()
	for b in buttons:
		b.queue_free()
	for v in cars + people:
		v.queue_free()
	for w in walkers:
		w.body.queue_free()
	walkers.clear()
	for b in _signs.get_children():  # out of the row at once: they'd push the new ones aside until they are deleted
		_signs.remove_child(b)
		b.queue_free()
	signs_at = 240.0
	buttons.clear()
	cars.clear()
	people.clear()
	things.clear()
	_frame.queue_redraw()


func add_thing(thing: Dictionary) -> Button:
	var i := things.size()
	things.append(thing)
	var b := Button.new()
	b.position = thing.at.position
	b.size = thing.at.size
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.tooltip_text = ""
	b.accessibility_name = Lang.t(thing.get("name", ""))  # its tag is drawn, so a screen reader finds it here
	b.accessibility_description = Lang.t(thing.get("hint", ""))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): picked.emit(thing))
	b.mouse_entered.connect(_hold.bind(b))
	b.focus_entered.connect(_frame.queue_redraw)
	b.focus_exited.connect(_frame.queue_redraw)
	b.set_meta("thing", i)
	add_child(b)
	move_child(b, _frame.get_index())
	buttons.append(b)
	return b


## A car standing with its front at `at`, as a thing to click (an empty `thing` only stands there). At scale 1 a metre is
## CarSize.PX_PER_M pixels, whatever its picture measures.
## "faces_left": it stands mirrored, with its nose at "at" all the same.
func add_car(model_id: String, livery: Livery, at: Vector2, scale_by: float, thing: Dictionary, faces_left := false) -> CarView:
	var long := CarSize.width(model_id, scale_by)
	var v := CarView.new()
	v.model_id = model_id
	v.livery = livery
	v.own_smoke = false
	v.position = at
	var r := v.sprite_rect()
	if r.size == Vector2.ZERO:
		r = Rect2(-108, -36, 108, 36)
	scale_by = long / r.size.x
	v.scale = Vector2(-scale_by if faces_left else scale_by, scale_by)
	v.mirrored = faces_left
	_cars_box.add_child(v)
	cars.append(v)
	parking.shadows.append({"x": at.x + (long if faces_left else -long) / 2.0, "y": at.y, "w": long})
	parking.queue_redraw()
	if not thing.is_empty():
		thing["at"] = Rect2(Vector2(at.x if faces_left else at.x + r.position.x * scale_by, at.y + r.position.y * scale_by), r.size * scale_by)
		thing["car"] = true
		add_thing(thing)
	return v


## Somebody standing with their feet at "at".
func add_person(tex: Texture2D, at: Vector2, scale_by: float, faces_left := false) -> Sprite2D:
	if tex == null:
		return null
	var p := Sprite2D.new()
	p.texture = tex
	p.centered = false
	p.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
	p.scale = Vector2.ONE * (People.TALL * scale_by / 118.0)
	p.flip_h = faces_left
	p.position = at
	_cars_box.add_child(p)
	people.append(p)
	parking.shadows.append({"x": at.x, "y": at.y + 0.5, "w": tex.get_width() * p.scale.x * 0.9})
	parking.queue_redraw()
	return p


## Somebody you can talk to: whoever stands there becomes a thing to point at.
func talk_to(body: Sprite2D, id: String, title: String) -> void:
	if body == null:
		return
	var tall := body.texture.get_height() * body.scale.y
	var wide := body.texture.get_width() * body.scale.x * 0.8
	add_thing({"id": "talk_" + id, "name": title, "hint": "Talk", "at": Rect2(body.position.x - wide / 2.0, body.position.y - tall, wide, tall), "talk": id, "quiet": true, "head": Vector2(body.position.x, body.position.y - tall)})


## Somebody who walks through the place, over and over, from one side to the other.
func add_walker(tex: Texture2D, from: Vector2, to: Vector2, scale_by: float, speed: float, wait := 0.0) -> void:
	if tex == null:
		return
	var p := Sprite2D.new()
	p.texture = tex
	p.centered = false
	p.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
	p.scale = Vector2.ONE * (People.TALL * scale_by / 118.0)
	p.position = from
	p.flip_h = to.x < from.x
	_cars_box.add_child(p)
	_cars_box.move_child(p, 0)
	walkers.append({"body": p, "from": from, "to": to, "speed": speed, "wait": wait})


func _walk(delta: float) -> void:
	for w in walkers:
		var p: Sprite2D = w.body
		p.visible = w.wait <= 0.0
		if w.wait > 0.0:
			w.wait -= delta
			continue
		p.position = p.position.move_toward(w.to, w.speed * delta)
		var step := sin(_t * w.speed * 0.42)
		p.rotation = step * 0.035
		p.offset.y = -p.texture.get_height() + absf(step) * -3.0
		if p.position.distance_to(w.to) < 1.0:  # and back, after a while
			var was: Vector2 = w.from
			w.from = w.to
			w.to = was
			w.wait = 3.0 + absf(sin(_t)) * 6.0
			p.flip_h = w.to.x < w.from.x


## What stands further back is drawn first.
func sort_by_depth() -> void:
	var all := cars + people
	all.sort_custom(func(a, b): return a.position.y < b.position.y)
	for i in all.size():
		_cars_box.move_child(all[i], -1)
	var near := buttons.duplicate()  # and who stands in front takes the click
	near.sort_custom(func(a, b): return a.position.y + a.size.y < b.position.y + b.size.y)
	for b in near:
		move_child(b, _frame.get_index() - 1)


func _process(delta: float) -> void:
	_t += delta
	for i in people.size():  # breathing, each in their own time
		var s := people[i].scale.x
		people[i].scale.y = s * (1.0 + 0.012 * sin(_t * 1.7 + i * 1.9))
		people[i].skew = sin(_t * 0.55 + i * 2.3) * 0.018  # from one foot to the other
	_walk(delta)


func add_sign(text: String, action: Callable) -> Button:
	var b := Kit.button(_signs, text, action)
	_place_signs()
	return b


func _place_signs() -> void:
	var h := _signs.get_combined_minimum_size().y
	_signs.position = Vector2(signs_at - 240.0, 254.0 - h / 2.0)
	_signs.size = Vector2(480, h)


## The thing with the pointer or the focus, or -1.
func chosen() -> int:
	for i in buttons.size():
		if is_instance_valid(buttons[i]) and buttons[i].has_focus():
			return i
	return -1


func focus_first() -> void:
	var all := buttons + (_signs.get_children().filter(func(c): return not c.is_queued_for_deletion()))
	if not all.is_empty():
		_hold(all[0])


## Gives the focus to a thing or sign, unless a window or card is in front.
func _hold(b: Button) -> void:
	if is_instance_valid(b) and not b.is_queued_for_deletion() and b.is_visible_in_tree() and b.get_focus_mode_with_override() != Control.FOCUS_NONE:
		b.grab_focus()


func hold(i: int) -> void:
	if i >= 0 and i < buttons.size():
		_hold(buttons[i])


func press(id: String) -> bool:
	for t in things:
		if t.get("id") == id:
			picked.emit(t)
			return true
	return false
