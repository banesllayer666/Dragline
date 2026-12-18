class_name Places
extends RefCounted
## The world outside the race: each place is a picture with things in it. A thing has a name, a line about it, where it is
## on the 480×270 picture, and what it does: {"go": place} or {"open": window, "page": page of it}.

const START := "garage"
## Nobody is there after midnight.
const SHUT_AT_NIGHT: PackedStringArray = ["junkyard", "car_lot", "dealership", "speed_shop"]

## `career`: only there in a career. `exits`: signs along the bottom that lead somewhere else.
const ALL := {
	"town": {"title": "Town", "art": "places/town", "things": [
		{"id": "junkyard", "name": "Junkyard", "hint": "Wrecks and parts as found", "at": Rect2(24, 24, 132, 62), "go": "junkyard", "career": true},
		{"id": "car_lot", "name": "Used cars", "hint": "Cheap, with a history", "at": Rect2(186, 24, 118, 54), "go": "car_lot", "career": true},
		{"id": "dealership", "name": "Dealership", "hint": "New cars, with a warranty", "at": Rect2(352, 24, 94, 66), "go": "dealership", "career": true},
		{"id": "garage", "name": "Your garage", "hint": "Home", "at": Rect2(98, 80, 114, 84), "go": "garage"},
		{"id": "diner", "name": "Diner", "hint": "Jobs, dares and people", "at": Rect2(302, 98, 88, 58), "go": "diner", "career": true},
		{"id": "speed_shop", "name": "Speed shop", "hint": "Tools, and parts right now", "at": Rect2(62, 186, 98, 60), "go": "speed_shop", "career": true},
		{"id": "meet", "name": "Tonight's meet", "hint": "Everyone who races is there", "at": Rect2(286, 166, 188, 88), "go": "meet"},
		{"id": "highway", "name": "Highway", "hint": "To another region", "at": Rect2(0, 128, 46, 40), "open": "travel", "career": true},
		{"id": "under", "name": "Storm drain", "hint": "Three knocks. Say nothing", "at": Rect2(192, 160, 92, 46), "go": "under", "career": true},
	], "exits": [{"name": "Let time pass", "open": "wait", "career": true}, {"name": "Another time of day", "do": "next_phase", "sandbox": true}]},
	"under": {"title": "The Undermarket", "art": "places/under", "people": [{"id": "seller", "at": Vector2(136, 226), "scale": 2.4}, {"id": "welder", "at": Vector2(42, 214), "scale": 2.15}, {"id": "bouncer", "at": Vector2(346, 226), "scale": 2.5, "left": true}], "things": [
		{"id": "stall", "name": "Under the counter", "hint": "Parts no shop would sell you", "at": Rect2(6, 60, 150, 130), "open": "market", "page": "parts"},
		{"id": "fixer", "name": "The Fixer", "hint": "Trouble with the police goes away", "at": Rect2(322, 70, 80, 120), "open": "market", "page": "fixer"},
		{"id": "special", "name": "Tonight's special", "hint": "One big race a night", "at": Rect2(410, 66, 66, 100), "open": "race"},
	], "exits": [{"name": "Who is down here", "go": "meet"}, {"name": "Up to the street", "go": "town"}]},
	"garage": {"title": "Your garage", "art": "places/garage", "things": [
		{"id": "storage", "name": "Spare parts", "hint": "What you own and haven't fitted", "at": Rect2(2, 72, 62, 118), "open": "shop", "page": "storage", "career": true},
		{"id": "tune", "name": "Tune", "hint": "Adjust engine, gears and shocks", "at": Rect2(67, 82, 78, 50), "open": "tune"},
		{"id": "parts", "name": "Fit parts", "hint": "Take parts off and put them on", "at": Rect2(64, 136, 98, 54), "open": "parts"},
		{"id": "style", "name": "Paint and body", "hint": "How the car and you look", "at": Rect2(300, 79, 58, 110), "open": "style"},
		{"id": "dyno", "name": "Dyno", "hint": "Measure the engine", "at": Rect2(364, 100, 45, 90), "open": "dyno"},
		{"id": "service", "name": "Service", "hint": "Wear, faults and repairs", "at": Rect2(409, 90, 50, 100), "open": "service"},
		{"id": "list", "name": "The List", "hint": "", "at": Rect2(239, 66, 40, 47), "open": "list", "career": true},
		{"id": "lot", "name": "Next door", "hint": "The empty lot beside the garage", "at": Rect2(146, 76, 48, 58), "open": "lot", "career": true},
	], "exits": [{"name": "Out to town", "go": "town"}, {"name": "Test drive", "open": "testdrive"}, {"name": "Your cars", "open": "car", "page": "garage", "career": true}, {"name": "Choose a car", "open": "car", "page": "pick", "sandbox": true},
		{"name": "Customers' cars", "open": "jobs", "page": "bay", "career": true}, {"name": "Office", "go": "office"}, {"name": "End the day", "do": "rest", "career": true}]},
	"office": {"title": "Office", "art": "places/office", "things": [
		{"id": "computer", "name": "Computer", "hint": "Order parts, bank, statistics", "at": Rect2(140, 44, 208, 160), "open": "computer"},
		{"id": "papers", "name": "Bills and papers", "hint": "Money, bills and this week", "at": Rect2(356, 14, 114, 152), "open": "career", "career": true},
		{"id": "toy", "name": "Race with friends", "hint": "Online, or host here", "at": Rect2(374, 206, 80, 46), "open": "friends"},
	], "exits": [{"name": "Back to the garage", "go": "garage"}]},
	"junkyard": {"title": "Junkyard", "art": "places/junkyard", "people": [{"id": "crowd_11", "at": Vector2(92, 244), "scale": 2.5}], "things": [
		{"id": "piles", "name": "Parts piles", "hint": "Cheapest, sold as found", "at": Rect2(0, 60, 62, 150), "open": "shop", "page": "junk"},
		{"id": "shack", "name": "The shack", "hint": "Sell one of your cars", "at": Rect2(70, 94, 60, 64), "open": "car", "page": "garage"},
	], "exits": [{"name": "Back to town", "go": "town"}]},
	"car_lot": {"title": "Used cars", "art": "places/car_lot", "people": [{"id": "crowd_7", "at": Vector2(58, 244), "scale": 2.5}], "things": [
		{"id": "trailer", "name": "Sales office", "hint": "Sell one of your cars", "at": Rect2(28, 104, 120, 74), "open": "car", "page": "garage"},
	], "exits": [{"name": "Back to town", "go": "town"}]},
	"dealership": {"title": "Dealership", "art": "places/dealership", "people": [{"id": "crowd_15", "at": Vector2(92, 246), "scale": 2.5}], "things": [
		{"id": "desk", "name": "Price list", "hint": "Every model, and what it does", "at": Rect2(28, 138, 84, 58), "open": "car", "page": "new"},
	], "exits": [{"name": "Back to town", "go": "town"}]},
	"speed_shop": {"title": "Speed shop", "art": "places/speed_shop", "people": [{"id": "crowd_4", "at": Vector2(196, 238), "scale": 2.7, "left": true}, {"id": "crowd_13", "at": Vector2(404, 226), "scale": 2.3, "left": true}], "things": [
		{"id": "counter", "name": "New parts", "hint": "In your hands today", "at": Rect2(0, 114, 170, 46), "open": "shop", "page": "new"},
		{"id": "shelves", "name": "Used parts", "hint": "Half the price, some wear", "at": Rect2(0, 40, 168, 70), "open": "shop", "page": "used"},
		{"id": "lift", "name": "Car lift", "tool": "lift", "hint": "", "at": Rect2(204, 40, 86, 118), "open": "shop", "page": "tools"},
		{"id": "hoist", "name": "Engine hoist", "tool": "engine_hoist", "hint": "", "at": Rect2(296, 84, 42, 74), "open": "shop", "page": "tools"},
		{"id": "welder", "name": "Welder", "tool": "welder", "hint": "", "at": Rect2(338, 100, 36, 58), "open": "shop", "page": "tools"},
		{"id": "dyno", "name": "Dyno", "tool": "dyno", "hint": "", "at": Rect2(376, 102, 48, 52), "open": "shop", "page": "tools"},
		{"id": "space", "name": "Garage space", "hint": "Room for more cars", "at": Rect2(430, 76, 50, 84), "open": "shop", "page": "tools"},
	], "exits": [{"name": "Back to town", "go": "town"}]},
	"diner": {"title": "Diner", "art": "places/diner", "people": [{"id": "crowd_10", "at": Vector2(283, 190), "scale": 1.6, "left": true}, {"id": "crowd_2", "at": Vector2(252, 246), "scale": 2.75}], "things": [
		{"id": "board", "name": "Notice board", "hint": "People who need their car fixed", "at": Rect2(6, 26, 112, 200), "open": "jobs", "page": "board"},
		{"id": "sponsors", "name": "Sponsors", "hint": "Money for winning with their name on", "at": Rect2(196, 124, 72, 56), "open": "drivers", "page": "sponsors"},
		{"id": "drivers", "name": "Drivers", "hint": "Someone to race your car", "at": Rect2(128, 160, 112, 80), "open": "drivers", "page": "drivers"},
		{"id": "staff", "name": "Looking for work", "hint": "Hands for your garage", "at": Rect2(296, 120, 92, 110), "open": "drivers", "page": "staff"},
		{"id": "dares", "name": "Challenges", "hint": "Things people dare you to do", "at": Rect2(414, 108, 64, 130), "open": "challenges"},
	], "exits": [{"name": "Road Week", "open": "roadweek", "career": true}, {"name": "Back to town", "go": "town"}]},
	"meet": {"title": "The meet", "art": "", "things": [], "exits": [{"name": "Tonight's events", "open": "race"}, {"name": "Back to town", "go": "town"}, {"name": "Back to the market", "go": "under"}, {"name": "Grudge night", "open": "grudge", "career": true}, {"name": "Home to bed", "do": "home", "career": true}]},
}


## Minutes on the road to each place; nothing is nearer than half an hour. Your office is upstairs.
const TRIP_MIN := 30
const FAR := {"junkyard": 45, "dealership": 40, "car_lot": 35, "under": 40}


## How long the drive is between two places. Through town (the map) counts as nothing: it is where you choose.
static func minutes(from: String, to: String) -> int:
	from = "garage" if from in ["office", "town", ""] else from
	to = "garage" if to == "office" else to
	if to == "town" or from == to:
		return 0
	return maxi(TRIP_MIN, maxi(FAR.get(from, TRIP_MIN), FAR.get(to, TRIP_MIN)))


## Whether something is there in this mode.
static func there(thing: Dictionary, career: bool) -> bool:
	return not (thing.get("career", false) and not career) and not (thing.get("sandbox", false) and career)


## The place's picture at this time of day ("garage_day"), or the one it has.
static func art(place: String, phase := "night") -> Texture2D:
	var file: String = ALL[place].art
	if file == "":
		return null
	var now := ArtLibrary._cached("res://art/%s_%s.png" % [file, phase])
	return now if now != null else ArtLibrary._cached("res://art/%s.png" % file)
