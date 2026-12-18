class_name NotebookPage
extends RefCounted
## The car's notebook, beside the dyno: its passes on the left, the one picked on the right, and its settings back in the car
## with a press.

const LIST := Vector2(158, 176)
const SHOWN_CHANGES := 5
## Places that are on no map of the world: friends' races, and the road you try the car on.
const ELSEWHERE := {"friends": "Race with friends", "test_road": "The airfield road"}

var best_first := false
## What the last "Use this tune" did.
var said := ""

var _garage: Node
var _head: HBoxContainer
var _sorts := {}
var _count: Label
var _body: HBoxContainer
var _list: ItemList
var _page: VBoxContainer
var _empty: Label
var _order: Array = []
var _at := -1  ## place in the notebook of the pass shown
## The settings the car had before the last "Use this tune", and whose they are.
var _mine: Tune = null
var _mine_of: CarBuild = null


func _init(garage: Node, box: VBoxContainer) -> void:
	_garage = garage
	_head = Kit.row(box, 3)
	for s in [["newest", "Newest first"], ["best", "Best first"]]:
		_sorts[s[0]] = Kit.button(_head, s[1], sort_by.bind(s[0] == "best"))
	_count = Kit.fill(Kit.dim(""))
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_head.add_child(_count)
	_empty = Kit.wrapped("Nothing written down yet. Every pass that gets to the line comes here, with the night and the settings you ran.", PixelSkin.C_DIM)
	box.add_child(_empty)
	_body = Kit.row(box)
	_list = ItemList.new()
	_list.custom_minimum_size = LIST
	_list.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_list.item_selected.connect(func(i): said = ""; pick(i))
	_body.add_child(_list)
	_page = Kit.column(_body, 3)


func sort_by(best: bool) -> void:
	best_first = best
	_at = -1
	refresh()


## Shows line `i` of the list.
func pick(i: int) -> void:
	if i < 0 or i >= _order.size():
		return
	_at = _order[i]
	_list.select(i)
	_show_pass()


## The pass on show, {} when there is none.
func shown() -> Dictionary:
	return Session.build.notebook[_at] if _at >= 0 and _at < Session.build.notebook.size() else {}


## Puts the settings of the pass on show in the car.
func use_tune() -> void:
	var e := shown()
	if e.is_empty():
		return
	# Settings that are in no pass would be lost: they are kept, until they are asked for. (Those of a pass are in the notebook.)
	var now := Notebook.short_tune(Session.build.clamped_tune()).hash()
	if not Session.build.notebook.any(func(x): return x.tune.hash() == now):
		_mine = Session.build.tune.duplicate(true)
		_mine_of = Session.build
	said = "Done: the car has these settings now." if Notebook.use(Session.build, e) else "Done, but the parts in the car don't allow all of it. What didn't fit stays at the nearest."
	_garage._after_change("")


## Takes the last "Use this tune" back: the settings the car had before it.
func put_back() -> void:
	if _mine == null or _mine_of != Session.build:
		return
	Session.build.tune = _mine
	Session.build.apply_clamp()
	_mine = null
	said = "Done: your own settings are back."
	_garage._after_change("")


func lines() -> Array[String]:
	var out: Array[String] = []
	for i in _list.item_count:
		out.append(_list.get_item_text(i))
	return out


func refresh() -> void:
	var book: Array = Session.build.notebook
	for s in _sorts:
		var on: bool = (s == "best") == best_first
		_sorts[s].add_theme_stylebox_override("normal", PixelSkin.button_box("pressed" if on else "normal"))
		_sorts[s].add_theme_color_override("font_color", PixelSkin.C_ACCENT if on else PixelSkin.C_DIM)
	_head.visible = not book.is_empty()
	_count.text = "%d passes with this car" % book.size() if book.size() > 1 else "1 pass with this car"
	_empty.visible = book.is_empty()
	_body.visible = not book.is_empty()
	_order = Notebook.order(book, best_first)
	if not _order.has(_at):
		_at = _order[0] if not _order.is_empty() else -1
		said = ""
	_list.clear()
	for i in _order:
		var e: Dictionary = book[i]
		var row := "%.3f s, %d m" % [e.et, roundi(e.finish)]
		if e.day > 0:
			row += ", day %d" % e.day
		_list.add_item(row + (", changed" if not Notebook.changes(book, i).is_empty() else ""))
		if i == _at:
			_list.select(_list.item_count - 1)
	_show_pass()


