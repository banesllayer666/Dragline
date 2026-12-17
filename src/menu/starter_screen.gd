class_name StarterScreen
extends Control
## The first choice of a career: one of four cars, turning on a stand, with what each is good at and how it sounds.

signal chosen(id: String)
signal closed

const FIGURES := {"power": "Power", "launch": "Launch", "accel": "Acceleration", "top": "Top speed", "handling": "Handling", "durability": "Durability"}

var picked := 0
var cards: Array[Button] = []
var take: Button
var stand := Turntable.new(Vector2(214, 160))
var _side: VBoxContainer
var _engine := EngineSound.new()
var _rev := -1.0


func _init() -> void:
	theme = PixelSkin.theme()
	size = Vector2(480, 270)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	var back := ColorRect.new()
	back.color = Color("12141d")
	back.size = size
	add_child(back)
	var tex := ArtLibrary._cached("res://art/places/garage_night.png")
	if tex == null:
		tex = ArtLibrary._cached("res://art/places/garage.png")
	var pic := Kit.picture(tex)
	pic.size = size
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.modulate = Color(0.32, 0.34, 0.42)
	add_child(pic)
	var head := Kit.text("Choose your first car", PixelSkin.C_ACCENT, PixelSkin.TITLE, "head")
	head.position = Vector2(12, 6)
	add_child(head)
	stand.position = Vector2(6, 26)
	add_child(stand)
	var plate := PanelContainer.new()
	plate.position = Vector2(226, 8)
	plate.size = Vector2(246, 186)
	add_child(plate)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 3)
	plate.add_child(_side)
	var row := HBoxContainer.new()
	row.position = Vector2(8, 200)
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	for i in Starters.ALL.size():
		var s: Dictionary = Starters.ALL[i]
		var b := Kit.button(row, CarCatalog.get_model(s.id).display_name, press.bind(i))
		b.icon = CarThumb.texture(s.id, Starters.look(s.id))
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.custom_minimum_size = Vector2(111, 42)
		b.focus_entered.connect(pick.bind(i))
		cards.append(b)
	var foot := HBoxContainer.new()
	foot.position = Vector2(8, 248)
	foot.add_theme_constant_override("separation", 8)
	add_child(foot)
	Kit.button(foot, "Back", close)
	Kit.button(foot, "Hear it", rev)
	take = Kit.button(foot, "Start with this car", func(): chosen.emit(Starters.ALL[picked].id), true)
	add_child(_engine)
	pick(0)
	cards[0].grab_focus.call_deferred()


## A card pressed when its car already stands there leads on to taking it.
func press(i: int) -> void:
	if i == picked:
		take.grab_focus()
	pick(i)


func pick(i: int) -> void:
	if i == picked and _side.get_child_count() > 0:
		return
	picked = i
	var s: Dictionary = Starters.ALL[i]
	var b := Starters.build(s.id)
	stand.show_car(s.id, Starters.look(s.id))
	for k in cards.size():
		cards[k].add_theme_stylebox_override("normal", PixelSkin.button_box("pressed" if k == i else "normal"))
	Kit.clear(_side)
	_side.add_child(Kit.text(b.model.display_name, PixelSkin.C_TEXT, PixelSkin.TITLE, "head"))
	_side.add_child(Kit.text(s.name, PixelSkin.C_ACCENT))
	_side.add_child(Kit.wrapped(s.text, PixelSkin.C_DIM, PixelSkin.SMALL))
	Kit.bars(_side, CarStats.of(b).figures, FIGURES)
	var now := b.to_spec()
	Kit.fact(_side, "Engine", EngineVoice.title(s.id))
	Kit.fact(_side, "Power and weight", "%d hp, %d kg" % [roundi(CarBuild.peak_hp(now)), roundi(now.mass_kg)])
	Kit.fact(_side, "Driven wheels", CarModel.DRIVES[int(now.drive)])
	Kit.fact(_side, "Has done", CarAge.km_text(b.km))
	Kit.fact(_side, "Worth", Career.fmt_money(b.model.price))
	rev()


## A blip of its throttle.
func rev() -> void:
	_engine.set_car(Starters.ALL[picked].id)
	_rev = 0.0


func _process(delta: float) -> void:
	if _rev < 0.0:
		return
	_rev += delta
	var up := smoothstep(0.25, 0.75, _rev) * (1.0 - smoothstep(0.85, 2.0, _rev))
	_engine.gain = 0.9 * (1.0 - smoothstep(2.4, 3.2, _rev))
	_engine.drive(850.0 + 4900.0 * up, 1.0 if _rev > 0.25 and _rev < 0.8 else 0.0, delta)
	if _rev > 3.2:
		_rev = -1.0
		_engine.stop()


func close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
