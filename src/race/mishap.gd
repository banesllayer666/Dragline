class_name Mishap
extends RefCounted
## Breakdowns and surprises: how likely each is for a car as it stands here, the dice before a run, what is left of it afterwards
## and what to say about it. What happens during the run is in Trouble; this never touches the simulation.
## Fair by these rules: at most one a run, none in the lesson or the first two races of a career, and none that nobody could have
## seen coming: worn parts, hard use and bad settings raise the chance, and sign_of() says so after the run before.

## The test suite switches them off; its own tests switch them on.
static var enabled := true
## The next run of yours gets this one: {"kind", "at_m", "strength"}. For tests and tools/preview.gd.
static var next := {}

const KEYS := {Trouble.TYRE: "tyre", Trouble.ENGINE: "engine", Trouble.STUCK: "stuck", Trouble.TURBO: "turbo", Trouble.PLUG: "plug",
	Trouble.NO_START: "no_start", Trouble.CLUTCH: "clutch", Trouble.AXLE: "axle"}
## Extra risk that only counts if the run is driven so: tyres overheated at the start, revs on the limiter.
const IF_HOT := "hot"
const IF_REVVED := "revs"
## The part that goes, or gives it away.
const SLOTS := {"tyre": "tyres", "engine": "short_block", "stuck": "gearbox", "turbo": "power_adder", "plug": "ignition", "no_start": "ignition", "clutch": "clutch", "axle": "differential"}

## What can only go once, and the fault it leaves.
const LEFT := {"engine": ENGINE_FAULT, "plug": PLUG_FAULT, "axle": AXLE_FAULT}

## Chance with fresh parts of middling quality, and what a worn-out part adds (it grows with the cube of the wear).
const FRESH := {"tyre": 0.0006, "engine": 0.0005, "stuck": 0.0005, "turbo": 0.0008, "plug": 0.0006, "no_start": 0.0007, "clutch": 0.0006, "axle": 0.0004}
const WORN := {"tyre": 0.02, "engine": 0.012, "stuck": 0.012, "turbo": 0.014, "plug": 0.009, "no_start": 0.008, "clutch": 0.014, "axle": 0.008}
## Every point of knocking; every point of mixture richer than the engine likes, after the first half; every °C of night below COLD_C.
const PER_KNOCK := 0.008
const PER_RICH := 0.008
const COLD_C := 8.0
const PER_COLD_C := 0.0006
## Gearbox, axle and clutch past what they were made for.
const OVERLOAD := {"stuck": 0.009, "axle": 0.01, "clutch": 0.006}
const OVERLOAD_MOST := 2.0
## A hot engine compartment and launch after launch wear on the clutch.
const PER_LAUNCH := 0.0008
const LAUNCHES_MOST := 10
## Overheated tyres (per °C) and the limiter (per second).
const PER_HOT_C := 0.0012
const PER_LIMITER_S := 0.006
## No single thing is likelier than this, whatever the car is like.
const MOST := 0.12
const MOST_TOGETHER := 0.3

## "Rare" in the settings.
const RARE := 0.3
## A rival's car is well kept.
const RIVAL_CHANCE := 1.0 / 130.0
## One night in 25 there is an animal on the road.
const ANIMAL_CHANCE := 0.04
## Races of a career before anything can go wrong.
const QUIET_RACES := 2
## From here the car gives a sign.
const SIGN_FROM := 0.01
## Below this Service doesn't even mention it.
const TELL_FROM := 0.004

## A worn-out repair for who can't pay the real one: what it costs at most, its hours, and how worn the part stays.
const PATCH_PRICE := 80
const PATCH_HOURS := 10.0
const PATCH_WEAR := 85.0
const PLUGS_PRICE := 10
const PLUGS_HOURS := 0.5
const SPARE_WEAR := 100.0


# --- how likely ---------------------------------------------------------------------------

## The chance of each thing going wrong on the next run of `b`: {"tyre", "engine", ...: 0..1}, only what this car can have.
## `s` = the car as it runs tonight (null: an ordinary night). `o`: "air" (°C), "launches" (runs just before this one), and how it
## is driven: "overheat" (°C over what the tyres like at the start), "limiter_s".
static func chances(b: CarBuild, s: CarSpec = null, o := {}) -> Dictionary:
	var out := _steady(b, s if s != null else b.to_spec(), o)
	var more := _if_abused(b)
	if out.has("tyre"):
		out.tyre = minf(MOST, out.tyre + more[IF_HOT] * clampf(float(o.get("overheat", 0.0)) / Trouble.OVERHEAT_MOST_C, 0.0, 1.0))
	if out.has("engine"):
		out.engine = minf(MOST, out.engine + more[IF_REVVED] * clampf(float(o.get("limiter_s", 0.0)) / Trouble.LIMITER_MOST_S, 0.0, 1.0))
	return out