func _show_pass() -> void:
	Kit.clear(_page)
	var e := shown()
	if e.is_empty():
		return
	Kit.note(_page, said, said.begins_with("Done: "))
	if _mine != null and _mine_of == Session.build:
		Kit.button(Kit.row(_page), "Put mine back", put_back)
	var top := Kit.row(_page)
	Kit.figure(top, "%.3f s" % e.et, "%d km/h after %s" % [roundi(Units.kmh(e.mph)), Units.distance(e.finish)], PixelSkin.C_ACCENT)
	var same: bool = Notebook.short_tune(Session.build.clamped_tune()).hash() == e.tune.hash()
	var b := Kit.button(top, "In the car now" if same else "Use this tune", use_tune, not same)
	b.disabled = same
	var card := Kit.card(_page, "", 1)
	var marks := Kit.row(card, 4)
	for m in [["18 m", "s18", 18.0], ["201 m", "s201", Timeslip.EIGHTH_M], ["402 m", "s402", Timeslip.QUARTER_M]]:
		if e[m[1]] > 0.0 and e.finish > m[2]:
			marks.add_child(Kit.dim(m[0]))
			var time := Kit.strong("%.3f s" % e[m[1]])
			time.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			marks.add_child(time)
	card.add_child(Kit.wrapped(where_text(e), PixelSkin.C_DIM, PixelSkin.SMALL))
	card.add_child(Kit.wrapped(night_text(e), PixelSkin.C_DIM, PixelSkin.SMALL))
	if ShiftRow.words(e) != "":
		card.add_child(Kit.wrapped(ShiftRow.words(e), PixelSkin.C_GO if int(e.row[1]) == int(e.row[2]) else PixelSkin.C_DIM, PixelSkin.SMALL))
	if not e.wrong.is_empty():
		_page.add_child(Kit.wrapped("\n".join(e.wrong), PixelSkin.C_BAD, PixelSkin.SMALL))
	var book: Array = Session.build.notebook
	var new := Notebook.changes(book, _at)
	if _at > 0:
		_page.add_child(Kit.strong("Changed since the pass before" if not new.is_empty() else "Nothing changed since the pass before"))
	if new.size() > SHOWN_CHANGES:
		new = new.slice(0, SHOWN_CHANGES - 1) + (["and %d more" % (new.size() - SHOWN_CHANGES + 1)] as Array[String])
	if not new.is_empty():
		_page.add_child(Kit.wrapped("\n".join(new), PixelSkin.C_ACCENT, PixelSkin.SMALL))
	_page.add_child(Kit.strong("Settings"))
	_page.add_child(Kit.wrapped(", ".join(Notebook.in_short(e)), PixelSkin.C_DIM, PixelSkin.SMALL))


## "Day 12, Harlan Dragway, driven by Ana"
static func where_text(e: Dictionary) -> String:
	var out: Array[String] = []
	if e.day > 0:
		out.append("Day %d" % e.day)
	var v := WorldData.venue(e.venue)
	out.append(v.display_name if v != null else ELSEWHERE.get(e.venue, "Test pass"))
	if e.by != "":
		out.append("driven by %s" % e.by)
	return ", ".join(out)


## "Dry, 18°C, track 24°C, tyres 61°C"
static func night_text(e: Dictionary) -> String:
	return "%s, %d°C, track %d°C, tyres %d°C" % ["Rain" if e.wet else ("Dry street" if e.street else "Dry"), roundi(e.air), roundi(e.track), roundi(e.tyre)]
