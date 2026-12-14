extends SceneTree
## Cleans a generated car picture into pixel layers (detail + body/stripe/roof masks).
##   godot --headless --path . -s tools/import_art.gd -- --in <picture.png> --out res://art/cars/<model>


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var src := ""
	var dst := ""
	for i in args.size() - 1:
		if args[i] == "--in":
			src = args[i + 1]
		elif args[i] == "--out":
			dst = args[i + 1]
	if src == "" or dst == "":
		print("usage: godot --headless --path . -s tools/import_art.gd -- --in <picture.png> --out res://art/cars/<model>")
		quit(2)
		return
	var err := PixelPipeline.import_to_dir(src, dst)
	print("import_art: %s -> %s (%s)" % [src, dst, error_string(err)])
	quit(0 if err == OK else 1)
