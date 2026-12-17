class_name AdvancedPage
extends RefCounted
## The second page of Tune: the settings only some parts bring, and the ones most people leave alone. Every one says what it
## does and how far it goes, and only those that do something in this car are there. Its widgets are made once, so a number
## keeps the focus while it is stepped.

const GEARS := 6
const NAME_WIDTH := 84.0
const SPIN_WIDTH := 78.0

## field -> [name, unit, lowest, highest, step, what it does].
const SETTINGS := {
	"stall_rpm": ["Stall speed", "rpm", 0.0, 8000.0, 50.0, "How far the engine revs before the car pulls away. Best near the revs where it is strongest."],
	"traction_control": ["Traction control", "%", 0.0, 100.0, 5.0, "0 is off. Higher takes power away sooner when the tyres slip."],
	"front_rebound": ["Front rebound", "", 0.0, 10.0, 1.0, "0 soft, 10 stiff. Soft throws the weight back hard: good on a strip, too much for a slippery road."],
	"rear_rebound": ["Rear rebound", "", 0.0, 10.0, 1.0, "0 soft, 10 stiff. Stiff keeps the weight on the tyres longer, soft follows a slippery road."],
	"wheelie_bar": ["Wheelie bar height", "", 0.0, 10.0, 1.0, "0 low, 10 high. High lets the rear tyres carry more. If the nose flies up, low loses less time."],
}
## The same springs when the front wheels drive.
const FRONT_DRIVE := {
	"front_rebound": "0 soft, 10 stiff. Stiff keeps the nose down and the weight on the wheels that pull.",
	"rear_rebound": "0 soft, 10 stiff. Soft lets the weight come back to the front wheels sooner.",
}
const BOOST_TEXT := "Boost: how much of it each gear gets, 20 to 100%. Less in first keeps the tyres from spinning."
const TIMING_TEXT := "Ignition out: 0 to 15 degrees taken away. Each costs about 1% of the power in that gear."

var _garage: Node
var _busy := false
var _rows := {}  ## field -> {"row", "spin", "text"}
var _cards := {}  ## group -> the plate it is on
var _grid: GridContainer
var _heads := {}
var _gears: Array[Dictionary] = []  ## {"name", "boost", "timing"} per gear
var _gear_text: Label
var _fuel: OptionButton
var _fuel_text: Label
var _more: Label


## What can be poured in: [{"id", "name", "price" (a run), "text"}], in the order of Tune.fuel.
## A stand-in until the engine section's own list is there: this is the only place to change.
static func fuels() -> Array:
	return [
		{"id": "pump", "name": "Pump petrol", "price": 0, "text": "Enough for most engines."},
		{"id": "race", "name": "Race fuel", "price": 15, "text": "Takes much more boost before it knocks."},
		{"id": "e85", "name": "E85", "price": 10, "text": "Runs cool and takes a lot of boost. The fuel system has to bring a third more."},
		{"id": "methanol", "name": "Methanol", "price": 30, "text": "Takes nearly anything. The fuel system has to bring twice as much."},
	]


static func fuel_name(i: int) -> String:
	var all := fuels()
	return all[clampi(i, 0, all.size() - 1)].name


## Which of Tune.ADVANCED do something in this car.
static func offered(b: CarBuild) -> Array[String]:
	var fx := b.effects()
	var out: Array[String] = []
	if float(fx.get("stall_max", 0.0)) > 0.0:
		out.append("stall_rpm")
	if fx.has("traction_control"):
		out.append("traction_control")
	var t := b.clamped_tune()
	if not t.boost_by_gear.is_empty():
		out.append("boost_by_gear")
	if not t.timing_by_gear.is_empty():
		out.append("timing_by_gear")
	if not b.model.is_electric():
		out.append("fuel")
	out.append_array(["front_rebound", "rear_rebound"])
	if fx.get("wheelie_bars", false) and b.model.base_spec.drive == 0.0:
		out.append("wheelie_bar")
	return out


## The settings of this page as they come: what Tune has when nobody touched it, inside what the parts allow.
static func usual(b: CarBuild) -> void:
	var fresh := Tune.new()
	for f in Tune.ADVANCED:
		b.tune.set(f, fresh.get(f))
	b.apply_clamp()


func _init(garage: Node, box: VBoxContainer) -> void:
	_garage = garage
	var head := Kit.row(box)
	head.add_child(Kit.wrapped("Finer settings, for the parts in your car. The usual ones are always fine.", PixelSkin.C_DIM))
	Kit.ask(Kit.button(head, "Usual settings", _put_back), "Put all back? Press again", _put_back)
	_spin(_card(box, "Launch"), "stall_rpm")
	_spin(_cards.Launch.get_child(0), "traction_control")
	_by_gear(_card(box, "Boost and ignition by gear"))
	var fuel := Kit.row(_card(box, "Fuel"))
	_fuel = OptionButton.new()
	for f in fuels():
		_fuel.add_item(f.name)
	_fuel.item_selected.connect(func(i): _change("fuel", i))
	_fuel.custom_minimum_size.x = NAME_WIDTH + SPIN_WIDTH + 5.0
	_fuel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fuel.add_child(_fuel)
	_fuel_text = Kit.wrapped("", PixelSkin.C_DIM, PixelSkin.SMALL)
	fuel.add_child(_fuel_text)
	var springs := _card(box, "Suspension")
	for f in ["front_rebound", "rear_rebound", "wheelie_bar"]:
		_spin(springs, f)
	_more = Kit.wrapped("", PixelSkin.C_DIM, PixelSkin.SMALL)
	box.add_child(_more)