## Any of them on a run driven sensibly.
static func chance(b: CarBuild, s: CarSpec = null, o := {}) -> float:
	var sum := 0.0
	for c in chances(b, s, o).values():
		sum += c
	return minf(MOST_TOGETHER, sum)


## What the dice need, as it goes to the friends' server: the chances, and those that depend on how it is driven.
static func risk(b: CarBuild, s: CarSpec = null, o := {}) -> Dictionary:
	var out := _steady(b, s if s != null else b.to_spec(), o)
	var more := _if_abused(b)
	out[IF_HOT] = more[IF_HOT]
	if out.has("engine"):
		out[IF_REVVED] = more[IF_REVVED]
	return out


static func _steady(b: CarBuild, s: CarSpec, o: Dictionary) -> Dictionary:
	var out := {}
	var electric := b.model.is_electric()
	for k in SLOTS:
		var slot: String = SLOTS[k]
		if not b.parts.has(slot) or not b.uses(slot) or (electric and k in ["engine", "turbo", "plug", "no_start"]) or (s.gear_count() < 2 and k in ["stuck", "clutch"]):
			continue
		if k == "turbo" and s.boost_psi <= 0.0:
			continue
		if LEFT.has(k) and b.has_fault(LEFT[k]):  # it has gone already
			continue
		out[k] = (float(FRESH[k]) + float(WORN[k]) * pow(clampf(float(b.wear.get(slot, 0.0)) / 100.0, 0.0, 1.0), 3.0)) * _quality(b, slot)
	if out.has("engine"):
		out.engine += PER_KNOCK * Knock.over(s.knock_room)
		if s.nos_hp > 0.0:
			out.engine *= 1.0 + s.nos_hp / maxf(1.0, CarBuild.peak_hp(s))
	if out.has("turbo"):
		var top := float(b.effects().get("boost_max_psi", 0.0))
		out.turbo *= 0.4 + 1.0 * pow(clampf(s.boost_psi / maxf(1.0, top), 0.0, 1.0), 3.0)
	if out.has("plug"):
		out.plug += PER_RICH * maxf(0.0, b.best_afr() - s.afr - 0.5)
	if out.has("no_start"):
		out.no_start += PER_COLD_C * clampf(COLD_C - float(o.get("air", Conditions.STD_AIR_C)), 0.0, 20.0)
		if b.has_fault("ignition_coil"):
			out.no_start *= 3.0
	for k in ["stuck", "axle"]:
		if out.has(k):
			out[k] += float(OVERLOAD[k]) * clampf(Chassis.driveline_load(b, SLOTS[k], s) - 1.0, 0.0, OVERLOAD_MOST) * _quality(b, SLOTS[k])
	if out.has("clutch"):
		out.clutch += float(OVERLOAD.clutch) * clampf(_clutch_load(s) - 1.0, 0.0, OVERLOAD_MOST)
		out.clutch += PER_LAUNCH * (clampi(int(o.get("launches", 0)), 0, LAUNCHES_MOST) + maxf(0.0, s.engine_c - EngineHeat.BEST_HIGH_C) * 0.1)
		if b.has_fault("clutch_slip"):
			out.clutch *= 2.0
	for k in out:
		out[k] = minf(MOST, out[k])
	return out


## What overheated tyres and the limiter can add at most.
static func _if_abused(b: CarBuild) -> Dictionary:
	return {IF_HOT: PER_HOT_C * Trouble.OVERHEAT_MOST_C * _quality(b, "tyres"), IF_REVVED: PER_LIMITER_S * Trouble.LIMITER_MOST_S * _quality(b, "short_block")}


## × for how good the part is, and how old the car.
static func _quality(b: CarBuild, slot: String) -> float:
	if not b.parts.has(slot):
		return 1.0
	return FaultModel.quality_factor(b.parts[slot].quality) * float(PartLine.get_line(b.line_of(slot)).fault) * clampf(CarAge.wear_factor(b.km) / maxf(0.2, b.model.durability), 0.7, 2.0)


