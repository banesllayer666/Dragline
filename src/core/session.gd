extends Node
## Autoload "Session": the player's car build and last run, shared by the garage and race scenes.
## The build is saved as versioned JSON; anything invalid on load falls back to the stock build.

const SAVE_VERSION := 1
const DEFAULT_SAVE := "user://build.json"
const MODEL_PATH := "res://data/cars/models/vortek_stinger_gt.tres"

var save_path := DEFAULT_SAVE
## True once the saved build has been read from disk (the garage does it on first open).
var loaded_from_disk := false
var build: CarBuild
var last_log: DataLog = null
var last_slip_lines: Array[String] = []
## Set when a save existed but could not be used; the garage shows it.
var load_warning := ""
## The race event in progress (heads-up, bracket, 8-wide), or null for a solo run.
var event = null  # RaceEvent (typed once Task 4 adds the class)


func _init() -> void:
	reset_to_stock()


func model() -> CarModel:
	return load(MODEL_PATH)


## Loads the saved build the first time it is called; later calls keep the in-memory build.
func ensure_loaded() -> void:
	if loaded_from_disk:
		return
	loaded_from_disk = true
	load_build()


func reset_to_stock() -> void:
	build = CarBuild.stock(model())


func build_to_dict() -> Dictionary:
	var parts := {}
	for slot in build.parts:
		parts[slot] = build.parts[slot].id
	return {"version": SAVE_VERSION, "model": build.model.id, "parts": parts, "tune": build.tune.to_dict()}


## Replaces the build with `d`; on any problem keeps a stock build and returns false.
func build_from_dict(d) -> bool:
	var loaded := _parse(d)
	if loaded == null:
		reset_to_stock()
		return false
	build = loaded
	return true


func save_build(path := "") -> Error:
	var f := FileAccess.open(path if path != "" else save_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(build_to_dict(), "  "))
	f.close()
	return OK


func load_build(path := "") -> bool:
	var p := path if path != "" else save_path
	if not FileAccess.file_exists(p):
		reset_to_stock()
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(p)) == OK and build_from_dict(json.data):
		load_warning = ""
		return true
	# Keep the unusable file so the next autosave can't destroy it.
	if FileAccess.file_exists(p + ".bad"):
		DirAccess.remove_absolute(p + ".bad")
	DirAccess.rename_absolute(p, p + ".bad")
	load_warning = "Saved build couldn't be loaded - using stock (kept as %s.bad)" % p.get_file()
	reset_to_stock()
	return false


func _parse(d) -> CarBuild:
	if not (d is Dictionary):
		return null
	var version = d.get("version")
	if not (version is float or version is int) or int(version) != SAVE_VERSION:
		return null
	var m := model()
	if not (d.get("model") is String) or d.get("model") != m.id or not (d.get("parts") is Dictionary) or not (d.get("tune") is Dictionary):
		return null
	var b := CarBuild.new()
	b.model = m
	b.tune = Tune.new()
	for slot in d.parts:
		var part := PartCatalog.get_part(str(d.parts[slot]))
		if part == null or part.slot != slot or not part.fits(m.engine_family):
			return null
		b.parts[slot] = part
	for slot in Part.SLOTS:
		if not b.parts.has(slot) and not CarBuild.OPTIONAL_SLOTS.has(slot):
			return null
	for field in Tune.FIELDS:
		if not d.tune.has(field):
			continue
		var v = d.tune[field]
		var current = b.tune.get(field)
		if current is PackedFloat32Array or current is PackedInt32Array:
			if not (v is Array):
				return null
			b.tune.set(field, PackedFloat32Array(v) if current is PackedFloat32Array else PackedInt32Array(v))
		elif current is int:
			if not (v is float or v is int):
				return null
			b.tune.set(field, int(v))
		elif current is float:
			if not (v is float or v is int):
				return null
			b.tune.set(field, float(v))
	b.apply_clamp()
	return b
