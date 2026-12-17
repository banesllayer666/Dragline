class_name FaultModel
extends RefCounted
## After each of the player's runs: parts wear (by slot, run stress, quality and line), and worn or
## cheap parts may develop one new hidden fault.

## Wear per run in %, at stress 1 and quality 2.
const SLOT_WEAR := {"tyres": 2.2, "clutch": 1.2, "nos": 0.6, "power_adder": 0.5, "gearbox": 0.4,
	"differential": 0.5, "ignition": 0.5, "fuel_system": 0.5, "short_block": 0.3, "heads": 0.35,
	"cams": 0.4, "intake": 0.2, "suspension_front": 0.2, "suspension_rear": 0.2, "wheelie_bars": 0.2, "body": 0.05, "frame": 0.03,
	"exhaust": 0.1, "cooling": 0.2, "driveshaft": 0.3, "wheels": 0.1, "electronics": 0.05}
const QUALITY_FACTOR := {1: 1.5, 2: 1.0, 3: 0.7}
const FAULT_RATE := 0.25
const BLACK_WEAR := 2.0
## The most an overloaded gearbox or axle wears, × the usual.
const DRIVELINE_MAX := 6.0
## Street-quality parts can fail on any run, worn or not (hidden defects).
const HIDDEN_DEFECT := 0.002
const AT_MIN_M := 40.0
const AT_MAX_M := 380.0


static func quality_factor(quality: int) -> float:
	return QUALITY_FACTOR.get(clampi(quality, 1, 3), 1.0)


static func fault_chance(wear: float, quality: int, line := PartLine.STANDARD) -> float:
	var w := clampf(wear, 0.0, 100.0) / 100.0
	return (w * w * FAULT_RATE * quality_factor(quality) + (HIDDEN_DEFECT if quality <= 1 else 0.0)) * float(PartLine.get_line(line).fault)


## 1 + NOS seconds/4 + seconds on the limiter × 2 + wheelspin seconds/2 + power over stock.
static func stress(log: DataLog, spec: CarSpec, stock_hp: float) -> float:
	var nos_n := 0
	for v in log.nos:
		if v:
			nos_n += 1
	var spin_n := 0
	for v in log.wheelspin:
		if v:
			spin_n += 1
	var lim_n := 0
	for r in log.rpm:
		if r >= spec.rev_limiter_rpm - 60.0:
			lim_n += 1
	var hz := DataLog.SAMPLE_HZ
	var over := maxf(0.0, CarBuild.peak_hp(spec) / stock_hp - 1.0) if stock_hp > 0.0 else 0.0
	return 1.0 + nos_n / hz / 4.0 + lim_n / hz * 2.0 + spin_n / hz / 2.0 + over


## × wear of what carries the engine's torque: 1 up to what it was made for, then with the square of the load.
static func driveline_wear(build: CarBuild, slot: String, spec: CarSpec) -> float:
	if not slot in ["gearbox", "differential"]:
		return 1.0
	return clampf(pow(Chassis.driveline_load(build, slot, spec), 2.0), 1.0, DRIVELINE_MAX)


## Adds this run's wear; may add one hidden fault. Returns the new fault's id or "".
static func after_run(build: CarBuild, log: DataLog, rng: RandomNumberGenerator) -> String:
	var spec := build.to_spec(false)
	var s := stress(log, spec, CarBuild.peak_hp(build.model.base_spec))
	var age := CarAge.wear_factor(build.km) / maxf(0.2, build.model.durability) * (Legend.WEAR if Legend.on() else 1.0)
	build.km = mini(build.km + CarAge.KM_PER_RUN, CarAge.MAX_KM)
	Chassis.after_run(build, log.peak_twist)
	for slot in Part.SLOTS:
		if build.parts.has(slot) and build.uses(slot):
			var part: Part = build.parts[slot]
			var w: float = SLOT_WEAR.get(slot, 0.3) * driveline_wear(build, slot, spec) * s * quality_factor(part.quality) * float(PartLine.get_line(build.line_of(slot)).wear) * age * (BLACK_WEAR if part.black else 1.0)
			w *= Knock.wear(slot, log.knock) * (float(Fuel.of(build.tune.fuel).wear) if slot == "fuel_system" else 1.0)
			build.wear[slot] = minf(100.0, float(build.wear.get(slot, 0.0)) + w)
	if Knock.breaks_piston(build, log.knock, rng):
		build.add_fault(Knock.PISTON, snappedf(rng.randf_range(AT_MIN_M, AT_MAX_M), 1.0))
		return Knock.PISTON
	for slot in Part.SLOTS:
		if not build.parts.has(slot) or not build.uses(slot):
			continue
		var options: Array[Fault] = []
		for f in FaultCatalog.for_slot(slot):
			if not build.has_fault(f.id):
				options.append(f)
		if options.is_empty():
			continue
		var part: Part = build.parts[slot]
		if rng.randf() < fault_chance(float(build.wear.get(slot, 0.0)), part.quality, build.line_of(slot)) * age:
			var f: Fault = options[rng.randi_range(0, options.size() - 1)]
			build.add_fault(f.id, snappedf(rng.randf_range(AT_MIN_M, AT_MAX_M), 1.0))
			return f.id
	return ""