## The engine's torque against what the clutch holds.
static func _clutch_load(s: CarSpec) -> float:
	var most := 0.0
	for p in s.torque_curve:
		most = maxf(most, s.engine_torque_at(p.x))
	return most / maxf(1.0, s.clutch_nm)


# --- whether it may happen at all ------------------------------------------------------------

## × every chance: 0 when the player switched them off. Hardcore careers have no such switch.
static func share() -> float:
	if not enabled:
		return 0.0
	return share_of(setting())


static func share_of(setting: int) -> float:
	return [0.0, RARE, 1.0][clampi(setting, 0, 2)]


## The lesson and a beginner's first races go as they should.
static func is_quiet() -> bool:
	return Session.lesson or (Session.career != null and Session.career.round_no == 0 and int(Session.career.records.sums.races) < QUIET_RACES)


# --- the dice ----------------------------------------------------------------------------------

## Rolls one run: puts what goes wrong into `s`, or leaves it as it is. `r` = risk(), `times` = share().
static func roll(s: CarSpec, r: Dictionary, finish_m: float, dice: RandomNumberGenerator, times := 1.0) -> void:
	var sum := 0.0
	for k in KEYS.values() + [IF_HOT, IF_REVVED]:
		sum += float(r.get(k, 0.0))
	if sum > MOST_TOGETHER:
		times *= MOST_TOGETHER / sum
	var at := dice.randf()
	for kind in KEYS:
		var c := float(r.get(KEYS[kind], 0.0)) * times
		if at < c:
			put(s, kind, _where(kind, finish_m, dice), _how_badly(kind, dice))
			return
		at -= c
	for k in [[IF_HOT, Trouble.TYRE], [IF_REVVED, Trouble.ENGINE]]:
		var c := float(r.get(k[0], 0.0)) * times
		if at < c:
			# The further into its share, the worse it has to be driven for it to happen.
			put(s, k[1], _where(k[1], finish_m, dice), minf(0.999, 1.0 - at / c))
			return
		at -= c


static func put(s: CarSpec, kind: int, at_m: float, strength: float) -> void:
	s.mishap = float(kind)
	s.mishap_at_m = snappedf(at_m, 0.1)
	s.mishap_strength = snappedf(strength, 0.001)


## Metres from the start, where each of them shows.
static func _where(kind: int, finish_m: float, dice: RandomNumberGenerator) -> float:
	match kind:
		Trouble.TYRE:
			return finish_m * dice.randf_range(0.5, 0.85)
		Trouble.ENGINE:
			return finish_m * dice.randf_range(0.15, 0.85)
		Trouble.STUCK:
			return finish_m * dice.randf_range(0.03, 0.3)
		Trouble.TURBO:
			return finish_m * dice.randf_range(0.15, 0.6)
		Trouble.CLUTCH:
			return finish_m * dice.randf_range(0.02, 0.25)
		Trouble.AXLE:
			return dice.randf_range(0.3, 2.5)
	return 0.0


static func _how_badly(kind: int, dice: RandomNumberGenerator) -> float:
	return 1.0 if kind in [Trouble.TYRE, Trouble.ENGINE, Trouble.STUCK, Trouble.TURBO, Trouble.AXLE] else dice.randf()


## A fouled plug takes one cylinder: how much that is depends on how many there are.
static func _cylinders(s: CarSpec, model_id: String) -> void:
	if int(s.mishap) == Trouble.PLUG:
		s.mishap_strength = snappedf(1.0 / maxi(1, EngineVoice.cylinders(EngineVoice.layout(model_id))), 0.001)


static func _dice(key: Array) -> RandomNumberGenerator:
	var d := RandomNumberGenerator.new()
	d.seed = hash(key)
	return d


## Your car before a run of its own (test drives, test nights). The same run always gets the same dice, so starting over changes nothing.
## `first`: the first run since you came here. `road`: an animal can walk on it; on a strip it holds up the start.
static func before_run(s: CarSpec, b: CarBuild, finish_m: float, o: Dictionary, first := false, road := false, roofed := false) -> void:
	if _forced(s, b):
		return
	var times := share()
	if times <= 0.0 or is_quiet():
		return
	var c := Session.career
	var key := [c.rng.seed if c != null else 0, c.day if c != null else 0, b.km, b.model.id, b.notebook.size(), roundi(float(b.wear.get("tyres", 0.0)) * 100.0)]
	var dice := _dice(key + ["run"])
	if first and not roofed and dice.randf() < ANIMAL_CHANCE * times:
		_animal(s, finish_m, road, dice)
		return
	roll(s, risk(b, s, o), finish_m, dice, times)
	_cylinders(s, b.model.id)


