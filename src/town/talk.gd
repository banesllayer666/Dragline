class_name Talk
extends RefCounted
## What people say when you talk to them: their own lines, and what is true right now (the weather, your car, who is still
## to beat, what is cheap). The next time they say the next thing.

const NAMES := {"crowd_11": "Rusty, the junkman", "crowd_7": "Al from the car lot", "crowd_15": "Lindqvist, sales", "crowd_13": "An old racer", "crowd_4": "Bea, behind the counter", "crowd_10": "A trucker", "crowd_2": "Nadia, a regular",
	"seller": "The seller", "welder": "The welder", "bouncer": "The doorman", "you": "You"}
const LINES := {
	"crowd_11": ["Everything here ran once. Most of it could again.", "Half of it has a fault you can't see. That's why it's cheap.", "Look at the wear before you buy. A part at 80 percent is scrap with a price.",
		"Come by in the morning. The good stuff is gone by noon.", "I'll take a car off your hands. Don't expect a dealer's price."],
	"crowd_7": ["One careful owner. Well, one owner.", "Pay for the inspection. Fifty dollars now beats a gearbox later.", "Low mileage costs more and breaks less. Simple as that.", "That one? Runs like a dream. The kind where you fall."],
	"crowd_15": ["Everything here comes with a warranty.", "A new car makes full power and wears slower. You pay for that.", "The turntable takes requests. Use the buttons below."],
	"crowd_4": ["No lift? Then a clutch takes you a day and a half. With one, a couple of hours.", "Buy the tool you'll use most. It pays for itself in time.", "Good tyres first. Power you can't put down is just noise.",
		"A dearer brand wears slower. The racing line is quick and doesn't last.", "Ordered on the computer it's cheaper, but it comes tomorrow."],
	"crowd_13": ["I ran eleven flat in seventy-nine. On street tyres. Nobody believes it.", "Don't chase the other car. Drive your own lane.", "You win or lose it before the first gear change.", "Two things win races: a good launch and a car that gets to the end.", "Cold night, dense air: more power. Cold road: less grip. Think about that."],
	"crowd_10": ["I haul everything up this road. You're all slower than you think.", "Coffee's bad. Pie's good.", "Saw a black car on the highway once, no lights, no plates. Gone before I could blink."],
	"crowd_2": ["The notice board pays the rent. Racing pays for the fun.", "Beat everybody here and the next town opens. That's how it goes.", "If they dare you to do something, there's money in it.", "Sponsors only count wins. Put the sticker on first."],
	"seller": ["You didn't see me. I didn't see you.", "No receipts. No returns.", "These don't wear like normal parts. They don't last like them either."],
	"welder": ["Mind your eyes.", "Papers? I make the plates, not the papers."],
	"bouncer": ["Three knocks next time.", "The special runs once a night. Don't be late.", "You're new down here. Keep your hands where I can see them."],
}
## What anybody at the meet might say.
const ONLOOKERS: PackedStringArray = ["Nice car. Is it quick, or just loud?", "I put ten dollars on you. Don't make me walk home.", "The trick is the launch. Everyone looks at the top end.", "Did you warm the tyres? You should warm the tyres.",
	"I come for the sound.", "Last week somebody lost their car here. Pink slips.", "They say there's a place under the storm drain.", "My cousin has the same one. Slower, though.", "Watch the lights, not the other car.",
	"Shift when the red lamp comes on. Not before, not after."]


static func title(id: String) -> String:
	var p := AiProfile.get_profile(id)
	return p.display_name if p != null else NAMES.get(id, "Somebody watching")


## The `n`-th thing somebody says (it goes round).
static func line(id: String, n: int) -> String:
	if id == "you":
		return you(n)
	var all: Array = Array(LINES.get(id, []))
	if all.is_empty():
		all = Array(ONLOOKERS)
		all.append_array(_tonight())
		return all[absi(hash(id) + n) % all.size()]
	if id == "crowd_2":
		all = _tonight() + all
	elif id in ["crowd_10", "crowd_4"]:
		all = all + _tonight()
	return all[n % all.size()]


## What somebody who knows things could tell you today.
static func _tonight() -> Array:
	var out := []
	var c := Session.career
	if c == null:
		return out
	if Session.tonight() != null and Session.tonight().wet:
		out.append("It'll be wet tonight. Soft launch, or you go nowhere.")
	var region := WorldData.region(c.world.region)
	if region != null:
		for v in WorldData.venues_in(region.id):
			var left: Array = c.world.present_at(v.id).filter(func(id): return not c.world.has_beaten(id))
			if not left.is_empty():
				var p := AiProfile.get_profile(left[0])
				out.append("%s is still unbeaten at %s. Drives a %s." % [p.display_name, v.display_name, CarCatalog.get_model(p.car_id()).display_name])
				break
	if c.days_to_bills() <= 1:
		out.append("Rent day is close. Got the money?")
	return out


## What you think to yourself in the garage.
static func you(n: int) -> String:
	var b := Session.build
	var out: Array[String] = []
	var worst := ""
	for slot in b.wear:
		if b.parts.has(slot) and (worst == "" or float(b.wear[slot]) > float(b.wear[worst])):
			worst = slot
	if worst != "" and float(b.wear[worst]) > 45.0:
		out.append("The %s won't last much longer. I should look at Service." % PartText.slot(worst).to_lower())
	if b.faults.any(func(f): return f.diagnosed):
		out.append("Something is broken. It won't fix itself.")
	if Session.career != null:
		var c := Session.career
		if not c.midnight:
			out.append("%.1f hours of work left today, then midnight and the races." % c.hours_left)
		if not c.has_tool("lift"):
			out.append("A car lift would save me days. $2,500 in the speed shop.")
	out.append("I know every bolt of this %s." % b.model.display_name)
	out.append("One more tenth. There's always one more tenth.")
	return out[n % out.size()]
