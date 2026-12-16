extends CanvasLayer
## Autoload "Fade": changes scenes through black, and swallows clicks while it does.

const OUT_S := 0.14
const IN_S := 0.22

var busy := false
var _cover := ColorRect.new()


func _ready() -> void:
	layer = 100
	_cover.color = Color(0.03, 0.03, 0.05, 0.0)
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.visible = false
	add_child(_cover)


## Leaves for the scene at `path`; a second call while leaving does nothing.
func go(path: String) -> void:
	if busy:
		return
	busy = true
	FlightLog.mark("go to " + path.get_file())
	var from := get_tree().current_scene
	if from != null:
		from.set_physics_process(false)  # the race stands still behind the curtain
	_cover.visible = true
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	var t := create_tween()
	t.tween_property(_cover, "color:a", 1.0, OUT_S)
	t.tween_callback(func(): get_tree().change_scene_to_file(path))
	t.tween_interval(0.03)
	t.tween_callback(func(): _cover.mouse_filter = Control.MOUSE_FILTER_IGNORE; busy = false)
	t.tween_property(_cover, "color:a", 0.0, IN_S)
	t.tween_callback(func(): _cover.visible = false)
