extends SceneTree
## Plays careers by themselves (Campaign) and prints how they went: see tools/campaign.ps1. Only in a save folder of its own.

const USER_DIR := "redline_garage_campaign"


func _initialize() -> void:
	if not USER_DIR in OS.get_user_data_dir():
		printerr("campaign: run tools/campaign.ps1 - this would touch the real saves in " + OS.get_user_data_dir())
		quit(2)
		return
	_run.call_deferred()


## Loads late: it needs the game's autoloads.
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	quit.call_deferred()  # whatever happens in there
	var play = load("res://tools/%s.gd" % (args[0] if not args.is_empty() and args[0].begins_with("_") else "campaign_play"))
	if play != null and play.can_instantiate():
		play.new().run(args)
