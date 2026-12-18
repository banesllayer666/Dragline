class_name Legend
extends RefCounted
## New Game+: after the Grand Finals the career starts again and everybody brings a car matched to yours. They are as quick as
## your car can be at its very best tonight, plus the little this driver leaves you. So money doesn't help: only finding your
## car's best tune, and driving it nearly without a fault.

const DIFFICULTY := "legend"
const MONEY := 3000
const WEAR := 1.3
## What a driver leaves you, seconds over a perfect light and a perfect pass: the weakest of the first region, and the strongest of the finals.
const EASIEST := 0.20
const HARDEST := 0.035
const LEAST := 0.02
## Less of it in every further New Game+.
const PER_ROUND := 0.8
## And what nobody can take away from a human: they let go this much later after green than a legend does (AiDriver.LIGHT_REACTION_S
## + the legend's own reaction), so a sharp player in a browser (about 0.23-0.26 s after green) can still win.
const HUMAN_FLOOR_S := 0.06

## The best your car can do, by what the car and the night are: {"build", "et", "nos_from"}.
static var _best := {}
static var _task := -1
static var _key_wanted := ""


static func on() -> bool:
	return Session.career != null and Session.career.difficulty == DIFFICULTY


## Seconds a driver leaves you: less the higher they stand and the further you are.
static func margin(p: AiProfile, region: String, round_no := 1) -> float:
	var far: float = maxi(0, WorldState.ORDER.find(region)) / float(WorldState.ORDER.size() - 1)
	var high := clampf(p.rank / 7.0, 0.0, 1.0) if region != "finals" else clampf(0.4 + p.rank / 12.0, 0.0, 1.0)
	var m := lerpf(lerpf(EASIEST, EASIEST * 0.45, far), lerpf(0.075, HARDEST, far), high)
	return maxf(LEAST, m * pow(PER_ROUND, maxi(0, round_no - 1)))


## The driver as they race in New Game+: hardly a late light, hardly a missed shift.
static func driver(p: AiProfile, nos_from: int) -> AiProfile:
	var d: AiProfile = p.duplicate()
	var t := clampf(p.rank / 7.0, 0.0, 1.0)
	d.reaction_mean_s = lerpf(0.045, 0.03, t)  # 0.215-0.20 s after green: a sharp human, and hardly ever a jumped light
	d.reaction_spread_s = lerpf(0.011, 0.005, t)
	d.shift_error_rpm = lerpf(40.0, 15.0, t)
	d.nos_from_gear = nos_from
	return d


static func _key(b: CarBuild, cond: Conditions, finish_m: float) -> String:
	return str(hash([b.model.id, b.parts.values().map(func(p): return p.id), b.lines, b.faults.map(func(f): return f.id), b.km / 500, int(b.shell / 4.0),
		b.parts.keys().map(func(s): return int(float(b.wear.get(s, 0.0)) / 4.0)), cond.to_dict(), finish_m,
		Array(Tune.ADVANCED).map(func(f): return b.tune.get(f))]))  # the tuner leaves these as you set them


## Works out your car's best in the background, so the race can start at once.
static func prepare(b: CarBuild, cond: Conditions, finish_m: float) -> void:
	var key := _key(b, cond, finish_m)
	if _best.has(key) or _key_wanted == key:
		return
	_finish()
	_key_wanted = key
	Chassis.know_all()
	var copy := CarSave.twin(b)
	var night := Conditions.from_dict(cond.to_dict())
	_task = WorkerThreadPool.add_task(func(): _work(key, copy, night, finish_m))


static func _work(key: String, b: CarBuild, cond: Conditions, finish_m: float) -> void:
	var t := Tuner.best(b, finish_m, cond, 1 if Web.on() else 2)  # a browser has no background: it waits
	b.tune = t.tune
	_best[key] = {"build": b, "et": float(t.et), "nos_from": int(t.nos_from)}


static func _finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_key_wanted = ""


## Your car's best pass tonight: {"build", "et", "nos_from"}. Waits for it when it isn't known yet.
static func best(b: CarBuild, cond: Conditions, finish_m: float) -> Dictionary:
	prepare(b, cond, finish_m)
	_finish()
	if _best.size() > 60:
		var last: Dictionary = _best[_key(b, cond, finish_m)]
		_best.clear()
		_best[_key(b, cond, finish_m)] = last
	return _best[_key(b, cond, finish_m)]


## A rival with a car that runs your car's best time plus what they leave you.
static func entrant(p: AiProfile, region: String, round_no: int, b: CarBuild, cond: Conditions, finish_m: float) -> Dictionary:
	var mine := best(b, cond, finish_m)
	var who := driver(p, mine.nos_from)
	var want: float = float(mine.et) + margin(p, region, round_no) + HUMAN_FLOOR_S - who.reaction_mean_s
	var car := CarSave.twin(mine.build)
	var lo := 0.55
	var hi := 1.0  # more power than the best tune asks for only spins the tyres
	for i in 9:
		car.power_tweak = (lo + hi) / 2.0
		if Tuner.steady_et(cond.apply(car.to_spec()), finish_m, mine.nos_from) > want:
			lo = car.power_tweak
		else:
			hi = car.power_tweak
	return {"name": p.display_name, "is_human": false, "profile": who, "build": car}
