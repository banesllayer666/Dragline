class_name Chassis
extends RefCounted
## How much a car's body takes. Torque that really reaches the ground twists the shell: past what it takes, the rear tyres are
## loaded unevenly and lose grip, and the shell gets tired for good until it is welded up again. A stiffer chassis costs weight.
## Also what a legal strip asks for before it lets a quick car run.

## Torque at the driven wheels a kind of car takes, against its weight on tyres of the usual size.
const KINDS := {"Classic": 1.06, "Muscle": 1.28, "Hot hatch": 1.22, "Sports": 1.4, "Truck": 1.3, "Modern": 1.5, "Track": 1.9, "Supercar": 2.0, "Hypercar": 2.4}
## Open cars have no roof to hold them together; a rail or a race car is nothing but tubes.
const OWN := {"ashdown_wisp": 0.7, "vortek_deuce": 0.85, "vortek_rail": 1.6, "vortek_outlaw": 1.5, "vortek_reaper": 1.3,
	"ashdown_rogue": 0.8, "vortek_bellaire": 0.8, "brennwald_duene": 0.75, "kanzai_bongo": 0.9, "vortek_vandal": 0.88, "vortek_shade": 0.92, "nordvik_kloss": 1.2, "kanzai_kamakiri": 1.3}
const USUAL_RADIUS_M := 0.32
## No car twists as it left the factory: at least this much over what its own engine and tyres can do.
const FACTORY_ROOM := 1.12
## A shell that is tired out has lost this share of its stiffness.
const TIRED_LOSS := 0.25
## Percent a run takes out of the shell for every 100% beyond what it takes.
const TIRED_PER_RUN := 9.0
const FRESH := 1.04

## What a strip asks: a roll bar below the first time, a full cage below the second.
const BAR_ET := 11.49
const CAGE_ET := 9.99
const BAR := 1
const CAGE := 2
## Race cars that are built as a cage.
const CAGED: PackedStringArray = ["vortek_rail", "vortek_outlaw", "vortek_reaper", "kanzai_kamakiri", "vortek_longnose"]
const SAFE_AS_THEY_ARE: PackedStringArray = ["Modern", "Track", "Supercar", "Hypercar"]

## From the lightest to the stiffest, as a builder goes through them.
const STEPS: PackedStringArray = ["frame_connectors", "roll_bar", "roll_cage", "tube_chassis"]

const MEND_HOURS := 5.0
const MEND_PRICE := 60
const MEND_PRICE_PER := 14.0

static var _factory := {}


## Works out every model at once, before another thread reads them (Legend).
static func know_all() -> void:
	for m in CarCatalog.all():
		factory_nm(m)


## What this model's shell takes as it left the factory, in N·m at the driven wheels.
static func factory_nm(m: CarModel) -> float:
	if not _factory.has(m.id):
		var own := m.base_spec.mass_kg * CarSim.G * USUAL_RADIUS_M * float(KINDS.get(m.category, 1.1)) * float(OWN.get(m.id, 1.0))
		_factory[m.id] = maxf(own, _factory_load(m) * FACTORY_ROOM)
	return _factory[m.id]


## What the car put on the ground when it was new.
static func _factory_load(m: CarModel) -> float:
	var b := CarBuild.stock(m)
	b._measuring = true  # or it would ask for the number being worked out
	return load_nm(b.to_spec(false))


## What it takes now: with what is welded in, what was cut out, and how tired it is.
static func takes_nm(b: CarBuild, fx: Dictionary, with_wear := true) -> float:
	return roundf(factory_nm(b.model) * maxf(0.3, 1.0 + float(fx.get("rigidity_add", 0.0))) * (shell_left(b) if with_wear else 1.0))  # whole: it travels as text


## The most torque this car can put on the ground (in first gear, unless that one is held back): what the engine sends, or what the tyres hold.
static func load_nm(s: CarSpec) -> float:
	if s.gear_ratios.is_empty():
		return 0.0
	var sent := _sent_nm(s, 1)
	if s.is_set_by_gear():
		for g in range(2, s.gear_count() + 1):
			sent = maxf(sent, _sent_nm(s, g))
	return minf(sent, _held_nm(s))


