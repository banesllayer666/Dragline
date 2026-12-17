class_name MishapShow
extends Node2D
## What you see, hear and read of a breakdown: the bang, smoke and pieces, the animal, a banner, the warning lamp on the dash, and
## how the car is thrown about. For the eyes and ears only: it looks at Trouble and changes nothing in the race.

const BANNER_Y := 76.0
const BANNER_S := 2.6
const C_OWN := Color("ff6a5a")
const C_OTHERS := Color("ffb020")
## Sounds of the moment it happens.
const SOUNDS := {Trouble.TYRE: "burst", Trouble.ENGINE: "blow", Trouble.STUCK: "grind", Trouble.TURBO: "screech", Trouble.CLUTCH: "screech", Trouble.AXLE: "snap"}
const PITCHES := {Trouble.CLUTCH: 0.5}
## An animal goes on running for a while after it has left your way.
const RUN_ON_S := 0.8
## The dog and who runs after it, on a strip: metres from the line.
const CHASE_FROM_M := 5.0
const CHASE_LENGTH_M := 7.0

var race: Node2D
var fx: RaceFx
var overlay: RaceOverlay
var cockpit: CockpitView
## The lamp and the sign, over the picture.
var signs := MishapSigns.new()
## Banners shown since the race began; tests read them.
var told: Array[String] = []

var _seen := {}
var _t := 0.0
var _animal := Sprite2D.new()
var _crew := Sprite2D.new()
var _animal3d: Sprite3D = null
var _crew3d: Sprite3D = null
var _gone_s := 0.0
var _quiet_until := 0.0


func _init() -> void:
	z_index = 12
	for s in [_animal, _crew]:
		s.visible = false
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(s)


## A new race: nothing has happened yet.
func start() -> void:
	_seen.clear()
	told.clear()
	_t = 0.0
	_gone_s = 0.0
	_quiet_until = 0.0
	_hide_animal()
	signs.what = ""
	signs.animal = ""
	signs.queue_redraw()
	Sound.hold("starter", 0.0)


func _say(text: String, colour: Color, seconds := BANNER_S) -> void:
	told.append(text)
	overlay.show_banner(text, colour, seconds, BANNER_Y)


## Once a tick, after the cars were placed: `lanes` and their `views`, where their fronts are and how fast they go as shown;
## `h` is the one you see it from, `own`: it is your car.
func advance(lanes: Array[DragRun], views: Array[CarView], fronts: Array[float], speeds: Array[float], names: Array[String], h: int, own: bool, dt: float) -> void:
	_t += dt
	var busy := false
	for i in lanes.size():
		var t := lanes[i].car.trouble
		if t == null:
			continue
		var mine := own and i == h
		if t.kind == Trouble.ANIMAL:
			if i == h:
				busy = _show_animal(lanes[i], t, fronts[i], views[i], dt)
			if mine:
				_throw_about(t, views[i], speeds[i], lanes[i].phase == DragRun.Phase.RUNNING)
			continue
		_begins(i, lanes[i], t, names[i] if i < names.size() else "", mine)
		_goes_on(i, lanes[i], t, views[i], speeds[i], mine, dt)
	if not busy:
		_hide_animal()
	if cockpit != null and (not own or lanes[h].car.trouble == null):
		cockpit.pull = 0.0
		cockpit.yaw = 0.0
	var mine_t: Trouble = lanes[h].car.trouble if own else null
	signs.from_seat = cockpit != null and cockpit.visible
	signs.seat_left = signs.from_seat and CockpitData.of(cockpit.model_id).x > 240.0
	signs.what = Mishap.LAMPS.get(mine_t.kind, "") if mine_t != null and mine_t.kind != Trouble.ANIMAL and _lamp_on(lanes[h], mine_t) else ""
	signs.advance(dt)


static func _lamp_on(lane: DragRun, t: Trouble) -> bool:
	match t.kind:
		Trouble.NO_START:
			return lane.start_left_s > 0.0
		Trouble.CLUTCH:
			return t.slipping and lane.phase == DragRun.Phase.RUNNING
		Trouble.PLUG:
			return true
	return t.on


## The moment it happens: once for every car.
func _begins(i: int, lane: DragRun, t: Trouble, who: String, mine: bool) -> void:
	# A dead starter and a missing cylinder are there from the start.
	var now := t.on or t.kind == Trouble.PLUG or (t.kind == Trouble.NO_START and lane.start_left_s > 0.0)
	if not now or _seen.has(i):
		return
	_seen[i] = true
	if SOUNDS.has(t.kind):
		Sound.play(SOUNDS[t.kind], PITCHES.get(t.kind, 1.0), 0.0 if mine else -9.0)
	if mine:
		_quiet_until = _t + BANNER_S
		_say(Mishap.named(Mishap.BANNERS[t.kind], lane.car.spec), C_OWN, BANNER_S if t.kind != Trouble.NO_START else 4.0)
		race._kick(1.0 if t.kind in [Trouble.TYRE, Trouble.ENGINE, Trouble.AXLE] else 0.4)
	elif who != "" and _t >= _quiet_until:
		_say(Mishap.named(Mishap.RIVALS[t.kind], lane.car.spec) % who, C_OTHERS)


