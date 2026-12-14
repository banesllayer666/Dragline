class_name Dyno
extends RefCounted
## Engine dyno: sweeps idle → rev limiter and reports flywheel torque and power.

const STEP_RPM := 100.0
const HP_PER_NM_RPM := 1.0 / 7120.9


static func run(spec: CarSpec, with_nos := false) -> Dictionary:
	var rpm := PackedFloat32Array()
	var torque := PackedFloat32Array()
	var power := PackedFloat32Array()
	var boost := PackedFloat32Array()
	var nos_hp := spec.nos_hp
	for v in spec.nos_hp_by_gear:
		nos_hp = maxf(nos_hp, v)
	var out := {"peak_hp": 0.0, "peak_hp_rpm": 0.0, "peak_torque_nm": 0.0, "peak_torque_rpm": 0.0}
	var r := spec.idle_rpm
	while r <= spec.rev_limiter_rpm + 0.01:
		var t := spec.engine_torque_at(r)
		if with_nos and r >= spec.nos_min_rpm and nos_hp > 0.0:
			t += nos_hp / (r * HP_PER_NM_RPM)
		var hp := t * r * HP_PER_NM_RPM
		rpm.append(r)
		torque.append(t)
		power.append(hp)
		boost.append(spec.boost_at(r))
		if hp > out.peak_hp:
			out.peak_hp = hp
			out.peak_hp_rpm = r
		if t > out.peak_torque_nm:
			out.peak_torque_nm = t
			out.peak_torque_rpm = r
		r += STEP_RPM
	out.rpm = rpm
	out.torque_nm = torque
	out.power_hp = power
	out.boost_psi = boost
	return out
