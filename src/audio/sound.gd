extends Node
## Autoload "Sound": everything you hear that isn't an engine. Short effects by name (audio/fx), one background at a time
## that fades into the next (audio/ambience), and the volumes from the settings. Silent on servers and in tests.

const ENGINES := "Engines"
const EFFECTS := "Effects"
const AMBIENCE := "Ambience"
const VOICES := 12
const FADE_S := 1.2
const FX := "res://audio/fx/"
const BACK := "res://audio/ambience/"
## Effects that come in a few versions, so they don't sound the same twice.
const SETS := {"step": 3, "ratchet": 3, "hammer": 3, "click": 2}
## Loudness that suits them, in dB.
const LEVELS := {"click": -14.0, "open": -12.0, "close": -12.0, "error": -10.0, "step": -16.0, "horn": -10.0, "gear": -7.0, "squeal": -9.0, "ratchet": -8.0,
	"hammer": -10.0, "drill": -12.0, "cash": -8.0, "cheer": -8.0, "applause": -10.0, "start": -5.0, "stop": -8.0, "blowoff": -8.0, "nos": -11.0, "wind": -16.0, "lamp": -10.0, "go": -6.0,
	"burst": -3.0, "blow": -3.0, "screech": -10.0, "grind": -7.0, "snap": -4.0, "starter": -9.0, "bark": -10.0, "row": -11.0}

## Anything to hear it at all.
var on := false
## What plays in the background, and the effects asked for last (tests read it).
var background := ""
var asked: Array[String] = []

var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _back: Array[AudioStreamPlayer] = []
## Loops held for as long as something lasts: id -> player.
var _held := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	on = DisplayServer.get_name() != "headless"
	for b in [ENGINES, EFFECTS, AMBIENCE]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	for i in VOICES:
		_voices.append(_player(EFFECTS))
	for i in 2:
		_back.append(_player(AMBIENCE))
	apply()


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


## Takes the volumes from the settings (0..10 each).
func apply() -> void:
	for b in [["Master", Settings.volume], [ENGINES, Settings.volume_engines], [EFFECTS, Settings.volume_effects], [AMBIENCE, Settings.volume_ambience]]:
		var i := AudioServer.get_bus_index(b[0])
		if i >= 0:
			AudioServer.set_bus_mute(i, b[1] <= 0)
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(pow(b[1] / 10.0, 1.3), 0.0001)))


func play(id: String, pitch := 1.0, db := 0.0) -> void:
	asked.append(id)
	if asked.size() > 40:
		asked.pop_front()
	if not on:
		return
	var s := _stream(id)
	if s == null:
		return
	var p := _voices[_next]
	_next = (_next + 1) % VOICES
	p.stream = s
	p.pitch_scale = pitch
	p.volume_db = float(LEVELS.get(id, -8.0)) + db
	p.play()


func _stream(id: String) -> AudioStream:
	var file := id + ("_%d" % randi_range(1, SETS[id]) if SETS.has(id) else "")
	for end in [".wav", ".ogg", ".mp3"]:
		if ResourceLoader.exists(FX + file + end):
			return load(FX + file + end)
	return null


## A loop that sounds as loud as it is told to, from one frame to the next: tyres, wind, nitrous.
func hold(id: String, loudness: float, pitch := 1.0) -> void:
	if not on:
		return
	var p: AudioStreamPlayer = _held.get(id)
	if loudness < 0.01:
		if p != null and p.playing:
			p.stop()
		return
	if p == null:
		var s := _stream(id)
		if s == null:
			return
		p = _player(EFFECTS)
		p.stream = s
		_held[id] = p
	p.pitch_scale = pitch
	p.volume_db = float(LEVELS.get(id, -8.0)) + linear_to_db(clampf(loudness, 0.01, 1.5))
	if not p.playing:
		p.play()


func release_all() -> void:
	for p in _held.values():
		p.stop()


## The background of where you are; "" = quiet. It fades over.
func ambience(id: String) -> void:
	if id == background:
		return
	background = id
	if not on:
		return
	_back.reverse()
	var now := _back[0]
	var was := _back[1]
	var t := create_tween().set_parallel()
	t.tween_property(was, "volume_db", -60.0, FADE_S)
	t.chain().tween_callback(func(): if was != _back[0]: was.stop())
	var s: AudioStream = null
	for end in [".ogg", ".mp3", ".wav"]:
		if id != "" and s == null and ResourceLoader.exists(BACK + id + end):
			s = load(BACK + id + end)
	if s == null:
		return
	if s is AudioStreamOggVorbis or s is AudioStreamMP3:
		s.loop = true
	now.stream = s
	now.volume_db = -40.0
	now.play()
	create_tween().tween_property(now, "volume_db", -9.0, FADE_S)


## A click for every button and every choice in `root`, also ones that come later.
func wire(root: Node) -> void:
	for c in root.get_children():
		wire(c)
	_wire_one(root)


func _wire_one(n: Node) -> void:
	if n is BaseButton and not n.has_meta("clicks"):
		n.set_meta("clicks", true)
		n.pressed.connect(func(): play("click"))


func _enter_tree() -> void:
	get_tree().node_added.connect(_wire_one)