static func _forced(s: CarSpec, b: CarBuild) -> bool:
	if next.is_empty():
		return false
	put(s, int(next.kind), float(next.get("at_m", 0.0)), float(next.get("strength", 1.0)))
	_cylinders(s, b.model.id)
	next = {}
	return true


static func _animal(s: CarSpec, finish_m: float, road: bool, dice: RandomNumberGenerator) -> void:
	put(s, Trouble.ANIMAL, finish_m * dice.randf_range(0.2, 0.45) if road else -dice.randf_range(1.0, 5.0), dice.randf())


## Every lane of a race of an event: `who` = its entrants' numbers, `specs` = their cars as they run tonight (changed here).
## An animal is there for everybody alike. `launches`: your runs just before this one.
static func before_race(ev: RaceEvent, who: Array, specs: Array[CarSpec], launches := 0) -> void:
	if ev.mishaps > 0.0 and (ev.online or not is_quiet()):  # friends who may not be troubled yet send no risk
		var times := ev.mishaps
		if ev.animal.get("run", -1) == ev.races_run() and who.any(func(i): return ev.entrants[i].is_human):  # set up again (the lanes were chosen)
			for s in specs:
				put(s, Trouble.ANIMAL, ev.animal.at_m, ev.animal.strength)
			return
		if who.any(func(i): return ev.entrants[i].is_human) and not ev.animal_rolled:
			ev.animal_rolled = true
			var dice := _dice([ev.seed, "animal"])
			if ev.animals and dice.randf() < ANIMAL_CHANCE * times:
				_animal(specs[0], ev.finish_m, ev.on_road, dice)
				for s in specs:
					put(s, Trouble.ANIMAL, specs[0].mishap_at_m, specs[0].mishap_strength)
				ev.animal = {"run": ev.races_run(), "at_m": specs[0].mishap_at_m, "strength": specs[0].mishap_strength}
				return
		for k in who.size():
			var e: Dictionary = ev.entrants[who[k]]
			var dice := _dice([ev.seed, ev.races_run(), who[k], "mishap"])
			if e.get("build") == null:  # a friend's: their game worked the chances out
				var theirs: Dictionary = e.get("risk", {})
				roll(specs[k], theirs, ev.finish_m, dice, times)
				if int(specs[k].mishap) == Trouble.PLUG:
					specs[k].mishap_strength = snappedf(1.0 / int(theirs.get("cylinders", 8)), 0.001)
				continue
			var air := ev.conditions.air_c if ev.conditions != null else Conditions.STD_AIR_C
			var r := risk(e.build, specs[k], {"air": air, "launches": launches}) if e.is_human else rival_risk(e.build, specs[k])
			if ev.online:
				r.erase("no_start")  # the server doesn't wait for a computer's car
			roll(specs[k], r, ev.finish_m, dice, times)
			_cylinders(specs[k], e.build.model.id)
	for k in who.size():
		if ev.entrants[who[k]].is_human and ev.entrants[who[k]].get("build") != null:
			_forced(specs[k], ev.entrants[who[k]].build)


## A rival's chances: those of their car, as a whole no higher than a well-kept one's.
static func rival_risk(b: CarBuild, s: CarSpec) -> Dictionary:
	var out := risk(b, s)
	out.erase(IF_HOT)
	out.erase(IF_REVVED)
	var sum := 0.0
	for k in out:
		sum += out[k]
	for k in out:
		out[k] *= RIVAL_CHANCE / maxf(sum, 0.0001)
	return out


## What your game tells the friends' server about the car you bring.
static func mine() -> Dictionary:
	return {} if is_quiet() else risk_of(Session.build)


## The same for any car: for a race for a stake the server works it out itself, from the car that is put up.
static func risk_of(b: CarBuild) -> Dictionary:
	var out := risk(b)
	out["cylinders"] = maxi(1, EngineVoice.cylinders(EngineVoice.layout(b.model.id)))
	return out


## The setting your friends' rooms get.
static func setting() -> int:
	return 2 if Session.career != null and Session.career.difficulty == "hardcore" else Settings.breakdowns


