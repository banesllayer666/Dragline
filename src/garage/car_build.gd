class_name CarBuild
extends RefCounted
## A car as the player has built it: model + installed parts + tune.
## to_spec() is the single, pure place where parts and tune become the CarSpec that races.

const OPTIONAL_SLOTS: PackedStringArray = ["power_adder", "nos", "wheelie_bars"]

var model: CarModel
var parts: Dictionary = {}  ## slot -> Part
var tune: Tune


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


## "" on success, otherwise why the part can't go on.
func install(part: Part) -> String:
	if part == null:
		return "Unknown part"
	if not Part.SLOTS.has(part.slot):
		return "Unknown slot %s" % part.slot
	if not part.fits(model.engine_family):
		return "Doesn't fit the %s engine" % model.engine_family
	parts[part.slot] = part
	apply_clamp()
	return ""


func remove(slot: String) -> String:
	if not OPTIONAL_SLOTS.has(slot):
		return "%s can't be left empty" % slot
	parts.erase(slot)
	apply_clamp()
	return ""


func apply_clamp() -> void:
	tune = clamped_tune()


func clamped_tune() -> Tune:
	return tune.copy()


## Combined part effects: products, sums, minimums and per-slot values.
func effects() -> Dictionary:
	var fx := {"torque_mult": 1.0, "rpm_shift": 0.0, "mass_kg": 0.0, "drag_area_m2": 0.0,
		"efficiency_add": 0.0, "weight_transfer_add": 0.0, "rev_limiter_max": INF}
	for slot in Part.SLOTS:
		if not parts.has(slot):
			continue
		var p: Part = parts[slot]
		for k in p.effects:
			var v = p.effects[k]
			match k:
				"torque_mult":
					fx[k] *= float(v)
				"rpm_shift", "mass_kg", "drag_area_m2", "efficiency_add", "weight_transfer_add":
					fx[k] += float(v)
				"rev_limiter_max":
					fx[k] = minf(fx[k], float(v))
				_:
					fx[k] = v
	return fx


func to_spec() -> CarSpec:
	var s: CarSpec = model.base_spec.duplicate(true)
	var fx := effects()
	var curve := PackedVector2Array()
	for pt in s.torque_curve:
		curve.append(Vector2(pt.x + fx.rpm_shift, pt.y * fx.torque_mult))
	s.torque_curve = curve
	s.mass_kg += fx.mass_kg
	s.drag_area_m2 += fx.drag_area_m2
	s.drivetrain_efficiency += fx.efficiency_add
	s.weight_transfer_mult = 1.0 + fx.weight_transfer_add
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
	if fx.has("tyre_grip"):
		s.tyre_grip = fx.tyre_grip
	if fx.has("tyre_radius_m"):
		s.tyre_radius_m = fx.tyre_radius_m
	if fx.has("spool_rpm"):
		s.spool_rpm = fx.spool_rpm
	if fx.has("nos_capacity_s"):
		s.nos_capacity_s = fx.nos_capacity_s
	if not parts.has("nos"):
		s.nos_hp = 0.0
		s.nos_capacity_s = 0.0
	s.wheelie_bars = bool(fx.get("wheelie_bars", false))
	return s