func _goes_on(i: int, lane: DragRun, t: Trouble, v: CarView, speed: float, mine: bool, dt: float) -> void:
	var size := v.scale.y
	var px_s: float = speed * race.PX_PER_M
	var tail := v.position + Vector2(v.tail_x(), -7.0) * size
	var wheels := v.sprite_wheels()
	var tyre := v.position + Vector2(wheels[0].x if wheels.size() == 2 else CarView.REAR_WHEEL_X, 0.0) * size
	match t.kind:
		Trouble.NO_START:
			if mine:
				Sound.hold("starter", 0.9 if lane.cranking and lane.phase != DragRun.Phase.FINISHED else 0.0, 0.94 + 0.05 * sin(_t * 2.1))
				if lane.start_left_s <= 0.0 and _seen.get(i) is bool:
					_seen[i] = "running"
					Sound.play("start", 1.0, -2.0)
			if lane.start_left_s <= 0.0 and not _seen.has([i, "puff"]):
				_seen[[i, "puff"]] = true
				fx.sooty(i, tail, px_s, size, 0.35)
		Trouble.PLUG:
			fx.sooty(i, tail, px_s, size, dt * 0.35)
		Trouble.TURBO:
			if t.on and speed > 1.0:
				fx.blue_smoke(i, tail, px_s, size, dt)
		Trouble.CLUTCH:
			if t.slipping and lane.phase == DragRun.Phase.RUNNING:
				fx.tyre_smoke(i, v.position + Vector2(-56, -3) * size, 0.3, size, dt)
		Trouble.ENGINE:
			if t.on and not _seen.has([i, "pieces"]):
				_seen[[i, "pieces"]] = true
				fx.pieces(v.position + Vector2(-26, -10) * size, px_s, size, Color("3a3f4c"))
				fx.shift_flame(v.position + Vector2(-26, -16) * size, px_s, size * 1.5)
			if t.on:
				fx.oil(i, v.position + Vector2(-34, -2) * size, size, speed, dt)
		Trouble.TYRE:
			if t.on:
				if not _seen.has([i, "pieces"]):
					_seen[[i, "pieces"]] = true
					fx.pieces(tyre + Vector2(0, -8) * size, px_s, size, Color("1c1c22"))
				if speed > 2.0:
					fx.tyre_smoke(i, tyre, 0.9 if t.spin_s > 0.0 else 0.35, size, dt)
					if fmod(_t, 0.12) < dt:
						fx.sparks(tyre, px_s)
	if t.kind == Trouble.TYRE and t.on:
		_throw_about(t, v, speed, lane.phase == DragRun.Phase.RUNNING)


## The car hangs on its flat side, comes round, or jumps aside. Past the line (not `racing`) it only rolls out.
func _throw_about(t: Trouble, v: CarView, speed: float, racing: bool) -> void:
	var pull := 0.0
	var yaw := 0.0
	if t.spin_s > 0.0 and racing:
		yaw = TAU * (1.0 - t.spin_s / Trouble.SPIN_S)
		pull = 1.0
		v.scale.x = v.scale.y * (signf(cos(yaw)) * maxf(0.25, absf(cos(yaw))))
	elif t.kind == Trouble.TYRE:
		pull = clampf(speed / 25.0, 0.0, 1.0) * (0.55 + 0.25 * sin(_t * 8.0))
	elif t.swerve_s > 0.0 and racing:
		var k := sin(PI * (1.0 - t.swerve_s / Trouble.SWERVE_S))
		pull = k
		yaw = 0.22 * k
	v.position.y += roundf(pull * (9.0 if t.kind == Trouble.ANIMAL else 4.0)) * v.scale.y
	if cockpit != null and v == race.car_view:
		cockpit.pull = pull
		cockpit.yaw = yaw if not Settings.calm or t.spin_s <= 0.0 else 0.15 * sin(yaw)


# --- the animal -------------------------------------------------------------------------------