## What the engine sends to the driven wheels in gear `g` at most.
static func _sent_nm(s: CarSpec, g: int) -> float:
	var engine := 0.0
	var nos := s.nos_hp_for_gear(g)
	if s.is_automatic():
		return _through_converter(s, g, nos) * s.gear_ratios[g - 1] * s.final_drive * s.drivetrain_efficiency
	for p in s.torque_curve:
		if p.x > s.rev_limiter_rpm:
			break
		var t := s.engine_torque_in(p.x, g)
		if nos > 0.0 and p.x >= s.nos_min_rpm:
			t += nos * CarSim.HP_TO_W / (p.x * TAU / 60.0)
		engine = maxf(engine, t)
	if engine > s.clutch_nm:
		engine = s.clutch_nm + (engine - s.clutch_nm) * CarSim.CLUTCH_SLIP_PASSES
	return engine * s.gear_ratios[g - 1] * s.final_drive * s.drivetrain_efficiency


## The most an automatic's converter gives its gearbox, from a standstill on.
static func _through_converter(s: CarSpec, g: int, nos: float) -> float:
	var most := 0.0
	for i in 60:
		var out := s.rev_limiter_rpm * i / 60.0
		var rpm := s.converter_rpm(out)
		if rpm > s.rev_limiter_rpm:
			break
		var t := s.engine_torque_in(rpm, g)
		if nos > 0.0 and rpm >= s.nos_min_rpm:
			t += nos * CarSim.HP_TO_W / (rpm * TAU / 60.0)
		most = maxf(most, t * s.converter_gain(out, rpm))
	return most


## What the driven tyres hold at the launch, in N·m.
static func _held_nm(s: CarSpec) -> float:
	var w := s.mass_kg * CarSim.G
	var held := w
	var grip := s.tyre_grip * (1.0 + CarSim.WARM_GRIP)  # after a good burnout, or the sheet would promise too much
	if s.drive == 0.0:
		var lever := grip * s.cg_height_m / s.wheelbase_m * s.weight_transfer_mult
		held = w if lever >= 1.0 else minf(w, w * s.rear_weight_fraction / (1.0 - lever))
	elif s.drive == 1.0:
		held = w * (1.0 - s.rear_weight_fraction)
	return held * grip * s.tyre_radius_m


## Torque at the launch against what the body takes: over 1 it twists.
static func twist(b: CarBuild) -> float:
	var s := b.to_spec(false)
	return load_nm(s) / maxf(1.0, s.rigidity_nm * shell_left(b))


## The share of its stiffness a shell still has, tired as it is.
static func shell_left(b: CarBuild) -> float:
	return 1.0 - TIRED_LOSS * clampf(b.shell / 100.0, 0.0, 1.0)


## Grip that is left with that much twist.
static func grip_left(t: float) -> float:
	return 1.0 - minf(CarSim.TWIST_LOSS_MAX, CarSim.TWIST_LOSS * maxf(0.0, t - 1.0))


## "The body takes it easily", "It twists at the launch: ..."
static func verdict(t: float) -> String:
	if t <= 0.8:
		return "Takes the launch easily"
	if t <= 1.0:
		return "Just takes the launch"
	return "Twists at the launch: %d%% of the grip is lost" % roundi((1.0 - grip_left(t)) * 100.0)


## The lightest thing that keeps `b` straight, or the stiffest there is. "" when it needs nothing.
static func needed(b: CarBuild, room := 1.06) -> String:
	if twist(b) <= room:
		return ""
	var now: Part = b.parts.get("frame")
	var best := ""
	for id in STEPS:
		var p := PartCatalog.get_part(id)
		if p == null or (now != null and float(p.effects.rigidity_add) <= float(now.effects.rigidity_add)):
			continue
		best = id
		b.parts["frame"] = p
		var t := twist(b)
		if t <= room:
			break
	if now != null:
		b.parts["frame"] = now
	else:
		b.parts.erase("frame")
	return best


