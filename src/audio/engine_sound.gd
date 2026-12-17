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
## How open the pipes are (CarSpec.exhaust_open), as heard from here: 0.2 is a factory car.
var open := 0.2
## Bangs in the exhaust so far; tests count them.
var pops := 0
var _pop_in := 0.0
## Unburnt fuel left in the pipes: gathers while the foot is down at high revs, and is gone a second after.
var _left := 0.0
var _dice := RandomNumberGenerator.new()
var _bang: AudioStreamPlayer = null
var _bright: AudioEffectHighShelfFilter = null

## Open pipes: this much louder from outside, and from the seat, which has the cabin in between.
const OPEN_LOUDER := 0.5
const SEAT_SHARE := 0.45
## The treble they let through, × at fully open.
const OPEN_BRIGHTER := 1.1
const BUS := "Your engine"
## From here they crackle when the foot comes off at high revs.
const CRACKLE_FROM := 0.4
const CRACKLE_RPM := 2600.0


## The car's own engine, louder with open pipes. `boost`: "turbo", "blower" or "". `exhaust`: CarSpec.exhaust_open.
func set_car(model_id: String, livery: Livery = null, boost := "", exhaust := Career.FACTORY_OPEN, from_seat := false) -> void:
	_boosted = boost
	open = Career.FACTORY_OPEN + maxf(0.0, exhaust - Career.FACTORY_OPEN) * (SEAT_SHARE if from_seat else 1.0)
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
	var level := 1.7 * gain * loudness() * lerpf(0.5, 1.0, clampf((rpm - 800.0) / 5200.0, 0.0, 1.0)) * (1.0 - 0.75 * _cut)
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
	_crackle(rpm, level, dt)
	if _bright != null:
		_bright.gain = brightness()
	for id in _players:
		if not playing.has(id) and _players[id].playing:
			_players[id].stop()


## × loudness of what the exhaust lets out.
func loudness() -> float:
	return _loud * (1.0 + (open - Career.FACTORY_OPEN) / (1.0 - Career.FACTORY_OPEN) * OPEN_LOUDER)


## × treble: 1 with factory silencers.
func brightness() -> float:
	return 1.0 + (open - Career.FACTORY_OPEN) / (1.0 - Career.FACTORY_OPEN) * OPEN_BRIGHTER


## Fuel burning in the pipe when the throttle shuts: bangs at no fixed beat, more of them the more open it is.
func _crackle(rpm: float, level: float, dt: float) -> void:
	_left = move_toward(_left, 1.0 if load > 0.6 and rpm > CRACKLE_RPM else 0.0, dt * (4.0 if load > 0.6 else 0.8))
	if simple or layout == "electric" or open < CRACKLE_FROM or load > 0.35 or rpm < CRACKLE_RPM or _left < 0.1:
		return
	_pop_in -= dt
	if _pop_in > 0.0:
		return
	_pop_in = _dice.randf_range(0.03, 0.16) / (0.4 + open)
	pops += 1
	if not Sound.on:
		return
	if _bang == null:
		_bang = AudioStreamPlayer.new()
		_bang.stream = _bang_sound()
		_bang.bus = Sound.ENGINES
		_bang.max_polyphony = 4
		add_child(_bang)
	_bang.pitch_scale = _dice.randf_range(0.7, 1.4)
	_bang.volume_db = maxf(linear_to_db(level * open * _dice.randf_range(0.2, 0.6)), SILENT_DB)
	_bang.play()


static var _made_bang: AudioStreamWAV = null


## A short crack made on the spot: noise that dies away in a few hundredths of a second, over a low thump.
static func _bang_sound() -> AudioStreamWAV:
	if _made_bang != null:
		return _made_bang
	const RATE := 22050
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var data := PackedByteArray()
	data.resize(int(RATE * 0.09) * 2)
	for i in data.size() / 2:
		var t := float(i) / RATE
		var v := dice.randf_range(-1.0, 1.0) * exp(-t * 70.0) * 0.7 + sin(t * TAU * 95.0) * exp(-t * 35.0) * 0.5
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	_made_bang = AudioStreamWAV.new()
	_made_bang.format = AudioStreamWAV.FORMAT_16_BITS
	_made_bang.mix_rate = RATE
	_made_bang.data = data
	return _made_bang


## Gives this engine a way of its own to the speakers, where open pipes let the treble through.
func own_bus() -> void:
	var i := AudioServer.get_bus_index(BUS)
	if i < 0:
		i = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, Sound.ENGINES)
		var f := AudioEffectHighShelfFilter.new()
		f.cutoff_hz = 1800.0
		AudioServer.add_bus_effect(i, f)
	_bright = AudioServer.get_bus_effect(i, 0)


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
		p.bus = BUS if _bright != null else Sound.ENGINES
		add_child(p)
		_players[id] = p
	p.pitch_scale = clampf(pitch, 0.05, 8.0)
	p.volume_db = maxf(linear_to_db(loudness), SILENT_DB)
	if not p.playing:
		p.play()


static func load_stream(path: String) -> AudioStream:
	return ResourceLoader.load(path) as AudioStream
