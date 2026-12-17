class_name TodayCard
extends PanelContainer
## How a try at today's run went: the time, who was quicker, and the way on. It lies beside the timeslip.

signal again
signal board

const WIDTH := 236.0
## The buttons can't be pressed by a key still held from the run.
const WAIT_S := 0.8

var next: Button = null
var back: Button = null


## `lines`: [[text, colour], ...].
static func open(over: Node, time: String, title: String, lines: Array, more: bool) -> TodayCard:
	var c := TodayCard.new()
	c.theme = PixelSkin.theme()
	c.position = Vector2(44, 84)
	c.custom_minimum_size = Vector2(WIDTH, 0)
	over.add_child(c)
	var col := Kit.column(c, 3)
	col.add_child(Kit.wrapped(title, PixelSkin.C_DIM))
	col.add_child(Kit.text(time, PixelSkin.C_ACCENT, PixelSkin.TITLE, "head"))
	for l in lines:
		col.add_child(Kit.wrapped(l[0], l[1]))
	var row := HFlowContainer.new()
	col.add_child(row)
	if more:
		c.next = Kit.button(row, "Next try", func(): c.again.emit(), true)
	c.back = Kit.button(row, "To the board", func(): c.board.emit(), not more)
	for b in [c.next, c.back]:
		if b != null:
			b.focus_mode = Control.FOCUS_NONE
	if c.is_inside_tree():
		c.get_tree().create_timer(WAIT_S).timeout.connect(c._wake)
	return c


func _wake() -> void:
	for b in [next, back]:
		if b != null:
			b.focus_mode = Control.FOCUS_ALL
	(next if next != null else back).grab_focus()
