class_name ScreenFit
extends RefCounted
## Fits the game to the monitor it is on. The picture is always 480×270 art pixels: full screen it fills the monitor
## (bars only where the monitor isn't 16:9), in a window it takes the biggest size that fits beside the taskbar.

const ART := Vector2i(480, 270)
## A window grows in half steps of the art, which keeps its pixels even.
const STEP := 0.5
const MIN_SCALE := 1.0


## The window for a monitor whose free area (without the taskbar) is `free`; `frame` is the title bar and borders.
static func window_size(free: Vector2i, frame := Vector2i.ZERO) -> Vector2i:
	var room := Vector2(free - frame)
	var k := minf(room.x / ART.x, room.y / ART.y)
	k = maxf(MIN_SCALE, floorf(k / STEP) * STEP)
	return Vector2i((Vector2(ART) * k).round())


## Where a window (with its frame) goes to sit in the middle of `free`; never with its title bar off the top.
static func window_position(free: Rect2i, size: Vector2i, frame := Vector2i.ZERO) -> Vector2i:
	var at := free.position + (free.size - size - frame) / 2
	return Vector2i(maxi(at.x, free.position.x), maxi(at.y, free.position.y)) + Vector2i(frame.x / 2, maxi(0, frame.y - frame.x / 2))


## Full screen or the best window on monitor `screen`.
static func apply(w: Window, full: bool, screen: int) -> void:
	if full:
		w.current_screen = screen
		w.mode = Window.MODE_FULLSCREEN
		return
	w.mode = Window.MODE_WINDOWED
	var free := DisplayServer.screen_get_usable_rect(screen)
	if free.size.x <= 0 or free.size.y <= 0:
		return  # no monitor to ask
	var frame := w.get_size_with_decorations() - w.size
	w.size = window_size(free.size, frame)
	w.position = window_position(free, w.size, frame)


## F11, or Alt + Enter.
static func is_toggle(e: InputEvent) -> bool:
	return e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_F11 or (e.alt_pressed and e.keycode in [KEY_ENTER, KEY_KP_ENTER]))
