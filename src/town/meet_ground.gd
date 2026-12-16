class_name MeetGround
extends Node2D
## The ground cars park on at a meet: the venue's own tarmac in perspective bands, parking lines and pools of lamplight.

var venue_id := ""
var top := 128.0
## Where the light falls: the cars' places.
var pools: Array[Vector2] = []


func _init() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


func _draw() -> void:
	if venue_id == "":
		return
	var s := Surface.of(venue_id)
	var road := Color(s.road)
	draw_rect(Rect2(0, top, 480, 270 - top), road)
	draw_texture_rect(Surface.road_tile(venue_id), Rect2(0, top, 480, 270 - top), true)
	draw_rect(Rect2(0, top, 480, 2), Color(s.seam))
	for i in 5:  # darker towards the back
		draw_rect(Rect2(0, top, 480, 8 + i * 9), Color(0, 0, 0, 0.09))
	var line := Color(Color(s.line), 0.28)
	for i in 9:
		var x := -10.0 + i * 62.0
		draw_line(Vector2(x + 14, top + 34), Vector2(x - 4, top + 84), line, 1.5)
	for p in pools:
		for k in 4:
			var w := 70.0 - k * 14.0
			draw_rect(Rect2(p.x - w, p.y - 7 + k * 1.5, w * 2, 12 - k * 3), Color(1.0, 0.86, 0.6, 0.045))
