class_name CarBuild
extends RefCounted
## A car as the player has built it: model + installed parts + tune.
## to_spec() is the single, pure place where parts and tune become the CarSpec that races.

const OPTIONAL_SLOTS: PackedStringArray = ["power_adder", "nos", "wheelie_bars", "body", "frame", "exhaust", "cooling", "driveshaft", "wheels", "electronics"]

var model: CarModel
var parts: Dictionary = {}  ## slot -> Part
## slot -> PartLine id, for parts that aren't the standard line.
var lines: Dictionary = {}
var tune: Tune
## Wear per fitted slot, 0..100 (missing = 0).
var wear: Dictionary = {}
## How far the car has gone (see CarAge).
var km := CarAge.NEUTRAL_KM
## Last day of the dealer's warranty (career; 0 = none).
var warranty_day := 0
## Power against what its parts make: how a New Game+ rival's car is matched to yours (Legend). Never saved.
var power_tweak := 1.0
## Long work on it isn't finished yet (Career.carry_hours): it can't race.
var apart := false
## Where it came from: "new", "classified", "junkyard" or "" (your first car, won ones, old saves).
var origin := ""
## Set by Chassis while it finds out what the factory car does.
var _measuring := false
## Can't knock: a rival's, who runs it on whatever it needs (see Knock). Never saved.
var knock_free := false
## What the spark plugs looked like after the last run (Plugs), {} = new ones.
var plugs := {}
## How tired the body shell is from twisting, 0..100 (see Chassis).
var shell := 0.0
## What it has done and nobody can take away: weeks on the road it finished (RoadWeek).
var honours: Array = []
## Its timed passes, oldest first (see Notebook).
var notebook: Array = []
## Faults on the car: {"id", "diagnosed": bool, "at_m": where a cut-out / breakage happens}.
var faults: Array[Dictionary] = []
## Races it has won, and what they did for its name (CarWins: an easy win adds little, a pink slip a lot).
var wins := 0
var fame := 0.0


## A car straight from the dealer.
static func brand_new(m: CarModel) -> CarBuild:
	var b := stock(m)
	b.km = 0
	b.origin = "new"
	return b


static func stock(m: CarModel) -> CarBuild:
	var b := CarBuild.new()
	b.model = m
	for slot in m.stock_parts:
		var p := PartCatalog.get_part(m.stock_parts[slot])
		if p != null:
			b.parts[slot] = p
	b.tune = m.stock_tune.copy() if m.stock_tune != null else Tune.new()
	b.apply_clamp()
	return b


## Which line the part in `slot` is (see PartLine).
func line_of(slot: String) -> String:
	return lines.get(slot, PartLine.STANDARD)


## "" on success, otherwise why the part can't go on. The same part in another line is a new part.
func install(part: Part, line := PartLine.STANDARD) -> String:
	if part == null:
		return "Unknown part"
	if not Part.SLOTS.has(part.slot):
		return "Unknown slot %s" % part.slot
	if not part.fits_car(model):
		return part.misfit(model)
	var old: Part = parts.get(part.slot)
	parts[part.slot] = part
	var same_line := line_of(part.slot) == (line if PartLine.valid(line) else PartLine.STANDARD)
	set_line(part.slot, line)
	if old == null or old.id != part.id:
		_reset_tune_for(part.slot)
		_renew(part.slot)
	elif not same_line:
		_renew(part.slot)
	if part.id == "tube_chassis":
		shell = 0.0  # the old shell only hangs on it now
	apply_clamp()
	return ""


## Marks the part in `slot` as that line; unknown lines are standard.
func set_line(slot: String, line) -> void:
	if PartLine.valid(line) and line != PartLine.STANDARD:
		lines[slot] = line
	else:
		lines.erase(slot)


func remove(slot: String) -> String:
	if not OPTIONAL_SLOTS.has(slot):
		return "%s can't be left empty" % slot
	parts.erase(slot)
	lines.erase(slot)
	_reset_tune_for(slot)
	_renew(slot)
	apply_clamp()
	return ""


