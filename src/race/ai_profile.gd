class_name AiProfile
extends Resource
## A computer driver: how they drive (stats) and what they drive (parts + boost on the stock model).
## reaction_mean_s is when they release the transbrake relative to green: the car needs ~0.28 s to
## roll out of the beam, so good drivers release *before* green (negative values). Releasing more
## than ~0.28 s early is a red light.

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


func build() -> CarBuild:
	var b := CarBuild.stock(load(MODEL))
	for pid in parts:
		var p := PartCatalog.get_part(pid)
		if p != null:
			b.install(p)
	b.tune.boost_psi = boost_psi
	b.apply_clamp()
	return b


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


static func get_profile(pid: String) -> AiProfile:
	for p in all():
		if p.id == pid:
			return p
	return null
