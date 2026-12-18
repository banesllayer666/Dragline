class_name CarCatalog
extends RefCounted
## Every car model in res://data/cars/models, cheapest first. all() leaves out the secret one.

const ROOT := "res://data/cars/models"

## Every CarModel.category, in the order the lists show them.
const CATEGORIES: PackedStringArray = ["Classic", "Muscle", "Truck", "Hot hatch", "Sports", "Modern", "Track", "Supercar", "Hypercar"]

## Cars whose data is ready but whose pictures (side, front and rear) aren't drawn yet: not in the game until they are.
## Remove an id when tools/import_* have brought its pictures in (tests/unit/test_car_roster.gd checks every car that is in).
const WAITING_FOR_ART: PackedStringArray = ["brennwald_droschke", "kanzai_bongo", "nordvik_kloss", "vortek_caravan", "vortek_vandal", "nordvik_mus",
	"vortek_drifter", "brennwald_winter", "kanzai_suzume", "brennwald_konsul", "kanzai_tombo", "delorme_mistral", "vortek_shade", "ashdown_rogue",
	"brennwald_baron", "vortek_behemoth", "kanzai_kamakiri", "vortek_longnose", "delorme_tonnerre", "nordvik_storm", "vortek_bellaire", "brennwald_duene"]

static var _models: Array[CarModel] = []
static var _secret: Array[CarModel] = []


static func all() -> Array[CarModel]:
	if _models.is_empty():
		for f in DirAccess.get_files_at(ROOT):
			var file := f.trim_suffix(".remap")
			if file.ends_with(".tres"):
				var m := load(ROOT.path_join(file)) as CarModel
				if m != null and not WAITING_FOR_ART.has(m.id):
					(_secret if m.secret else _models).append(m)
		_models.sort_custom(func(a: CarModel, b: CarModel): return a.price < b.price)
	return _models


## The models of one category, cheapest first.
static func in_category(category: String) -> Array[CarModel]:
	var out: Array[CarModel] = []
	for m in all():
		if m.category == category:
			out.append(m)
	return out


## The model with that id, or null.
static func get_model(id) -> CarModel:
	for m in all() + _secret:
		if id is String and m.id == id:
			return m
	return null


## The model id for a car's display name (race lanes and online cars carry the name), or the first car's.
static func id_for_name(car_name: String) -> String:
	for m in all() + _secret:
		if m.display_name == car_name:
			return m.id
	return "vortek_stinger_gt"
