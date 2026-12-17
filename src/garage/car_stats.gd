class_name CarStats
extends RefCounted
## What a car is good at, as figures out of 100 and in plain units: for its sheet, the price lists and to show what a part
## changes. Times are a faultless driver's with the tune the car has, on a normal day.

const NAMES := {"power": "Power", "launch": "Launch", "accel": "Acceleration", "top": "Top speed", "grip": "Grip", "aero": "Low drag",
	"handling": "Handling", "gears": "Gearbox", "durability": "Durability"}
## What 0 and 100 stand for: {figure: [worst, best]}.
const SCALE := {"launch": [3.0, 1.15], "accel": [19.0, 7.5], "top": [90.0, 260.0], "grip": [1.1, 2.6], "aero": [1.3, 0.45], "handling": [0.1, 1.0], "gears": [0.36, 0.08], "durability": [0.3, 2.2]}
const KEEP := 400

static var _cache := {}


## {"figures": {name: 0..100}, "hp", "nm", "sixty", "zero60", "eighth", "et", "mph", "top", "kg", "grip", "drag", "gears", "shift_s", "drive", "wear"}
static func of(b: CarBuild) -> Dictionary:
	var key := hash([b.model.id, b.parts.keys(), b.parts.values().map(func(p): return p.id), b.lines, b.tune.to_dict(), b.wear, b.km, b.shell, b.faults])
	if _cache.has(key):
		return _cache[key]
	var s := b.to_spec(false)
	var run := Tuner.pass_of(s, Timeslip.QUARTER_M, 1)
	var hp := CarBuild.peak_hp(s) + maxf(s.nos_hp, 0.0)
	var torque := 0.0
	for p in s.torque_curve:
		torque = maxf(torque, s.engine_torque_at(p.x))
	var out := {"hp": CarBuild.peak_hp(s), "nm": torque, "sixty": run.sixty, "zero60": run.zero60, "eighth": run.eighth, "et": run.et, "mph": run.mph,
		"top": Tuner.top_mph(s), "kg": s.mass_kg, "grip": s.tyre_grip, "drag": s.drag_area_m2, "gears": s.gear_count(), "shift_s": s.shift_time_s,
		"drive": CarModel.DRIVES[int(s.drive)], "wear": wear_rate(b), "behind": maxf(FaultModel.driveline_wear(b, "gearbox", s), FaultModel.driveline_wear(b, "differential", s)),
		"room": s.knock_room, "open": s.exhaust_open, "hot": EngineHeat.final_loss(b) * 100.0,
		"spin": run.spin_s, "turns": s.wheel_inertia_kg, "auto": s.is_automatic(),
		"twist": Chassis.load_nm(s) / maxf(1.0, s.rigidity_nm * Chassis.shell_left(b)), "takes": s.rigidity_nm * Chassis.shell_left(b)}
	out["figures"] = {"power": roundi(clampf(log(hp / 60.0) / log(1600.0 / 60.0), 0.0, 1.0) * 100.0), "launch": _of_100("launch", run.sixty), "accel": _of_100("accel", run.et),
		"top": _of_100("top", out.top), "grip": _of_100("grip", s.tyre_grip), "aero": _of_100("aero", s.drag_area_m2), "handling": _of_100("handling", s.handling),
		"gears": _of_100("gears", s.shift_time_s), "durability": _of_100("durability", 1.0 / wear_rate(b))}
	if _cache.size() > KEEP:
		_cache.clear()
	_cache[key] = out
	return out


static func _of_100(what: String, v: float) -> int:
	return roundi(clampf(inverse_lerp(SCALE[what][0], SCALE[what][1], v), 0.0, 1.0) * 100.0)


## How fast this car's parts wear against an average one's with good parts: their quality and line, how hard the engine is pushed
## past what the factory meant, and the model itself.
static func wear_rate(b: CarBuild) -> float:
	var sum := 0.0
	var n := 0.0
	for slot in b.parts:
		if not b.uses(slot):
			continue
		var w: float = FaultModel.SLOT_WEAR.get(slot, 0.3)
		sum += w * FaultModel.quality_factor(b.parts[slot].quality) * float(PartLine.get_line(b.line_of(slot)).wear)
		n += w * 1.5  # factory parts
	var over := maxf(0.0, CarBuild.peak_hp(b.to_spec(false)) / maxf(1.0, CarBuild.peak_hp(b.model.base_spec)) - 1.0)
	return sum / maxf(n, 0.01) * (1.0 + over * 0.5) * CarAge.wear_factor(b.km) / maxf(0.2, b.model.durability)