## Chances as they came over the network: only the known ones, in range.
static func clean_risk(d) -> Dictionary:
	var out := {}
	if d is Dictionary:
		for k in KEYS.values() + [IF_HOT, IF_REVVED]:
			if NetProtocol.is_number(d.get(k)):
				out[k] = clampf(float(d[k]), 0.0, MOST * 2.0)
	if d is Dictionary and NetProtocol.is_number(d.get("cylinders")):
		out["cylinders"] = clampi(int(d.cylinders), 1, 16)
	return out


# --- afterwards ----------------------------------------------------------------------------------

const TYRE_FAULT := "burst_tyre"
const ENGINE_FAULT := "blown_engine"
const GEARBOX_FAULT := "broken_gearbox"
const TURBO_FAULT := "dead_turbo"
const PLUG_FAULT := "fouled_plug"
const AXLE_FAULT := "snapped_axle"
## A slipping clutch and a forced gearbox lose this much of their life at once.
const CLUTCH_WEAR := 20.0
const GEARBOX_WEAR := 30.0
const HEADS_TOO := 0.35
const COIL_TOO := 0.35

## What to do about it, on the slip and in the run log.
const DO := {Trouble.TYRE: "Fit new tyres: see Service", Trouble.ENGINE: "The block is ruined: see Service", Trouble.STUCK: "Renew the gearbox: see Service",
	Trouble.TURBO: "Renew the turbo: see Service", Trouble.PLUG: "Clean the plugs: see Service", Trouble.NO_START: "Check the ignition: see Service",
	Trouble.CLUTCH: "The clutch is worn: see Service", Trouble.AXLE: "Renew the axle: see Service"}


## What happened on that run, or Trouble.NONE.
static func of(run: DragRun) -> int:
	return run.car.trouble.kind if run != null and run.car.trouble != null and run.car.trouble.on else Trouble.NONE


## Leaves its mark on the car that had it. Returns what to do about it, or "".
static func after(b: CarBuild, run: DragRun) -> String:
	var kind := of(run)
	if kind == Trouble.NONE:
		return ""
	mark(b, kind, _dice([b.km, run.car.spec.mishap_at_m, run.car.spec.mishap_strength, "after"]))
	return named(DO.get(kind, ""), run.car.spec)


static func mark(b: CarBuild, kind: int, dice: RandomNumberGenerator) -> void:
	match kind:
		Trouble.TYRE:
			b.wear["tyres"] = SPARE_WEAR
			_known(b, TYRE_FAULT)
		Trouble.ENGINE:
			b.wear["short_block"] = 100.0
			_known(b, ENGINE_FAULT)
			if dice.randf() < HEADS_TOO:
				_known(b, "head_gasket")
		Trouble.STUCK:
			_wear_by(b, "gearbox", GEARBOX_WEAR)
			_known(b, GEARBOX_FAULT)
		Trouble.TURBO:
			b.wear["power_adder"] = 100.0
			_known(b, TURBO_FAULT)
		Trouble.PLUG:
			_known(b, PLUG_FAULT)
		Trouble.NO_START:
			if dice.randf() < COIL_TOO:
				b.add_fault("ignition_coil", 100.0)  # a hidden one: Service finds it
		Trouble.CLUTCH:
			_wear_by(b, "clutch", CLUTCH_WEAR)
		Trouble.AXLE:
			b.wear["differential"] = 100.0
			_known(b, AXLE_FAULT)


static func _known(b: CarBuild, id: String) -> void:
	b.add_fault(id, 0.0)
	for f in b.faults:
		if f.id == id:
			f.diagnosed = true


static func _wear_by(b: CarBuild, slot: String, by: float) -> void:
	b.wear[slot] = minf(100.0, float(b.wear.get(slot, 0.0)) + by)


## Why this car can't go anywhere, or "".
static func refusal(b: CarBuild) -> String:
	if b.has_fault(ENGINE_FAULT):
		return "The engine is ruined. Renew the block under Service, or patch it up"
	if b.has_fault(AXLE_FAULT):
		return "The axle is broken. Renew it under Service, or patch it up"
	return ""


## The slots that can be patched up: without them the car stands still.
static func patchable(b: CarBuild) -> Array[String]:
	var out: Array[String] = []
	if b.has_fault(ENGINE_FAULT):
		out.append("short_block")
	if b.has_fault(AXLE_FAULT):
		out.append("differential")
	return out


## What a patch costs somebody with that much money: who has nothing pays nothing, or they could never race again.
static func patch_price(money: int) -> int:
	return clampi(money, 0, PATCH_PRICE)


