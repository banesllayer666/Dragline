extends Node
## Autoload "Session": the player's car build and last run, shared by the garage and race scenes.
## The build is saved as versioned JSON; anything invalid on load falls back to the stock build.

const SAVE_VERSION := 3
const CAREER_SAVE := "user://career.json"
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
var event: RaceEvent = null
## Garage work done so far (diagnosis tests, replacements); charged once the career exists.
var workshop_money := 0
var workshop_hours := 0.0
## Tonight's weather and track (standard until the player rolls a night).
var conditions := Conditions.standard()
## How your car and your driver look.
var livery := Livery.new()
var driver_look := DriverLook.new()
## The career being played, or null in the sandbox garage.
var career: Career = null
## Contracted driver sent to race your car ("" = you drive).
var driver_id := ""
## Passes run on tonight's career test night (3 allowed).
var test_passes := 0
## Venue picked on the RACE tab ("" = the first one available); kept while scenes change.
var venue_id := ""
## What the last settled race night paid ("" when shown); the garage shows it.
var last_night_message := ""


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


## Wear and maybe a new fault after one of the player's runs (only runs that left the line), then save.
## Returns the new fault id or "".
## Pays for garage work: in a career from its money and today's hours (check can_work first);
## in the sandbox it only adds to the running totals. Saves.
func charge(money: int, hours: float, what := "Workshop", spanning := false) -> void:
	if career != null:
		if money > 0:
			career.spend(money, what)
		if hours > 0.0:
			if spanning:
				career.use_hours_spanning(hours)
			else:
				career.use_hours(hours)
	else:
		workshop_money += money
		workshop_hours += hours
	save_build()


## "" when the work can be done now, else why not (career only; the sandbox has no limits).
## `spanning`: long work may run into tomorrow, it only needs some hours left today.
func can_work(hours: float, money := 0, spanning := false) -> String:
	if career == null:
		return ""
	if career.over:
		return "Career over"
	if (spanning and hours > 0.0 and career.hours_left <= 0.0) or (not spanning and hours > career.hours_left + 1e-6):
		return "Not enough hours left today"
	if money > career.money:
		return "Not enough money"
	return ""


## Tonight's weather: the career's forecast, or the sandbox night.
func tonight() -> Conditions:
	return career.conditions if career != null else conditions


## Ends a career race night once: prize money by the human's real result (an eliminated player
## still gets their place: the AI-only rest of the event is run now), then the day ends and it saves.
## Returns {"kind", "pay"}, or {} when no night is pending.
func settle_career_night() -> Dictionary:
	if career == null or career.night.is_empty() or not career.pending_raid.is_empty():
		return {}
	var place := 0
	var field := 1
	if event != null:
		if not event.is_done() and not event.human_alive():
			event.pending_human_race()
		place = event.human_place()
		field = event.entrants.size()
	var kind: String = career.night.kind
	var wins := event.human_race_wins if event != null else 0
	var broke := event.human_broke if event != null else false
	var drv := event.driver_id if event != null else ""
	var pay := career.finish_night(place, field, wins, broke, drv)
	last_night_message = "Night over (%s): %s" % [kind.replace("_", "-"), "won " + Career.fmt_money(pay) if pay > 0 else "no prize money"]
	save_build()
	return {"kind": kind, "pay": pay}


## A new career: fresh stock car, paint and driver, its own save file.
func start_career(difficulty: String, seed := -1) -> void:
	livery = Livery.new()
	driver_look = DriverLook.new()
	venue_id = ""
	driver_id = ""
	career = Career.create(difficulty, seed if seed >= 0 else Time.get_ticks_usec())
	reset_to_stock()
	workshop_money = 0
	workshop_hours = 0.0
	event = null
	save_path = CAREER_SAVE
	loaded_from_disk = true
	save_build()


func career_exists() -> bool:
	return FileAccess.file_exists(CAREER_SAVE)


## The saved career without loading it (null if missing or damaged).
func peek_career() -> Career:
	if not career_exists():
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(CAREER_SAVE)) != OK or not (json.data is Dictionary):
		return null
	return Career.from_dict(json.data.get("career"))