## 0, BAR or CAGE: how well the driver is protected.
static func protection(b: CarBuild) -> int:
	var p: Part = b.parts.get("frame")
	var own := CAGE if CAGED.has(b.model.id) else BAR if SAFE_AS_THEY_ARE.has(b.model.category) else 0
	return maxi(own, int(p.effects.get("protection", 0)) if p != null else 0)


static func protection_for(et: float) -> int:
	return CAGE if et <= CAGE_ET else (BAR if et <= BAR_ET else 0)


## "roll bar" or "roll cage" when a legal strip wants one that isn't there, or "".
static func asks_for(b: CarBuild) -> String:
	if protection(b) >= CAGE:
		return ""
	var asks := protection_for(strip_et(b))
	return "" if protection(b) >= asks else ("roll cage" if asks == CAGE else "roll bar")


## What the inspectors think it can do: a quarter mile with sensible shifts and the nitrous where it helps most, whatever
## the shift lamp says.
static func strip_et(b: CarBuild) -> float:
	var key := hash([b.model.id, b.parts.values().map(func(p): return p.id), b.lines, b.tune.to_dict(), b.power_tweak])
	if not _ets.has(key):
		var s := b.to_spec(false)
		var best := INF
		for lamp in [s.shift_light_rpm, s.rev_limiter_rpm - 150.0]:
			s.shift_light_rpm = lamp
			for gear in ([1, 2, 3] if s.nos_hp > 0.0 else [1]):
				best = minf(best, Tuner.pass_of(s, Timeslip.QUARTER_M, gear).et)
		if _ets.size() > 400:
			_ets.clear()
		_ets[key] = best
	return _ets[key]


static var _ets := {}


## Why a legal strip won't let it run, or "". 'street': there is somewhere else to race.
static func strip_refusal(b: CarBuild, street := true) -> String:
	var asks := asks_for(b)
	if asks == "":
		return ""
	return ("The strip wants a %s in a car that runs %.2f s. Fit one, or race on the street" if street else "The strip wants a %s in a car that runs %.2f s. Fit one first") % [asks, strip_et(b)]


## After a run: what it took out of the shell. `t` = the most twist it had.
static func after_run(b: CarBuild, t: float) -> void:
	if t > FRESH:
		b.shell = minf(100.0, b.shell + (t - 1.0) * TIRED_PER_RUN / maxf(0.2, b.model.durability))


static func mend_price(b: CarBuild) -> int:
	return roundi((MEND_PRICE + MEND_PRICE_PER * b.shell) / 10.0) * 10


## Torque through the gearbox, axle and clutch against what they were made for. Grip is what breaks them: tyres that spin
## save what is behind them.
const HOLDS := {1: 1.6, 2: 2.6, 3: 4.2}
const USUAL_GRIP := 1.45


static func driveline_load(b: CarBuild, slot: String, s: CarSpec) -> float:
	if not b.parts.has(slot):
		return 0.0
	var factory := 1.0
	for p in b.model.base_spec.torque_curve:
		factory = maxf(factory, p.y)
	var now := 0.0
	for p in s.torque_curve:
		var shot := maxf(0.0, s.nos_hp) * CarSim.HP_TO_W / (p.x * TAU / 60.0) if p.x >= s.nos_min_rpm else 0.0
		for g in (s.gear_count() if s.is_set_by_gear() else 1):  # the gear that asks most
			now = maxf(now, s.engine_torque_in(p.x, g + 1) + shot)
	now = minf(now, s.clutch_nm)
	var grip := s.tyre_grip / (USUAL_GRIP * b.model.tyre_width)
	var asked := now / factory * sqrt(maxf(0.1, grip)) / float(HOLDS.get(clampi(b.parts[slot].quality, 1, 3), 1.0))
	# Better shafts and axles take the shock before the gearbox and the differential do.
	return asked / float(b.parts.driveshaft.effects.get("driveline_holds", 1.0)) if b.parts.has("driveshaft") else asked