## Old pieces from the junkyard: it runs again, nearly worn out.
static func patch(b: CarBuild, slot: String) -> void:
	drop_fault(b, ENGINE_FAULT if slot == "short_block" else AXLE_FAULT)
	b.wear[slot] = PATCH_WEAR


static func drop_fault(b: CarBuild, id: String) -> void:
	b.faults = b.faults.filter(func(f): return f.id != id)


static func clean_plugs(b: CarBuild) -> void:
	drop_fault(b, PLUG_FAULT)
	b.plugs = {}


# --- words ----------------------------------------------------------------------------------------

## What the car tells you when something is near, by what is likeliest to go.
const SIGNS := {"tyre": "The tyres are worn thin", "engine": "The engine rattles", "stuck": "The gearbox is whining", "turbo": "The turbo whistles and smokes",
	"plug": "The engine misses a beat at times", "no_start": "It starts slower every time", "clutch": "The clutch smells burnt", "axle": "The axle clunks when you leave"}
const KNOCK_SIGN := "The engine knocks: it may let go"
const SOOT_SIGN := "The plugs are black with soot"
## The same for who looks under Service.
const MAY := {"tyre": "A tyre bursts", "engine": "The engine lets go", "stuck": "The gearbox sticks", "turbo": "The turbo fails", "plug": "A plug fouls",
	"no_start": "It won't start", "clutch": "The clutch slips", "axle": "An axle snaps"}
const BANNERS := {Trouble.TYRE: "A TYRE BURST! Let go of THROTTLE (%s)", Trouble.ENGINE: "The engine let go!", Trouble.STUCK: "Stuck in gear! Keep going", Trouble.TURBO: "The turbo failed! No more boost",
	Trouble.PLUG: "One cylinder is missing: a fouled plug", Trouble.NO_START: "It won't start!", Trouble.CLUTCH: "The clutch slips! Shift up (%s)", Trouble.AXLE: "An axle snapped!"}
const RIVALS := {Trouble.TYRE: "%s burst a tyre!", Trouble.ENGINE: "%s's engine let go!", Trouble.STUCK: "%s is stuck in gear!", Trouble.TURBO: "%s's turbo failed!",
	Trouble.PLUG: "%s is missing a cylinder", Trouble.NO_START: "%s's car won't start. Wait for it", Trouble.CLUTCH: "%s's clutch slips!", Trouble.AXLE: "%s snapped an axle!"}
const LAMPS := {Trouble.TYRE: "TYRE", Trouble.ENGINE: "ENGINE", Trouble.STUCK: "GEARBOX", Trouble.TURBO: "BOOST", Trouble.PLUG: "IGNITION", Trouble.NO_START: "STARTER",
	Trouble.CLUTCH: "CLUTCH", Trouble.AXLE: "AXLE"}


## The likeliest thing to go wrong on the next run, once it is likely enough to say so: {"what", "chance", "text"}, or {}.
static func sign_of(b: CarBuild, s: CarSpec = null) -> Dictionary:
	if s == null:
		s = b.to_spec()
	var all := chances(b, s)
	var best := ""
	for k in all:
		if best == "" or all[k] > all[best]:
			best = k
	if best == "" or all[best] < SIGN_FROM:
		return {}
	var text: String = SIGNS[best]
	if best == "engine" and Knock.over(s.knock_room) > 0.5:
		text = KNOCK_SIGN
	elif best == "plug" and b.best_afr() - s.afr > 0.5:
		text = SOOT_SIGN
	return {"what": best, "chance": all[best], "text": named(text, s)}


## A supercharger is called what it is.
static func named(text: String, s: CarSpec) -> String:
	return text.replace("turbo", "blower") if s.boost_psi > 0.0 and s.spool_rpm <= 0.0 else text


## "about 1 run in 40".
static func odds_text(c: float) -> String:
	return "about 1 run in %d" % maxi(2, roundi(1.0 / maxf(c, 0.0001)))


## The banner of your own car's breakdown, with the key that helps.
static func banner(kind: int, s: CarSpec) -> String:
	var text := named(BANNERS[kind], s)
	return text % KeyBinds.hint("shift_up" if kind == Trouble.CLUTCH else "throttle") if "%s" in text else text


static func animal_banner(at_m: float) -> String:
	var who := Trouble.animal(at_m)
	return "A %s! Let go of THROTTLE (%s)" % [who, KeyBinds.hint("throttle")] if at_m >= 0.0 else "A %s on the track. The crew is chasing it" % who