func _card(box: VBoxContainer, title: String) -> VBoxContainer:
	var c := Kit.card(box, title, 2)
	_cards[title] = c.get_parent()
	return c


func _number(lo: float, hi: float, step: float, unit: String, done: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.suffix = unit
	s.custom_minimum_size.x = SPIN_WIDTH
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(v):
		if not _busy:
			done.call(v))
	return s


func _spin(card: VBoxContainer, field: String) -> void:
	var d: Array = SETTINGS[field]
	var row := Kit.row(card)
	var name := Kit.wrapped(d[0])
	name.custom_minimum_size.x = NAME_WIDTH
	name.size_flags_horizontal = Control.SIZE_FILL
	row.add_child(name)
	var s := _number(d[2], d[3], d[4], d[1], func(v): _change(field, v / 100.0 if field == "traction_control" else v))
	row.add_child(s)
	var text := Kit.wrapped(d[5], PixelSkin.C_DIM, PixelSkin.SMALL)
	row.add_child(text)
	_rows[field] = {"row": row, "spin": s, "text": text}


func _by_gear(card: VBoxContainer) -> void:
	var row := Kit.row(card, 8)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("v_separation", 2)
	row.add_child(_grid)
	_grid.add_child(Kit.text(""))
	for k in [["boost", "Boost"], ["timing", "Ignition out"]]:
		_heads[k[0]] = Kit.dim(k[1], PixelSkin.SMALL)
		_grid.add_child(_heads[k[0]])
	for i in GEARS:
		var g := {"name": Kit.text("Gear %d" % (i + 1)), "boost": _number(20.0, 100.0, 5.0, "%", func(v): _change("boost_gear_%d" % (i + 1), v / 100.0)),
			"timing": _number(0.0, 15.0, 1.0, "°", func(v): _change("timing_gear_%d" % (i + 1), v))}
		for k in ["name", "boost", "timing"]:
			_grid.add_child(g[k])
		_gears.append(g)
	_gear_text = Kit.wrapped("", PixelSkin.C_DIM, PixelSkin.SMALL)
	_gear_text.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_gear_text)


func _change(field: String, value) -> void:
	_garage.set_tune(field, value)


func _put_back() -> void:
	usual(Session.build)
	_garage._after_change("")


## The number of a setting as it stands on the page ("boost_gear_2", "stall_rpm"), NAN when it isn't there.
func value_of(field: String) -> float:
	for k in ["boost", "timing"]:
		if field.begins_with(k + "_gear_"):
			var s: SpinBox = _gears[int(field.get_slice("_", 2)) - 1][k]
			return s.value if s.visible else NAN
	return _rows[field].spin.value if _rows.has(field) and _rows[field].row.visible else NAN


func refresh() -> void:
	_busy = true
	var b := Session.build
	var t := b.clamped_tune()
	var fx := b.effects()
	var on := offered(b)
	for f in _rows:
		var r: Dictionary = _rows[f]
		r.row.visible = on.has(f)
		if not on.has(f):
			continue
		if f == "stall_rpm":
			r.spin.min_value = float(fx.stall_min)
			r.spin.max_value = float(fx.stall_max)
			r.text.text = "%d to %d rpm. " % [int(fx.stall_min), int(fx.stall_max)] + SETTINGS[f][5]
		elif FRONT_DRIVE.has(f):
			r.text.text = FRONT_DRIVE[f] if b.model.base_spec.drive == 1.0 else SETTINGS[f][5]
		r.spin.set_value_no_signal(float(t.get(f)) * (100.0 if f == "traction_control" else 1.0))
	_cards.Launch.visible = on.has("stall_rpm") or on.has("traction_control")
	var boost := on.has("boost_by_gear")
	var timing := on.has("timing_by_gear")
	_cards["Boost and ignition by gear"].visible = boost or timing
	_grid.columns = 1 + int(boost) + int(timing)
	_heads.boost.visible = boost
	_heads.timing.visible = timing
	for i in GEARS:
		var g := _gears[i]
		var there := i < t.gear_ratios.size()
		g.name.visible = there
		g.boost.visible = there and boost
		g.timing.visible = there and timing
		if g.boost.visible:
			g.boost.set_value_no_signal(t.boost_by_gear[i] * 100.0)
		if g.timing.visible:
			g.timing.set_value_no_signal(t.timing_by_gear[i])
	_gear_text.text = "\n".join(([BOOST_TEXT] if boost else []) + ([TIMING_TEXT] if timing else []))
	_cards.Fuel.visible = on.has("fuel")
	if on.has("fuel"):
		var f: Dictionary = fuels()[clampi(t.fuel, 0, fuels().size() - 1)]
		_fuel.select(clampi(t.fuel, 0, fuels().size() - 1))
		_fuel_text.text = ("Free. " if f.price == 0 else "$%d a run. " % f.price) + f.text
	_more.text = _what_else(b, on)
	_more.visible = _more.text != ""
	_busy = false


## Which parts would bring more settings here.
static func _what_else(b: CarBuild, on: Array[String]) -> String:
	var parts: Array[String] = []
	if not b.model.is_electric():
		if not on.has("stall_rpm"):
			parts.append("an automatic gearbox")
		if not on.has("timing_by_gear") and not on.has("boost_by_gear") and not on.has("traction_control"):
			parts.append("electronics")
	if b.model.base_spec.drive == 0.0 and not on.has("wheelie_bar"):
		parts.append("wheelie bars")
	return "" if parts.is_empty() else "More to set here with: " + ", ".join(parts)