## Loads the career save; false (and no career) if it is missing or damaged.
func load_career() -> bool:
	venue_id = ""
	driver_id = ""
	career = null
	if not career_exists():
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(CAREER_SAVE)) != OK or not (json.data is Dictionary):
		return false
	var c := Career.from_dict(json.data.get("career"))
	if c == null or not build_from_dict(json.data):
		reset_to_stock()
		return false
	career = c
	event = null
	save_path = CAREER_SAVE
	loaded_from_disk = true
	return true


## The free sandbox garage (its own save).
func enter_sandbox() -> void:
	venue_id = ""
	driver_id = ""
	career = null
	event = null
	save_path = DEFAULT_SAVE
	loaded_from_disk = false
	ensure_loaded()


func after_run(run: DragRun, seed := -1) -> String:
	if run == null or run.timeslip == null or not run.timeslip.has_left():
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed if seed >= 0 else Time.get_ticks_usec()
	var id := FaultModel.after_run(build, run.data_log, rng)
	save_build()
	return id


func reset_to_stock() -> void:
	build = CarBuild.stock(model())


func build_to_dict() -> Dictionary:
	var parts := {}
	for slot in build.parts:
		parts[slot] = build.parts[slot].id
	var faults := []
	for f in build.faults:
		faults.append({"id": f.id, "diagnosed": f.diagnosed, "at_m": f.at_m})
	var d := {"version": SAVE_VERSION, "model": build.model.id, "parts": parts, "tune": build.tune.to_dict(),
		"wear": build.wear.duplicate(), "faults": faults,
		"workshop": {"money": workshop_money, "hours": workshop_hours}, "conditions": conditions.to_dict()}
	d["lines"] = build.lines.duplicate()
	d["livery"] = livery.to_dict()
	d["driver"] = driver_look.to_dict()
	if career != null:
		d["career"] = career.to_dict()
	return d


## Replaces the build with `d`; on any problem keeps a stock build and returns false.
func build_from_dict(d) -> bool:
	var loaded := _parse(d)
	if loaded == null:
		reset_to_stock()
		return false
	build = loaded
	livery = Livery.from_dict(d.get("livery"))
	driver_look = DriverLook.from_dict(d.get("driver"))
	var c := Conditions.from_dict(d.get("conditions"))
	conditions = c if c != null else Conditions.standard()
	var w = d.get("workshop")
	workshop_money = 0
	workshop_hours = 0.0
	if w is Dictionary:
		if (w.get("money") is float or w.get("money") is int) and is_finite(float(w.money)):
			workshop_money = maxi(0, int(w.money))
		if (w.get("hours") is float or w.get("hours") is int) and is_finite(float(w.hours)):
			workshop_hours = maxf(0.0, float(w.hours))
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
	# Version 1 had no wear, faults or workshop totals; it loads with none.
	if not (version is float or version is int) or int(version) < 1 or int(version) > SAVE_VERSION:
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
	if d.get("lines") is Dictionary:
		for slot in d.lines:
			if b.parts.has(slot):
				b.set_line(slot, d.lines[slot])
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
	_parse_wear_and_faults(b, d)
	b.apply_clamp()
	return b


## Wear clamped to 0..100 for fitted slots; faults kept only if known (where clamped to the strip).
func _parse_wear_and_faults(b: CarBuild, d: Dictionary) -> void:
	var w = d.get("wear")
	if w is Dictionary:
		for slot in w:
			var v = w[slot]
			if b.parts.has(slot) and (v is float or v is int) and is_finite(float(v)):
				b.wear[slot] = clampf(float(v), 0.0, 100.0)
	var fl = d.get("faults")
	if not (fl is Array):
		return
	for f in fl:
		if not (f is Dictionary) or not (f.get("id") is String) or FaultCatalog.get_fault(f.id) == null:
			continue
		var at = f.get("at_m")
		var at_m := clampf(float(at), 0.0, Timeslip.QUARTER_M) if (at is float or at is int) and is_finite(float(at)) else Timeslip.QUARTER_M * 0.5
		b.add_fault(f.id, at_m)
		b.faults[-1].diagnosed = f.get("diagnosed") is bool and f.diagnosed
