class_name EngineVoice
extends RefCounted
## Which engine every car has, and the loops of its sound (audio/engines, made by tools/gen_engines.mjs). Every loop was
## made at a known engine speed; played at revs / that speed it turns over exactly as fast as the engine does.

const DATA := "res://data/engine_sounds.json"
const DIR := "res://audio/engines/"
## model -> engine layout.
const LAYOUTS := {
	"ashdown_bluebird": "v12", "ashdown_drover": "v8", "ashdown_falconer": "i6", "ashdown_meteor": "v10", "ashdown_paragon": "v12", "ashdown_requiem": "v8", "ashdown_wisp": "i4",
	"brennwald_droschke": "i5", "kanzai_bongo": "i3", "nordvik_kloss": "i4", "vortek_caravan": "i4", "brennwald_duene": "flat4", "vortek_vandal": "v8", "nordvik_mus": "electric", 
	"vortek_drifter": "v8", "brennwald_winter": "i5", "kanzai_suzume": "i4", "vortek_bellaire": "v8", "brennwald_konsul": "v12", "kanzai_tombo": "i6", "delorme_mistral": "i4", 
	"vortek_shade": "v6", "ashdown_rogue": "v8", "brennwald_baron": "v10", "vortek_behemoth": "v8", "kanzai_kamakiri": "i4", "vortek_longnose": "v8", "delorme_tonnerre": "i4", 
	"nordvik_storm": "electric",
	"brennwald_blitz": "flat6", "brennwald_heck": "flat6", "brennwald_kasten": "flat4", "brennwald_kolibri": "i3", "brennwald_kurz": "i4", "brennwald_perle": "flat4",
	"brennwald_rakete": "v8_flat", "brennwald_stark": "i6", "brennwald_sturm": "i5", "corvara_cuneo": "v12", "corvara_fulmine": "v12", "corvara_gelato": "i4", "corvara_lancetta": "i4",
	"corvara_pulce": "i2", "corvara_tempesta": "v10", "corvara_zenit": "v12", "delorme_puce": "i4", "kanzai_arashi": "flat4", "kanzai_gale": "i4", "kanzai_kaminari": "i6",
	"kanzai_kite": "i4", "kanzai_mame": "i4", "kanzai_oni": "v6", "kanzai_pixel": "i3", "kanzai_raijin": "i6", "kanzai_rotor": "rotary", "kanzai_shiro": "i4", "kanzai_shogun": "v12",
	"kanzai_tabi": "flat4", "nocturne": "v12", "nordvik_elk": "i5", "nordvik_lyn": "electric", "nordvik_skoll": "v8_flat", "nordvik_volt": "electric",
	"vortek_bullnose": "v8", "vortek_deuce": "v8", "vortek_hauler": "v8", "vortek_hopper": "v8", "vortek_interceptor": "v8", "vortek_kestrel": "v8", "vortek_marshal": "v8",
	"vortek_mauler": "v8", "vortek_outlaw": "v8", "vortek_ox": "v10", "vortek_rail": "v8", "vortek_rattler": "v8", "vortek_reaper": "v8", "vortek_regent": "v8",
	"vortek_spectre": "v6", "vortek_starliner": "v8", "vortek_stinger_gt": "v8", "vortek_stinger_r": "v8_flat", "vortek_warden": "v8",
}

static var _data := {}


static func layout(model_id: String) -> String:
	return LAYOUTS.get(model_id, "v8")


## "V8", "Inline four", ...
static func title(model_id: String) -> String:
	return str(_layouts()[layout(model_id)].name)


static func cylinders(layout_id: String) -> int:
	return int(_layouts()[layout_id].cylinders)


## The loops of a layout, slowest first: {"file", "rpm", "cycles", "frames"}. `set` is "on" (under power) or "off".
static func loops(layout_id: String, set: String) -> Array:
	return _layouts()[layout_id][set]


static func rate() -> int:
	_layouts()
	return int(_data.rate)


static func _layouts() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _data.layouts


## What to play at `rpm`: the loop made just below and the one just above, each at the pitch that makes it turn at `rpm`.
## [[index, pitch, loudness 0..1], ...]; the two fade into each other with the power staying even.
static func blend(list: Array, rpm: float) -> Array:
	rpm = maxf(rpm, 200.0)
	var i := 0
	while i < list.size() - 1 and float(list[i + 1].rpm) <= rpm:
		i += 1
	var low := float(list[i].rpm)
	if i == list.size() - 1 or rpm <= low:
		return [[i, rpm / low, 1.0]]
	var high := float(list[i + 1].rpm)
	var t := log(rpm / low) / log(high / low) * PI / 2.0
	return [[i, rpm / low, cos(t)], [i + 1, rpm / high, sin(t)]]
