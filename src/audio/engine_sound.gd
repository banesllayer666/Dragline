class_name EngineSound
extends Node
## One running engine you can hear. drive() is called every frame with the engine's revs; every loop that sounds is
## played at exactly the pitch that belongs to them (EngineVoice.blend). With a turbo or a blower on it you hear that too.

const SILENT_DB := -70.0

var layout := ""
var revs := 0.0
## 1 = foot down, 0 = throttle shut (smoothed).
var load := 0.0
## Loudness of the whole engine, 0..1 (distance, who it is).
var gain := 1.0
## Other cars do with the loops under power only.
var simple := false
## What sounds now: player name -> pitch. Tests read it.
var playing := {}

var _players := {}
var _boosted := ""
var _boost := 0.0
var _loud := 1.0
var _cut := 0.0


## The car's own engine, louder with open pipes. `boost`: "turbo", "blower" or "".
func set_car(model_id: String, livery: Livery = null, boost := "") -> void:
	_boosted = boost
	_loud = {"side": 1.15, "zoomies": 1.4}.get(livery.exhaust if livery != null else "stock", 1.0)
	var want := EngineVoice.layout(model_id)
	if want == layout:
		return
	stop()
	layout = want


static func boost_kind(spec: CarSpec) -> String:
	return "" if spec.boost_psi <= 0.0 else ("blower" if spec.spool_rpm <= 0.0 else "turbo")


func drive(rpm: float, foot: float, dt: float, boost := 0.0, cut := false) -> void:
	revs = rpm
	load = move_toward(load, clampf(foot, 0.0, 1.0), dt * 9.0)
	_boost = lerpf(_boost, boost, minf(1.0, dt * 6.0))
	_cut = 1.0 if cut else move_toward(_cut, 0.0, dt * 30.0)  # the limiter takes the spark away
	playing.clear()
	if layout == "" or rpm <= 0.0:
		stop()
		return
	# Idle is quiet, the top is loud.
	var level := 1.7 * gain * _loud * lerpf(0.5, 1.0, clampf((rpm - 800.0) / 5200.0, 0.0, 1.0)) * (1.0 - 0.75 * _cut)
	var on := 1.0 if simple else sqrt(load)
	var off := 0.0 if simple else sqrt(1.0 - load)
	for set in [["on", on], ["off", off]]:
		var list := EngineVoice.loops(layout, set[0])
		for b in EngineVoice.blend(list, rpm):
			_sound("%s_%d" % [set[0], b[0]], EngineVoice.DIR + str(list[b[0]].file), b[1], b[2] * set[1] * level)
	if _boosted == "turbo":
		_sound("turbo", "res://audio/fx/turbo.wav", 0.45 + 0.75 * _boost, _boost * _boost * 0.35 * level)
	elif _boosted == "blower":
		# Geared to the crank: its whine keeps step with the engine.
		_sound("blower", "res://audio/fx/blower.wav", rpm / 4000.0, (0.12 + 0.3 * load) * level)
	for id in _players:
		if not playing.has(id) and _players[id].playing:
			_players[id].stop()


func stop() -> void:
	for p in _players.values():
		p.queue_free()
	_players.clear()
	playing.clear()


func _sound(id: String, path: String, pitch: float, loudness: float) -> void:
	if loudness < 0.004:
		return
	playing[id] = pitch
	if not Sound.on:
		return
	var p: AudioStreamPlayer = _players.get(id)
	if p == null:
		if not ResourceLoader.exists(path):
			return
		p = AudioStreamPlayer.new()
		p.stream = load_stream(path)
		p.bus = Sound.ENGINES
		add_child(p)
		_players[id] = p
	p.pitch_scale = clampf(pitch, 0.05, 8.0)
	p.volume_db = maxf(linear_to_db(loudness), SILENT_DB)
	if not p.playing:
		p.play()


static func load_stream(path: String) -> AudioStream:
	return ResourceLoader.load(path) as AudioStream
