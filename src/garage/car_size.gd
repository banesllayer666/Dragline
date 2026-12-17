class_name CarSize
extends RefCounted
## How long each car really is, so cars standing side by side are right for each other. (The pictures aren't: each was
## drawn to fill its own frame.)

## Screen pixels a metre for a car standing at scale 1.
const PX_PER_M := 24.0
const USUAL_M := 4.5
const LENGTH_M := {
	"vortek_regent": 5.6, "brennwald_perle": 4.1, "vortek_hopper": 4.9, "ashdown_falconer": 4.5, "vortek_rattler": 4.1, "vortek_kestrel": 4.6,
	"vortek_starliner": 5.4, "vortek_deuce": 4.0, "vortek_stinger_gt": 4.65, "vortek_warden": 5.0, "vortek_marshal": 5.0, "vortek_stinger_r": 4.8,
	"vortek_bullnose": 4.8, "brennwald_kasten": 4.3, "vortek_hauler": 5.3, "ashdown_drover": 4.5, "vortek_mauler": 5.6, "delorme_puce": 3.6,
	"kanzai_pixel": 3.3, "brennwald_kurz": 3.8, "corvara_lancetta": 3.9, "brennwald_kolibri": 4.2, "kanzai_kite": 4.2, "kanzai_mame": 3.95,
	"brennwald_stark": 4.35, "kanzai_shiro": 4.5, "kanzai_raijin": 4.6, "brennwald_heck": 4.25, "kanzai_gale": 4.5, "kanzai_tabi": 4.65,
	"kanzai_arashi": 4.4, "brennwald_sturm": 4.7, "kanzai_oni": 4.7, "nordvik_volt": 4.75, "ashdown_wisp": 3.5, "kanzai_kaminari": 4.6,
	"brennwald_blitz": 4.55, "vortek_reaper": 4.8, "ashdown_meteor": 4.65, "corvara_fulmine": 4.4, "corvara_cuneo": 4.15, "brennwald_rakete": 4.6,
	"corvara_tempesta": 4.8, "vortek_spectre": 4.75, "ashdown_paragon": 4.3, "nordvik_skoll": 4.6, "corvara_zenit": 4.55,
	"corvara_pulce": 2.9, "corvara_gelato": 4.4, "ashdown_requiem": 6.2, "vortek_interceptor": 5.4, "nordvik_elk": 4.75, "kanzai_rotor": 4.3,
	"vortek_ox": 6.4, "nordvik_lyn": 4.0, "kanzai_shogun": 5.3, "ashdown_bluebird": 4.6, "vortek_rail": 6.8, "vortek_outlaw": 4.7, "nocturne": 5.0,
	"brennwald_droschke": 4.7, "kanzai_bongo": 3.3, "nordvik_kloss": 4.8, "vortek_caravan": 4.5, "brennwald_duene": 3.4, "vortek_vandal": 4.6, "nordvik_mus": 4.1, 
	"vortek_drifter": 5.2, "brennwald_winter": 4.6, "kanzai_suzume": 4.2, "vortek_bellaire": 5.3, "brennwald_konsul": 5.1, "kanzai_tombo": 4.2, "delorme_mistral": 3.9, 
	"vortek_shade": 5.1, "ashdown_rogue": 3.9, "brennwald_baron": 4.9, "vortek_behemoth": 4.8, "kanzai_kamakiri": 4.1, "vortek_longnose": 5.1, "delorme_tonnerre": 3.8, 
	"nordvik_storm": 4.7,
}


static func length_m(model_id: String) -> float:
	return LENGTH_M.get(model_id, USUAL_M)


## Vans, lorries and lifted trucks: they hide whatever stands behind them.
static func is_tall(model_id: String) -> bool:
	var layers := ArtLibrary.car_layers(model_id)
	if layers.is_empty():
		return false
	var t: Texture2D = layers.detail
	return length_m(model_id) * t.get_height() / t.get_width() > 1.95


## How wide it stands on screen at this scale.
static func width(model_id: String, scale_by := 1.0) -> float:
	return length_m(model_id) * PX_PER_M * scale_by


## Places cars in a row between `from` and `to`, with the same gap between all: {"scale", "fronts": x of every front bumper}.
## Everything gets a little smaller when they would stand closer than `gap`.
static func row(ids: Array, from: float, to: float, scale_by: float, gap := 9.0) -> Dictionary:
	if ids.is_empty():
		return {"scale": scale_by, "fronts": []}
	var sum := 0.0
	for id in ids:
		sum += width(id)
	var room := to - from - gap * (ids.size() - 1)
	var s := minf(scale_by, room / sum)
	var space := (to - from - sum * s) / ids.size()
	var fronts := []
	var x := from + space / 2.0
	for id in ids:
		x += width(id, s)
		fronts.append(x)
		x += space
	return {"scale": s, "fronts": fronts}
