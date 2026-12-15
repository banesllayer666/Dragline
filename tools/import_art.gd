extends SceneTree
## Cleans a generated car picture into pixel layers (detail + body/stripe/roof masks).
##   godot --headless --path . -s tools/import_art.gd -- --in <picture.png> --out res://art/cars/<model> [--scale 9.3]
## Without --scale the pixel pitch is detected; a picture with no readable grid is refused.
## Venue backdrops: add --kind backdrop and --out res://art/venues/<venue_id> (read as 320 art pixels across).


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var opts := {}
	var i := 0
	while i < args.size():
		var a: String = args[i]
		if a.begins_with("--") and a.contains("="):
			opts[a.get_slice("=", 0)] = a.get_slice("=", 1)
		elif a.begins_with("--") and i + 1 < args.size():
			opts[a] = args[i + 1]
			i += 1
		else:
			print("import_art: unknown argument ", a)
		i += 1
	var src: String = opts.get("--in", "")
	var dst: String = opts.get("--out", "")
	if src == "" or dst == "":
		print("usage: godot --headless --path . -s tools/import_art.gd -- --in <picture.png> --out res://art/cars/<model> [--scale N]")
		quit(2)
		return
	var scale := float(opts.get("--scale", "0"))
	if opts.get("--kind", "car") == "backdrop":
		var berr := PixelPipeline.import_backdrop_to_dir(src, dst, scale)
		print("import_art: backdrop %s -> %s (%s)" % [src, dst, error_string(berr)])
		quit(0 if berr == OK else 1)
		return
	var img := Image.load_from_file(src) if FileAccess.file_exists(src) else null
	if img != null:
		print("import_art: %dx%d picture, pixel pitch %s" % [img.get_width(), img.get_height(),
			str(scale) + " (given)" if scale > 0.0 else str(PixelPipeline.estimate_pitch(img)) + " (detected)"])
	var err := PixelPipeline.import_to_dir(src, dst, scale)
	if err == ERR_INVALID_DATA:
		print("import_art: no pixel grid found - pass --scale N (the size of one art pixel)")
	print("import_art: %s -> %s (%s)" % [src, dst, error_string(err)])
	quit(0 if err == OK else 1)