## Returns whether there is something to see.
func _show_animal(lane: DragRun, t: Trouble, front: float, v: CarView, dt: float) -> bool:
	var who := Trouble.animal(t.at_m)
	if t.at_m < 0.0:
		return _chase(lane, who)
	if not t.on or lane.phase == DragRun.Phase.FINISHED:
		return false
	if not _seen.has("animal"):
		_seen["animal"] = true
		_gone_s = 0.0
		Sound.play("horn", 1.0, -2.0)
		if who == "dog":
			Sound.play("bark", 1.0, -3.0)
		_say(Mishap.animal_banner(t.at_m), C_OTHERS, 1.6)
	if t.swerve_s > 0.0 and not _seen.has("swerve"):
		_seen["swerve"] = true
		Sound.play("burst", 1.5, -14.0)
		_say("That was close!", C_OTHERS, 1.6)
		race._kick(0.7)
	_gone_s = _gone_s + dt if t.animal_left_s <= 0.0 else 0.0
	signs.animal = who if t.animal_left_s > 0.0 else ""
	if _gone_s > RUN_ON_S:
		return false
	# From the far side to the near one; it is out of your way when you get there.
	var k := (Trouble.CROSS_S - t.animal_left_s + _gone_s) / Trouble.CROSS_S
	var x_m := lane.launch_front_m() + t.animal_x_m + (k - 1.0) * 3.0
	var far: float = race.track_view.top_y() - 26.0
	_place(_animal, RoadAnimal.picture(who, int(_t * RoadAnimal.FPS)), Vector2(x_m * race.PX_PER_M, lerpf(far, race.lane_y(0 if race.human_lane < 0 else race.human_lane) + 10.0, k)), false)
	_place3d(_seat_sprite(true), _animal.texture, Vector3(x_m, 0, lerpf(-7.5, 2.6, k)), 24.0)
	if front - x_m > 12.0:
		return false
	return true


## On a strip the start waits: it runs up and down before the line with somebody after it.
func _chase(lane: DragRun, who: String) -> bool:
	var left := Trouble.start_waits_s(lane.car.spec) - lane.time_s
	if not _seen.has("chase"):
		_seen["chase"] = true
		_say(Mishap.animal_banner(lane.car.spec.mishap_at_m), C_OTHERS, maxf(1.0, left))
		Sound.play("bark" if who == "dog" else "cheer", 1.0, -4.0)
	if left <= 0.0:
		if not _seen.has("caught"):
			_seen["caught"] = true
			Sound.play("applause", 1.1, -3.0)
		return false
	var turn := fmod(_t / 2.2, 2.0)
	var k := turn if turn < 1.0 else 2.0 - turn
	var back := turn >= 1.0
	var x := CHASE_FROM_M + CHASE_LENGTH_M * k
	var y: float = race.GROUND_Y - 8.0 + 7.0 * sin(_t * 1.7)
	_place(_animal, RoadAnimal.picture(who, int(_t * RoadAnimal.FPS)), Vector2(x * race.PX_PER_M, y), back)
	_place3d(_seat_sprite(true), _animal.texture, Vector3(x + 3.0, 0, 1.2 + sin(_t * 1.7)), 24.0)
	var man := People.onlooker(7)
	if man != null:
		var behind := x + (2.4 if back else -2.4)
		var tall := man.get_height() / 1.76
		_place(_crew, man, Vector2(behind * race.PX_PER_M, y - absf(sin(_t * 12.0)) * 3.0), back, race.PX_PER_M / tall)
		_place3d(_seat_sprite(false), man, Vector3(behind + 3.0, absf(sin(_t * 12.0)) * 0.12, 1.4), tall)
	return true


## Puts a picture with its feet on `at`.
func _place(s: Sprite2D, tex: Texture2D, at: Vector2, flip: bool, k := 1.0) -> void:
	s.visible = tex != null
	if tex == null:
		return
	s.texture = tex
	s.flip_h = flip
	s.scale = Vector2.ONE * k
	s.position = (at - Vector2(tex.get_width() / 2.0, tex.get_height()) * k).round()


func _seat_sprite(animal: bool) -> Sprite3D:
	if cockpit == null or not cockpit.visible:
		return null
	var s := _animal3d if animal else _crew3d
	if s == null:
		s = Sprite3D.new()
		s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.modulate = Color(0.86, 0.86, 0.94)
		cockpit.world.add_child(s)
		if animal:
			_animal3d = s
		else:
			_crew3d = s
	return s


static func _place3d(s: Sprite3D, tex: Texture2D, at: Vector3, px_per_m: float) -> void:
	if s == null or tex == null:
		return
	s.visible = true
	s.texture = tex
	s.pixel_size = 1.0 / px_per_m
	s.offset = Vector2(0, tex.get_height() / 2.0)
	s.position = at


func _hide_animal() -> void:
	for s in [_animal, _crew, _animal3d, _crew3d]:
		if s != null:
			s.visible = false
	signs.animal = ""


func is_animal_out() -> bool:
	return _animal.visible