## Settings that only make sense for a specific part go back to "part default" when it changes.
func _reset_tune_for(slot: String) -> void:
	match slot:
		"gearbox":
			tune.gear_ratios = PackedFloat32Array()
			tune.stall_rpm = 0.0
		"electronics":
			tune.boost_by_gear = PackedFloat32Array()
			tune.timing_by_gear = PackedFloat32Array()
			tune.traction_control = float(parts[slot].effects.get("traction_control", 0.0)) if parts.has(slot) else 0.0  # fitted = on
		"differential":
			tune.final_drive = 0.0
		"tyres":
			tune.tyre_pressure_psi = 0.0
		"nos":
			tune.nos_jets_hp = PackedFloat32Array()
			tune.nos_stage_from_gear = PackedInt32Array()


func apply_clamp() -> void:
	tune = clamped_tune()


const USUAL_FINAL_DRIVE := 3.73
const STARVED := 0.35
const HP_PER_NM_RPM := 1.0 / 7120.9
const DEFAULT_JET_HP := 75.0
const NO_CLUTCH_NM := 1000000.0
## Torque a degree of ignition taken out costs.
const PER_DEGREE := 0.012


## The stored tune forced inside the limits of the installed parts.
func clamped_tune() -> Tune:
	var t := tune.copy()
	var fx := effects()
	var base := model.base_spec
	t.afr = clampf(t.afr, 10.5, 15.0)
	t.ignition_adv_deg = clampf(t.ignition_adv_deg, -6.0, 6.0)
	t.boost_psi = clampf(t.boost_psi, 0.0, float(fx.get("boost_max_psi", 0.0)) if parts.has("power_adder") else 0.0)

	var stages := int(fx.get("nos_stages", 0)) if parts.has("nos") else 0
	var max_jet := float(fx.get("nos_max_jet_hp", 0.0))
	var default_ratios := PackedFloat32Array(fx.get("gear_ratios", base.gear_ratios))
	var gears := default_ratios.size()
	var jets := PackedFloat32Array()
	var from := PackedInt32Array()
	for i in stages:
		jets.append(clampf(t.nos_jets_hp[i] if i < t.nos_jets_hp.size() else DEFAULT_JET_HP, 0.0, max_jet))
		var g: int = t.nos_stage_from_gear[i] if i < t.nos_stage_from_gear.size() else i + 1
		from.append(clampi(g, 1, gears))
	t.nos_jets_hp = jets
	t.nos_stage_from_gear = from

	var ratios := t.gear_ratios if t.gear_ratios.size() == gears else default_ratios.duplicate()
	for i in gears:
		# Leave room below for the remaining gears so the floor holds after the descending pass.
		ratios[i] = clampf(ratios[i], 0.5 + 0.05 * (gears - 1 - i), 4.5)
		if i > 0:
			ratios[i] = minf(ratios[i], ratios[i - 1] - 0.05)
	t.gear_ratios = ratios

	var fd_default := float(fx.get("final_drive_default", base.final_drive))
	if t.final_drive <= 0.0:
		t.final_drive = fd_default
	t.final_drive = clampf(t.final_drive, float(fx.get("final_drive_min", fd_default)),
		float(fx.get("final_drive_max", fd_default)))

	var limiter_max := minf(fx.rev_limiter_max, 10500.0)
	t.rev_limiter_rpm = clampf(t.rev_limiter_rpm, 4000.0, limiter_max)
	t.shift_light_rpm = clampf(t.shift_light_rpm, 3000.0, t.rev_limiter_rpm)
	t.launch_rpm = clampf(t.launch_rpm, base.idle_rpm + 500.0, t.rev_limiter_rpm)
	if t.tyre_pressure_psi < 8.0:
		t.tyre_pressure_psi = 0.0  # below the minimum means "tyre optimum"
	else:
		t.tyre_pressure_psi = minf(t.tyre_pressure_psi, 40.0)
	t.ballast_kg = clampf(t.ballast_kg, 0.0, 150.0)
	if t.stall_rpm <= 0.0 and fx.has("automatic"):
		t.stall_rpm = _usual_stall(fx)
	t.stall_rpm = clampf(t.stall_rpm, float(fx.get("stall_min", 0.0)), float(fx.get("stall_max", 0.0)))
	t.boost_by_gear = _shares(t.boost_by_gear, gears) if fx.get("boost_by_gear", false) and parts.has("power_adder") else PackedFloat32Array()
	t.timing_by_gear = _degrees(t.timing_by_gear, gears) if fx.get("timing_by_gear", false) else PackedFloat32Array()
	t.traction_control = clampf(t.traction_control, 0.0, 1.0) if fx.has("traction_control") else 0.0
	t.fuel = clampi(t.fuel, 0, Fuel.ALL.size() - 1) if not model.is_electric() else Fuel.PUMP
	t.front_rebound = clampi(t.front_rebound, 0, 10)
	t.rear_rebound = clampi(t.rear_rebound, 0, 10)
	t.wheelie_bar = clampi(t.wheelie_bar, 0, 10)
	t.front_shock = clampi(t.front_shock, 0, 10)
	t.rear_shock = clampi(t.rear_shock, 0, 10)
	return t


