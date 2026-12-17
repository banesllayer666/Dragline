class_name LaneCard
extends PanelContainer
## Before a race of one against one, when the choice is yours: left or right, with what is known of each, or let them choose.
## The race stands still behind it, so you can look at the track (also from the seat).

## The lane chosen, or -1 for "let them choose".
signal chosen(lane: int)

const WIDE := 340.0
## A key still held from the race before chooses nothing.
const DEAF_MS := 250

var buttons: Array[Button] = []
var _open_at := 0


static func open(parent: Node, ev: RaceEvent, def: Dictionary) -> LaneCard:
	var c := LaneCard.new()
	c.theme = PixelSkin.theme()
	c.name = "LaneCard"
	c.z_index = 30
	c.custom_minimum_size = Vector2(WIDE, 0)
	c._open_at = Time.get_ticks_msec()
	parent.add_child(c)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 3)
	c.add_child(rows)
	var head := Kit.row(rows)
	head.add_child(Kit.heading("Which lane?", PixelSkin.C_ACCENT))
	head.add_child(Kit.wrapped(ev.lanes.reason(ev), PixelSkin.C_DIM))
	var two := Kit.row(rows)
	for lane in 2:
		var card := Kit.card(two, ["Left lane", "Right lane"][lane], 1)
		card.custom_minimum_size.x = (WIDE - 24.0) / 2.0
		for line in ev.lanes.known(ev, def, lane):
			card.add_child(Kit.wrapped(line, PixelSkin.C_TEXT))
		var gap := Control.new()  # the buttons stand side by side, whatever is above them
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(gap)
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.buttons.append(Kit.button(card, ["Take the left", "Take the right"][lane], c._pick.bind(lane), true))
	var foot := Kit.row(rows)
	c.buttons.append(Kit.button(foot, "Let them choose", c._pick.bind(-1)))
	foot.add_child(Kit.wrapped("They'll think better of you." if Session.career != null else "Good manners.", PixelSkin.C_DIM, PixelSkin.SMALL))
	c.position = Vector2(roundf((480.0 - WIDE) / 2.0), 24.0)
	c.buttons[0].grab_focus.call_deferred()
	return c


## Text that wraps knows its height only once it is laid out: the card shrinks to it, so the track stays in view.
func _process(_delta: float) -> void:
	if size.y > get_combined_minimum_size().y + 0.5:
		reset_size()


func _pick(lane: int) -> void:
	if Time.get_ticks_msec() - _open_at >= DEAF_MS:
		chosen.emit(lane)
