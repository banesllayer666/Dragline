class_name Starters
extends RefCounted
## The four cars a career can start with: about the same money, each good at something else. The quicker ones have had a
## harder life, the plain ones leave cash in your pocket.

const ALL: Array[Dictionary] = [
	{"id": "vortek_stinger_gt", "km": 40000, "wear": 0.0, "cash": 0, "name": "The muscle car",
		"text": "A big V8 driving the rear wheels. Strong from low revs and easy to find parts for, but it spins its tyres when you are careless."},
	{"id": "brennwald_kurz", "km": 25000, "wear": 0.0, "cash": 1500, "name": "The sensible one",
		"text": "An inline four pulling with the front wheels. Light, hard to break, and cheaper: $1,500 stays in your pocket. The least power of the four."},
	{"id": "kanzai_mame", "km": 170000, "wear": 62.0, "cash": 0, "name": "The lightweight",
		"text": "A little open two-seater with an eager inline four. It leaves the line like nothing else here, but it has seen a lot of road and tops out early."},
	{"id": "brennwald_stark", "km": 200000, "wear": 66.0, "cash": 0, "name": "The tired athlete",
		"text": "A straight six that loves revs. The best engine of the four under all that wear: new parts wake it up, until then it needs looking after."},
]


static func of(id: String) -> Dictionary:
	for s in ALL:
		if s.id == id:
			return s
	return ALL[0]


static func build(id: String) -> CarBuild:
	var s := of(id)
	var b := CarBuild.stock(CarCatalog.get_model(s.id))
	b.km = s.km
	if s.wear > 0.0:
		for slot in b.parts:
			b.wear[slot] = s.wear
	return b


static func look(id: String) -> Livery:
	if id == ALL[0].id:
		return Livery.new()
	var l := Livery.factory({"brennwald_kurz": 12, "kanzai_mame": 5, "brennwald_stark": 4}.get(id, 1), id)
	l.body = {"brennwald_kurz": "e0b020", "kanzai_mame": "2d6ac8", "brennwald_stark": "f0f0f0"}.get(id, l.body)
	l.roof = l.body
	return l
