extends SceneTree
## Pictures of the game's screens without a window: runs the views' own _draw code (and the Control tree) on an
## in-memory canvas. A close likeness for checking art and layout, not a pixel-exact screenshot.
##   powershell -NoProfile -File tools/preview.ps1 race <venue> <model> <rival model> <out.png> [lanes]
##   powershell -NoProfile -File tools/preview.ps1 garage <tab> <out.png> [career or a starter id]
##   powershell -NoProfile -File tools/preview.ps1 all <folder> [pt]   (every garage screen of a rich career, the sandbox's, title, controls, settings, glossary)
##   powershell -NoProfile -File tools/preview.ps1 setup <folder> [pt]   (the Advanced page and the notebook, empty and full)
##   powershell -NoProfile -File tools/preview.ps1 book <folder> [pt]    (pictures for the glossary)
##   powershell -NoProfile -File tools/preview.ps1 nights <folder> [long|pt] (choosing a lane, and grudge night; long = as long as Portuguese)
##   powershell -NoProfile -File tools/preview.ps1 road <folder> [pt|long] (Road Week: signing, packing, the road, the track, the evening, home)
##   powershell -NoProfile -File tools/preview.ps1 mishaps <folder> [pt]  (every breakdown as the race shows it, the animals, Service)
##   powershell -NoProfile -File tools/preview.ps1 today <folder> [long] (today's run: the page, the race and its card, test drives with a ghost)
##   powershell -NoProfile -File tools/preview.ps1 list <folder> [pt|long] (the List on the wall and up close, perfect shifts in a row, the slip and the notebook)
##   powershell -NoProfile -File tools/preview.ps1 land <folder> [pt]    (the land next door: for sale, bought, the car stand, the parts shop)
##   powershell -NoProfile -File tools/preview.ps1 wins <folder> [pt]    (win marks on cars, STYLE, the car's papers, back to the meet)
##   powershell -NoProfile -File tools/preview.ps1 title <out.png>
##   powershell -NoProfile -File tools/preview.ps1 wheels <folder> [model ...] | thumbs | audit | lists | screens <model> [rim]
##   powershell -NoProfile -File tools/preview.ps1 car3d <folder> <model> [...] [rim=<style>] [tyre=<part>] [wheel=<part>]  (the car in the round, no GPU)

## It starts careers and sandboxes, so it only runs in a save folder of its own (preview.ps1 sets one).
const USER_DIR := "redline_garage_preview"


func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with(USER_DIR):
		printerr("preview: run tools/preview.ps1 - this would touch the real saves in " + OS.get_user_data_dir())
		quit(2)
		return
	_run.call_deferred()


## Everything else loads late: it needs the game's autoloads, which aren't there yet when this script is.
func _run() -> void:
	await load("res://tools/preview_draw.gd").new().run(self, OS.get_cmdline_user_args())
	quit()
