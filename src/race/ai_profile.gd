class_name AiProfile
extends Resource
## A computer driver: how they drive (stats) and what they drive (parts + boost on the stock model).
## reaction_mean_s is how much slower than a sharp reaction to green they are, in seconds
## (AiDriver.LIGHT_REACTION_S after green); a negative draw is a guess and jumps the light.

const ROOT := "res://data/drivers"
const MODEL := "res://data/cars/models/vortek_stinger_gt.tres"

@export var id: String = ""
@export var display_name: String = ""
@export var reaction_mean_s: float = 0.0
@export var reaction_spread_s: float = 0.05
## Standard deviation of the shift point around the shift light, in rpm.
@export var shift_error_rpm: float = 200.0
## 0 = doesn't use NOS.
@export var nos_from_gear: int = 0
@export var parts: PackedStringArray = PackedStringArray()
@export var boost_psi: float = 0.0
## 1 (rookie) .. 5 (champion), for display.
@export var skill: int = 1
## Home region ("" = Harlan County, the first region) and a line about them.
@export var region: String = ""
@export var personality: String = ""
## Strength order within the region (higher = stronger): ladders and the finals use it.
@export var rank: int = 0
## Can be signed by a mechanic, and their weekly salary.
@export var hireable: bool = false
@export var salary: int = 0
## Power against what their parts make, so that they run their place's time (tools/gen_drivers.gd), and the same in the Grand Finals.
@export var tweak: float = 1.0
@export var tweak_finals: float = 1.0
## How they set their car up (0 = as it comes).
@export var launch_rpm: float = 0.0
@export var final_drive: float = 0.0
## The car they turn up in (a model id; "" = Stinger GT). It is what you see and win: their race pace stays
## the tuned Stinger's, so the ladders keep their balance.
@export var car: String = ""
## Optional hand-made livery (Livery.to_dict()); empty = generated from the id.
@export var livery: Dictionary = {}


## Their signature look: the livery override if set, else one made from their id (stable).
func look() -> Livery:
	return Livery.from_dict(livery) if not livery.is_empty() else Livery.random_for(id.hash())


func car_id() -> String:
	return car if CarCatalog.get_model(car) != null else "vortek_stinger_gt"


## The tyres they run (a part id, "" = what their car came on).
func tyres() -> String:
	return part_in("tyres")


## The wheels on its car (a part id), or "" for the ones it came with.
func wheels() -> String:
	return part_in("wheels")


func part_in(slot: String) -> String:
	for id in parts:
		var p := PartCatalog.get_part(id)
		if p != null and p.slot == slot:
			return id
	return ""


func build() -> CarBuild:
	var b := _built(load(MODEL))
	b.power_tweak = tweak
	return b


## The car they hand over when they lose it: the model they drive, with their parts.
func own_car() -> CarBuild:
	var b := _built(CarCatalog.get_model(car_id()))
	b.knock_free = false
	b.tune.fuel = Fuel.needed(b)  # it comes as they ran it
	return b


func _built(model: CarModel) -> CarBuild:
	var b := CarBuild.stock(model)
	b.knock_free = true  # they have raced it for years: it is on the fuel it needs, and their power is set to match their place
	for pid in parts:
		var p := PartCatalog.equivalent(PartCatalog.get_part(pid), model)
		if p != null:
			b.install(p)
	b.tune.boost_psi = boost_psi
	if launch_rpm > 0.0:
		b.tune.launch_rpm = launch_rpm
		b.tune.final_drive = final_drive
	b.apply_clamp()
	var key := hash([model.id, parts, boost_psi, launch_rpm, final_drive])
	if not _frames.has(key):
		_frames[key] = Chassis.needed(b)  # whoever has that much torque has the chassis for it
	if _frames[key] != "":
		b.install(PartCatalog.get_part(_frames[key]))
	return b


## Which chassis part each car of a rival needs, once worked out.
static var _frames := {}


static func all() -> Array[AiProfile]:
	var out: Array[AiProfile] = []
	var dir := DirAccess.open(ROOT)
	if dir == null:
		return out
	for f in dir.get_files():
		var file := f.trim_suffix(".remap")
		if file.ends_with(".tres"):
			var p = load(ROOT.path_join(file))
			if p is AiProfile:
				out.append(p)
	out.sort_custom(func(a: AiProfile, b: AiProfile): return a.skill < b.skill or (a.skill == b.skill and a.id < b.id))
	return out


## A region's drivers, weakest first. Harlan County's are the original eight (all()).
static func for_region(region_id: String) -> Array[AiProfile]:
	var out: Array[AiProfile] = []
	if region_id == "" or region_id == "harlan":
		out = all()
		out.sort_custom(func(a: AiProfile, b: AiProfile): return a.rank < b.rank or (a.rank == b.rank and a.id < b.id))
		return out
	var dir := DirAccess.open(ROOT.path_join(region_id))
	if dir == null:
		return out
	for f in dir.get_files():
		var file := f.trim_suffix(".remap")
		if file.ends_with(".tres"):
			var p = load(ROOT.path_join(region_id).path_join(file))
			if p is AiProfile:
				out.append(p)
	out.sort_custom(func(a: AiProfile, b: AiProfile): return a.rank < b.rank or (a.rank == b.rank and a.id < b.id))
	return out


## The Grand Finals field: each region's strongest driver, then the strongest of the rest (7 in all).
static func finals_field() -> Array[AiProfile]:
	var out: Array[AiProfile] = []
	for p in _finalists():
		var q: AiProfile = p.duplicate()  # they come with everything they have
		q.tweak = p.tweak_finals
		out.append(q)
	return out


static func _finalists() -> Array[AiProfile]:
	var out: Array[AiProfile] = []
	var rest: Array[AiProfile] = []
	for rid in WorldState.LADDER_REGIONS:
		var list := for_region(rid)
		if list.is_empty():
			continue
		out.append(list[-1])
		var others := list.slice(0, list.size() - 1)
		others.reverse()
		var merged: Array[AiProfile] = []
		merged.append_array(others)
		merged.append_array(rest)
		rest = merged  # later regions first, strongest first within a region
	for p in rest:
		if out.size() < 7:
			out.append(p)
	return out


## Any driver by id, in any region.
static func find(pid: String) -> AiProfile:
	if _by_id.is_empty():
		for rid in WorldState.LADDER_REGIONS + PackedStringArray([WorldState.HIDDEN]):
			for p in for_region(rid):
				_by_id[p.id] = p
	return _by_id.get(pid)


static var _by_id := {}


static func get_profile(pid: String) -> AiProfile:
	return find(pid)