## What fitting `p` would change: {"before", "after"} of of(), with the settings that belong to the part set as the shop would.
static func with_part(b: CarBuild, p: Part, line := PartLine.STANDARD) -> Dictionary:
	var other := CarSave.twin(b)
	other.install(p, line)
	other.replace_part(p.slot)
	if p.slot == "power_adder":
		other.tune.boost_psi = float(p.effects.get("boost_max_psi", 0.0))
		other.tune.boost_psi = Knock.safe_boost(other, null, false)  # as far as it goes on the fuel in the tank
	if p.slot in ["cams", "short_block"]:  # rev it as far as it now goes
		other.tune.rev_limiter_rpm = 10500.0
		other.apply_clamp()
		other.tune.shift_light_rpm = other.tune.rev_limiter_rpm - 300.0
	other.apply_clamp()
	return {"before": of(b), "after": of(other), "idle": not other.uses(p.slot)}


## What the engine makes of it: knocking, and the heat of a long event.
static func _engine_gains(a: Dictionary, z: Dictionary, out: Array[String]) -> void:
	var was := Knock.over(a.room)
	var now := Knock.over(z.room)
	if now > 0.1 and now > was + 0.1:
		out.insert(1, "the engine knocks and loses %d%% of its power" % roundi((1.0 - Knock.power_left(z.room)) * 100.0))
	elif was > 0.1 and now <= 0.1:
		out.insert(1, "the engine no longer knocks")
	if roundi(absf(z.hot - a.hot)) >= 1:
		out.append("loses %d%% of its power in a hot third round instead of %d%%" % [roundi(z.hot), roundi(a.hot)])


## More spinning than before, in seconds, that is worth a word.
const SPUN_MORE := 0.1


## A lighter part, or one that turns more easily, asks for another launch or longer gears when the old ones were as hard as the tyres took:
## it is slower only until those are set again. Less grip or a twisting body is something else.
static func _launch_again(a: Dictionary, z: Dictionary) -> bool:
	return z.et - a.et >= 0.005 and z.spin - a.spin > SPUN_MORE and (z.kg < a.kg - 0.5 or z.turns < a.turns - 0.5) \
		and z.grip > a.grip - 0.005 and not (z.twist > 1.005 and z.twist > a.twist + 0.01)


## The differences worth saying, in words: ["0.21 s quicker over the quarter", "+38 hp", ...], most important first.
static func gains(d: Dictionary) -> Array[String]:
	var a: Dictionary = d.before
	var z: Dictionary = d.after
	var out: Array[String] = []
	if d.get("idle", false):
		return ["nothing: an automatic gearbox has no clutch"] as Array[String]
	var et: float = a.et - z.et
	out.append("no quicker over 402 m by itself" if absf(et) < 0.005 else "%.2f s %s over 402 m" % [absf(et), "quicker" if et > 0.0 else "slower"])
	for k in [["hp", "%+d hp", 1.0, 1.0], ["sixty", "%+.2f s over the first 18 m", 0.005, 1.0], ["top", "%+d km/h top speed", 1.0, Units.KMH_PER_MPH], ["kg", "%+d kg", 1.0, 1.0], ["grip", "%+.2f grip", 0.005, 1.0], ["drag", "%+.2f drag", 0.005, 1.0],
			["shift_s", "%+.2f s a shift", 0.005, 1.0], ["gears", "%+d gears", 1.0, 1.0]]:
		var by: float = (float(z[k[0]]) - float(a[k[0]])) * float(k[3])
		if absf(by) >= k[2]:
			out.append(k[1] % ([roundi(by)] if k[1].contains("%+d") else [by]))
	if z.twist > 1.005 and absf(z.twist - a.twist) > 0.01:
		out.insert(1, "the body twists and loses %d%% of its grip at the launch" % roundi((1.0 - Chassis.grip_left(z.twist)) * 100.0))
	elif a.twist > 1.005 and z.twist <= 1.005:
		out.insert(1, "the body no longer twists")
	_engine_gains(a, z, out)
	if _launch_again(a, z):
		out.insert(1, "set %s and gearing again: the tyres let go sooner now" % ("stall speed" if z.auto else "launch"))
	for k in ["handling", "durability"]:
		var by: int = z.figures[k] - a.figures[k]
		if by != 0:
			out.append("%+d %s" % [by, NAMES[k].to_lower()])
	var behind: float = z.behind / a.behind - 1.0
	if absf(behind) > 0.03:
		out.append("gearbox and differential wear %d%% %s" % [absi(roundi(behind * 100.0)), "slower" if behind < 0.0 else "faster"])
	return out
