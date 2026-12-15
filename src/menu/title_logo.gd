class_name TitleLogo
extends Node2D
## "REDLINE GARAGE" in chunky pixel letters: chrome on top, a red line through, a glow behind.

const FONT := {
	"R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"], "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
	"D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."], "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
	"I": ["###", ".#.", ".#.", ".#.", ".#.", ".#.", "###"], "N": ["#...#", "##..#", "#.#.#", "#.#.#", "#..##", "#...#", "#...#"],
	"G": [".####", "#....", "#....", "#..##", "#...#", "#...#", ".####"], "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
}
const SHADES := ["fff3d0", "ffd890", "ffb050", "e83a2a", "c8282d", "9a1c24", "6e141c"]

## Times _draw ran (tests check drawing works headless).
var draw_count := 0


func _draw() -> void:
	draw_count += 1
	var end := _word("REDLINE", Vector2(0, 0), 3)
	_word("GARAGE", Vector2(0, 25), 2)
	draw_rect(Rect2(74, 31, end - 74, 2), Color("e83a2a"))
	draw_rect(Rect2(74, 35, end - 88, 1), Color("ff9a3c"))


## Draws a word and returns where it ends.
func _word(text: String, at: Vector2, px: int) -> float:
	for pass_i in 2:
		var x := at.x
		for ch in text:
			var rows: Array = FONT[ch]
			for y in rows.size():
				for i in rows[y].length():
					if rows[y][i] != "#":
						continue
					var r := Rect2(x + i * px, at.y + y * px, px, px)
					if pass_i == 0:
						draw_rect(r.grow(1), Color("0c0c14"))
						draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color("0c0c14"))
					else:
						draw_rect(r, Color(SHADES[y]))
			x += (rows[0].length() + 1) * px
	var w := 0.0
	for ch in text:
		w += (FONT[ch][0].length() + 1) * px
	return at.x + w - px
