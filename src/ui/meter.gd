class_name Meter
extends Control
## A slim bar for a share of something: wear, loyalty, the loan, the hours left.

var share := 0.0:
	set(v):
		share = clampf(v, 0.0, 1.0)
		queue_redraw()
var colour := PixelSkin.C_ACCENT
## Where it stands now, when the bar shows a change (-1 = it doesn't).
var inner := -1.0


func _init(p_share := 0.0, p_colour := PixelSkin.C_ACCENT, width := 60.0) -> void:
	share = p_share
	colour = p_colour
	custom_minimum_size = Vector2(width, 4)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Green while fine, amber when it begins to tell, red when it needs doing.
static func wear_colour(wear: float) -> Color:
	return PixelSkin.C_GO if wear < 30.0 else (PixelSkin.C_ACCENT if wear < 65.0 else PixelSkin.C_BAD)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
	if share > 0.0:
		draw_rect(Rect2(0, 0, maxf(1.0, size.x * share), size.y), colour)
	if inner >= 0.0:
		draw_rect(Rect2(0, 0, size.x * inner, size.y), PixelSkin.C_ACCENT)