## What a gearbox shop would set: the converter lets go where the engine pulls hardest.
func _usual_stall(fx: Dictionary) -> float:
	var most := 0.0
	var at := 0.0
	for p in model.base_spec.torque_curve:
		var rpm: float = p.x + fx.rpm_shift
		var boost := tune.boost_psi * clampf((rpm - float(fx.get("spool_rpm", 0.0)) + 1000.0) / 1000.0, 0.0, 1.0) if parts.has("power_adder") else 0.0
		var t := p.y * (1.0 + boost / CarSpec.ATMOSPHERE_PSI * CarSpec.BOOST_EFFICIENCY)
		if t > most:
			most = t
			at = rpm
	return at


## A share of the full boost for every gear, 0.2..1 (missing = all of it).
static func _shares(a: PackedFloat32Array, gears: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in gears:
		out.append(clampf(a[i], 0.2, 1.0) if i < a.size() else 1.0)
	return out


## Degrees of ignition taken out in every gear, 0..15 (missing = none).
static func _degrees(a: PackedFloat32Array, gears: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in gears:
		out.append(clampf(a[i], 0.0, 15.0) if i < a.size() else 0.0)
	return out


const BEST_AFR := 12.5
const BEST_ADV := 5.0


## Power factor of the air/fuel ratio; 1.0 at the stock 12.8 when `best` is the usual 12.5.
static func afr_factor(afr: float, best := BEST_AFR) -> float:
	return (1.0 - 0.04 * pow(afr - best, 2.0)) / (1.0 - 0.04 * 0.09)


## Power factor of ignition advance in degrees from stock; 1.0 at 0 when `best` is the usual 5.
static func ignition_factor(adv: float, best := BEST_ADV) -> float:
	return 1.015 - 0.0006 * pow(adv - best, 2.0)


## The mixture and the advance this engine likes best: richer and later with boost, and a little different in every model.
func best_afr() -> float:
	return BEST_AFR + model.afr_bias - 0.035 * (tune.boost_psi if parts.has("power_adder") else 0.0)


func best_adv() -> float:
	return clampf(BEST_ADV + model.adv_bias - 0.25 * (tune.boost_psi if parts.has("power_adder") else 0.0), -5.5, 5.5)


## An automatic gearbox has no clutch: the one in the car waits for the next gearbox and doesn't wear.
func uses(slot: String) -> bool:
	return slot != "clutch" or not (parts.has("gearbox") and parts.gearbox.effects.has("automatic"))


## Combined part effects: products, sums, minimums and per-slot values.
const ENGINE_SLOTS: PackedStringArray = ["short_block", "cams", "heads", "intake", "fuel_system", "ignition", "power_adder"]
const CHASSIS_SLOTS: PackedStringArray = ["clutch", "differential", "suspension_front", "suspension_rear", "wheelie_bars"]


## The added performance of the line fitted in `slot` (0 when empty or standard).
func line_perf(slot: String) -> float:
	return float(PartLine.get_line(line_of(slot)).perf) if parts.has(slot) else 0.0


func effects() -> Dictionary:
	var fx := {"torque_mult": 1.0, "rpm_shift": 0.0, "mass_kg": 0.0, "drag_area_m2": 0.0,
		"efficiency_add": 0.0, "weight_transfer_add": 0.0, "handling_add": 0.0, "rigidity_add": 0.0, "wheel_inertia_add": 0.0,
		"cool_rate_add": 0.0, "heat_add": 0.0, "knock_margin": 0.0, "rev_limiter_max": INF}
	for slot in Part.SLOTS:
		if not parts.has(slot):
			continue
		var p: Part = parts[slot]
		for k in p.effects:
			var v = p.effects[k]
			match k:
				"torque_mult":
					fx[k] *= float(v)
				"rpm_shift", "mass_kg", "drag_area_m2", "efficiency_add", "weight_transfer_add", "handling_add", "rigidity_add", "wheel_inertia_add", "cool_rate_add", "heat_add", "knock_margin":
					fx[k] += float(v)
				"rev_limiter_max":
					fx[k] = minf(fx[k], float(v))
				_:
					fx[k] = v
	fx.rigidity_add *= 1.0 + line_perf("frame") * 5.0 if fx.rigidity_add > 0.0 else 1.0
	# Engine and chassis lines add half their figure per part, as there are many of them.
	for slot in ENGINE_SLOTS:
		fx.torque_mult *= 1.0 + line_perf(slot) * 0.5
	_factory(fx)
	return fx


## The factory gearbox and axle are the car's own, and its engine's rev range moves every cam's limit.
func _factory(fx: Dictionary) -> void:
	var base := model.base_spec
	if parts.has("gearbox") and parts.gearbox.price == 0 and not base.gear_ratios.is_empty():
		fx["gear_ratios"] = Array(base.gear_ratios)
		fx["shift_time_s"] = base.shift_time_s
	if fx.has("final_drive_default"):
		for k in ["final_drive_default", "final_drive_min", "final_drive_max"]:
			fx[k] = float(fx[k]) * base.final_drive / USUAL_FINAL_DRIVE
	if fx.rev_limiter_max < INF:
		fx.rev_limiter_max += model.rev_add


func to_spec(with_faults := true) -> CarSpec:
	var s: CarSpec = model.base_spec.duplicate(true)
	var fx := effects()
	var curve := PackedVector2Array()
	for pt in s.torque_curve:
		curve.append(Vector2(pt.x + fx.rpm_shift, pt.y * fx.torque_mult))
	s.torque_curve = curve
	_engine_weight(s)
	s.mass_kg += fx.mass_kg
	s.drag_area_m2 += fx.drag_area_m2
	s.drivetrain_efficiency += fx.efficiency_add
	s.weight_transfer_mult = 1.0 + fx.weight_transfer_add
	s.handling = clampf(s.handling + fx.handling_add, 0.0, 1.0)
	if fx.rev_limiter_max < INF:
		s.rev_limiter_rpm = minf(s.rev_limiter_rpm, fx.rev_limiter_max)
	if fx.has("gear_ratios"):
		s.gear_ratios = PackedFloat32Array(fx.gear_ratios)
	if fx.has("shift_time_s"):
		s.shift_time_s = fx.shift_time_s
	if fx.has("final_drive_default"):
		s.final_drive = fx.final_drive_default
	if fx.has("clutch_lock_rpm_s"):
		s.clutch_lock_rpm_s = fx.clutch_lock_rpm_s
	if fx.has("clutch_holds"):
		var factory := 0.0
		for p in model.base_spec.torque_curve:
			factory = maxf(factory, p.y)
		s.clutch_nm = factory * float(fx.clutch_holds)
	if fx.has("automatic"):  # no clutch to slip: the converter takes whatever comes
		s.automatic = 1.0
		s.converter_mult = float(fx.get("converter_mult", 1.0))
		s.clutch_nm = NO_CLUTCH_NM
	s.wheel_inertia_kg += fx.wheel_inertia_add
	if fx.has("tyre_grip"):
		s.tyre_grip = fx.tyre_grip * model.tyre_width
	if fx.has("tyre_radius_m"):
		s.tyre_radius_m = fx.tyre_radius_m
	if fx.has("spool_rpm"):
		s.spool_rpm = fx.spool_rpm
	if fx.has("nos_capacity_s"):
		s.nos_capacity_s = fx.nos_capacity_s
	s.wheelie_bars = bool(fx.get("wheelie_bars", false))
	s.tyre_opt_c = float(fx.get("tyre_opt_c", s.tyre_opt_c))
	s.tyre_window_c = float(fx.get("tyre_window_c", s.tyre_window_c))
	s.rigidity_nm = Chassis.takes_nm(self, fx, with_faults) if not _measuring else 10000000.0
	_apply_tune(s, fx, clamped_tune())
	_apply_lines(s)
	_scale_curve(s, power_tweak)
	if with_faults:
		CarAge.apply(self, s)
		_apply_faults(s)
	return s


## What is bolted to the engine weighs on the engine's end of the car: less on the driven wheels of most, more on a
## front-wheel drive's.
const HEAVY_TAIL: PackedStringArray = ["vortek_deuce", "ashdown_bluebird", "vortek_outlaw", "vortek_reaper", "vortek_longnose"]  # more weight behind, but the engine in front


func _engine_weight(s: CarSpec) -> void:
	var extra := 0.0
	for slot in ENGINE_SLOTS:
		if parts.has(slot):
			extra += float(parts[slot].effects.get("mass_kg", 0.0))
	var at := 0.95 if s.rear_weight_fraction > 0.54 and not HEAVY_TAIL.has(model.id) else 0.05
	if extra != 0.0:
		s.rear_weight_fraction = roundf(clampf((s.mass_kg * s.rear_weight_fraction + extra * at) / maxf(1.0, s.mass_kg + extra), 0.05, 0.95) * 10000.0) / 10000.0  # four places exactly: it travels as text


## What the fitted lines add outside the engine (engine lines are in effects()).
func _apply_lines(s: CarSpec) -> void:
	s.tyre_grip *= 1.0 + line_perf("tyres")
	s.shift_time_s *= 1.0 - line_perf("gearbox")
	var shot := 1.0 + line_perf("nos")
	s.nos_hp *= shot
	for i in s.nos_hp_by_gear.size():
		s.nos_hp_by_gear[i] *= shot
	for slot in CHASSIS_SLOTS:
		s.weight_transfer_mult *= 1.0 + line_perf(slot) * 0.5


func _apply_tune(s: CarSpec, fx: Dictionary, t: Tune) -> void:
	s.afr = t.afr
	s.boost_psi = t.boost_psi
	if not parts.has("power_adder"):
		s.spool_rpm = 0.0
	# Limiter first: the fuel cap below has to see the whole rev range.
	s.rev_limiter_rpm = t.rev_limiter_rpm
	var factor := afr_factor(t.afr, best_afr()) * ignition_factor(t.ignition_adv_deg, best_adv()) * float(Fuel.of(t.fuel).power)
	_scale_curve(s, factor)
	var fuel_hp := Fuel.feeds_hp(self, fx, t.fuel)
	var peak := peak_hp(s)
	if peak > fuel_hp:  # starved: what comes after the pump's limit counts for little
		_scale_curve(s, (fuel_hp + (peak - fuel_hp) * STARVED) / peak)
	s.knock_room = Knock.room(self, fx, t)
	_scale_curve(s, Knock.power_left(s.knock_room))
	s.exhaust_open = float(fx.get("exhaust_open", s.exhaust_open)) if not model.is_electric() else 0.0

	s.rev_limiter_rpm = t.rev_limiter_rpm
	s.shift_light_rpm = t.shift_light_rpm
	s.launch_rpm = t.launch_rpm
	if s.is_automatic():  # it leaves at the stall speed: there is nothing else to set
		s.stall_rpm = t.stall_rpm
		s.launch_rpm = t.stall_rpm
	# Left empty when nothing is taken out.
	s.boost_by_gear = t.boost_by_gear.duplicate() if Array(t.boost_by_gear).any(func(v): return v < 1.0) else PackedFloat32Array()
	s.torque_by_gear = PackedFloat32Array()
	if Array(t.timing_by_gear).any(func(v): return v > 0.0):
		for deg in t.timing_by_gear:
			s.torque_by_gear.append(1.0 - PER_DEGREE * deg)
	s.traction_control = t.traction_control
	s.gear_ratios = t.gear_ratios.duplicate()
	s.final_drive = t.final_drive

	var opt := float(fx.get("tyre_opt_psi", 18.0))
	var psi := t.tyre_pressure_psi if t.tyre_pressure_psi != 0.0 else opt
	s.tyre_grip *= 1.0 - 0.0025 * pow(psi - opt, 2.0)
	s.tyre_radius_m *= 1.0 + 0.002 * (psi - opt)

	if t.ballast_kg > 0.0:
		s.rear_weight_fraction = (s.mass_kg * s.rear_weight_fraction + t.ballast_kg) / (s.mass_kg + t.ballast_kg)
		s.mass_kg += t.ballast_kg
	s.weight_transfer_mult *= 0.9 + 0.01 * (t.front_shock + t.rear_shock)
	# Whole tenths: they travel as text. 5 is exactly 1 (and half way up).
	s.settle_rate = (15 - t.front_rebound) / 10.0
	s.hold_rate = (5 + t.rear_rebound) / 10.0
	if s.wheelie_bars:
		s.bar_height = t.wheelie_bar / 10.0
	s.handling = clampf(s.handling - 0.012 * (t.front_shock + t.rear_shock - 10), 0.0, 1.0)  # more weight on the tyres, but harder to catch

	var by_gear := PackedFloat32Array()
	for g in range(1, s.gear_count() + 1):
		var hp := 0.0
		for i in t.nos_jets_hp.size():
			if t.nos_stage_from_gear[i] <= g:
				hp += t.nos_jets_hp[i]
		by_gear.append(hp)
	if t.nos_jets_hp.is_empty():
		s.nos_hp = 0.0
		s.nos_capacity_s = 0.0
		s.nos_hp_by_gear = PackedFloat32Array()
	elif t.nos_jets_hp.size() == 1 and t.nos_stage_from_gear[0] == 1:
		s.nos_hp = t.nos_jets_hp[0]
		s.nos_hp_by_gear = PackedFloat32Array()
	else:
		s.nos_hp = by_gear[by_gear.size() - 1]
		s.nos_hp_by_gear = by_gear


static func _scale_curve(s: CarSpec, factor: float) -> void:
	if is_equal_approx(factor, 1.0):
		return
	var curve := PackedVector2Array()
	for pt in s.torque_curve:
		curve.append(Vector2(pt.x, pt.y * factor))
	s.torque_curve = curve


static func peak_hp(s: CarSpec) -> float:
	var peak := 0.0
	for i in clampi(int((s.rev_limiter_rpm + 1.0 - s.idle_rpm) / 50.0) + 1, 0, 1000):
		var rpm := s.idle_rpm + i * 50.0
		peak = maxf(peak, s.engine_torque_at(rpm) * rpm * HP_PER_NM_RPM)
	return peak


# --- wear and faults ----------------------------------------------------------

func add_fault(id: String, at_m: float) -> void:
	if FaultCatalog.get_fault(id) == null or has_fault(id):
		return
	faults.append({"id": id, "diagnosed": false, "at_m": at_m})


func has_fault(id: String) -> bool:
	for f in faults:
		if f.id == id:
			return true
	return false


## A new part of the same kind in `slot`: no wear, that slot's faults gone.
func replace_part(slot: String) -> void:
	_renew(slot)


func _renew(slot: String) -> void:
	wear.erase(slot)
	if slot == "ignition":
		plugs = {}  # new ones come with it
	var keep: Array[Dictionary] = []
	for f in faults:
		var fault := FaultCatalog.get_fault(f.id)
		if fault != null and fault.slot != slot:
			keep.append(f)
	faults = keep


func _apply_faults(s: CarSpec) -> void:
	for f in faults:
		var fault := FaultCatalog.get_fault(f.id)
		if fault == null or not parts.has(fault.slot) or (fault.slot == "clutch" and s.is_automatic()):
			continue
		var fx := fault.effects
		if fx.has("power_mult"):
			_scale_curve(s, float(fx.power_mult))
		if fx.has("grip_mult"):
			s.tyre_grip *= float(fx.grip_mult)
		if fx.has("efficiency_add"):
			s.drivetrain_efficiency += float(fx.efficiency_add)
		if fx.has("clutch_lock_mult"):
			s.clutch_lock_rpm_s *= float(fx.clutch_lock_mult)
		if fx.has("boost_mult"):
			s.boost_psi *= float(fx.boost_mult)
		if fx.has("misfire_frac"):
			var rpm := s.rev_limiter_rpm * float(fx.misfire_frac)
			s.misfire_rpm = rpm if s.misfire_rpm <= 0.0 else minf(s.misfire_rpm, rpm)
		if fx.get("cutout", false):
			s.cutout_at_m = f.at_m if s.cutout_at_m < 0.0 else minf(s.cutout_at_m, f.at_m)
		if fx.has("break_part"):
			if s.break_at_m < 0.0 or f.at_m < s.break_at_m:
				s.break_at_m = f.at_m
				s.break_reason = str(fx.break_part)
		s.shift_time_s *= float(fx.get("shift_mult", 1.0))
		if fx.get("one_cylinder", false):
			_scale_curve(s, 1.0 - 1.0 / maxi(1, EngineVoice.cylinders(EngineVoice.layout(model.id))))
		if fx.get("nos_fail", false):
			s.nos_disabled = true
