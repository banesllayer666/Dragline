class_name TodayCard
extends PanelContainer
## How a try at today's run went, or a test drive against a ghost: the time, who was quicker, and the way on. It lies beside the
## timeslip.

const WIDTH := 236.0
## The buttons can't be pressed by a key still held from the run.
const WAIT_S := 0.8

var next: Button = null
var back: Button = null
var _col: VBoxContainer


## `lines`: [[text, colour], ...].
static func open(over: Node, time: String, title: String, lines: Array) -> TodayCard:
	var c := TodayCard.new()
	c.theme = PixelSkin.theme()
	c.position = Vector2(44, 84)
	c.custom_minimum_size = Vector2(WIDTH, 0)
	over.add_child(c)
	c._col = Kit.column(c, 3)
	c._col.add_child(Kit.wrapped(title, PixelSkin.C_DIM))
	c._col.add_child(Kit.text(time, PixelSkin.C_ACCENT, PixelSkin.TITLE, "head"))
	for l in lines:
		c._col.add_child(Kit.wrapped(l[0], l[1]))
	return c


## `again`: an empty Callable when there is no other try.
func add_buttons(again: Callable, board: Callable) -> void:
	var row := HFlowContainer.new()
	_col.add_child(row)
	if again.is_valid():
		next = Kit.button(row, "Next try", again, true)
	back = Kit.button(row, "To the board", board, next == null)
	for b in [next, back]:
		if b != null:
			b.focus_mode = Control.FOCUS_NONE
	get_tree().create_timer(WAIT_S).timeout.connect(_wake)


func _wake() -> void:
	for b in [next, back]:
		if b != null:
			b.focus_mode = Control.FOCUS_ALL
	(next if next != null else back).grab_focus()
