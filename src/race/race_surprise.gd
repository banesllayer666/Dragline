class_name RaceSurprise
extends RefCounted
## About one race night in five brings a surprise: the weather or the track changes for every lane alike, or the purse
## grows (careers). Never in friends' races, where the server sets the night.

## The test suite sets it to 0: its races count on standard nights.
static var chance := 0.2

const ALL := {
	"oil": {"text": "Oil on the track! Less grip for everyone"},
	"cold_air": {"text": "A cold wind rolls in: dense air, more power"},
	"heat": {"text": "A hot, sticky night: less power, warm track"},
	"prep": {"text": "The crew just prepped the track: more grip"},
	"purse": {"text": "The promoter doubles tonight's purse!"},
}


## Changes `ev`'s night, or leaves it alone. `c` is the career being played, or null.
static func roll(ev: RaceEvent, c: Career, dice: RandomNumberGenerator) -> void:
	if ev == null or ev.conditions == null or dice.randf() >= chance:
		return
	var can := ALL.keys()
	if c == null or c.night.is_empty():
		can.erase("purse")
	if ev.dial_in:  # everyone has already dialled in for tonight's air and track
		can = ["purse"] if can.has("purse") else []
	if not can.is_empty():
		apply(can[dice.randi_range(0, can.size() - 1)], ev, c)


static func apply(id: String, ev: RaceEvent, c: Career) -> void:
	var cond := Conditions.from_dict(ev.conditions.to_dict())  # tonight's own conditions stay as forecast
	match id:
		"oil":
			cond.grip_mult = 0.88
		"cold_air":
			cond.air_c = maxf(-10.0, cond.air_c - 15.0)
		"heat":
			cond.air_c = minf(45.0, cond.air_c + 12.0)
			cond.track_c = clampf(cond.track_c + 8.0, Conditions.GRIP_BEST_LOW_C, 60.0)
		"prep":
			cond.grip_mult = 1.06
		"purse":
			c.night["mult"] = minf(Career.MULT_MAX, float(c.night.get("mult", 1.0)) * 2.0)
	ev.conditions = cond
	ev.surprise = ALL[id].text
