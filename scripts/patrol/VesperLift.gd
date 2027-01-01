extends Node2D

# The empty mouth under the viaduct remains a straight run. The two
# snow-covered rings of the water clock turn above the old bridge.
const Clock := preload("res://scripts/effects/WaterClock.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Echo := preload("res://scripts/patrol/SplitChimes.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const HUB := [Vector2(-212, -160), Vector2(212, -224)]
const RADIUS := 118.0
const HALF := 77.0
const FLAGS := ["vesper_sun", "vesper_moon"]
const STEP := TAU / 3.0
const RATE := 0.93
const DRIFT := 632.0

var _rider: CharacterBody2D
var _phase := PI / 2.0
var _rail: Array[AnimatableBody2D] = []
var _tops: Array[CollisionShape2D] = []
var _lamps: Array[PointLight2D] = []
var _clock := Clock.new()
var _seen := [false, false]
var _echo := false
var _board := -1
var _spray := false
var _carry := -1
var _previous := Vector2.INF
var _hint := false
var _wait := 0.0


static func complete() -> bool:
	return GameManager.has_story_flag(FLAGS[0]) and GameManager.has_story_flag(FLAGS[1])


static func lay(room: Dictionary) -> void:
	if room.id != "vesper_dam":
		return
	var bridge: Vector2 = room.sections[4].landing
	room.water_clock = bridge
	room.camera = room.rect.grow_side(SIDE_TOP, 360.0)
	var vista: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for bearing in HUB:
		vista.append(bridge + bearing + Vector2.UP * RADIUS)
	room.vistas = vista


static func dress(wing) -> void:
	if not wing.route.has("water_clock"):
		return
	var pair := new()
	pair.name = "VesperLift"
	pair.position = wing.route.water_clock
	pair._rider = wing.rider
	pair.process_physics_priority = wing.rider.process_physics_priority + 1
	pair.z_index = -2
	wing.add_child(pair)
	pair._build(wing)


func _build(wing) -> void:
	_echo = Echo.paired()
	var feet := PackedVector2Array()
	for i in 2:
		var at: Vector2 = HUB[i]
		feet.append(Land.foot(wing.route.sections[4].bridge, position.x + at.x) - position)
		_seen[i] = GameManager.has_story_flag(FLAGS[i])
		for k in 3:
			var carriage := AnimatableBody2D.new()
			var floor_shape := CollisionShape2D.new()
			var tread := RectangleShape2D.new()
			tread.size = Vector2(2 * HALF, 10)
			floor_shape.shape = tread
			floor_shape.one_way_collision = true
			floor_shape.one_way_collision_margin = 3.5
			floor_shape.position.y = 5
			carriage.add_child(floor_shape)
			carriage.position = _seat(3 * i + k)
			_rail.append(carriage)
			_tops.append(floor_shape)
			add_child(carriage)
		var color := Lamp.AMBER if i == 0 else Lamp.BLUE
		_lamps.append(Lamp.spill(self, at, Vector2(425, 425), color, 0.91 if _seen[i] else 0.45, -6, -1))
	wing.lamps.append(self)
	add_child(_clock)
	_clock.mount(HUB, RADIUS, HALF, feet, _rail, _seen)
	_clock.pose(_phase, -1, 0)
	if false not in _seen:
		_warm()


func _seat(k: int, ahead := 0.0) -> Vector2:
	var i := 0 if k < 3 else 1
	var angle := (_phase + RATE * ahead) * (1 if i == 0 else -1) + (k % 3) * STEP
	return HUB[i] + Vector2.RIGHT.rotated(angle) * RADIUS


func survey_crossing(paper, id: String) -> void:
	for top in _tops:
		paper.add_rocker(id, top, HALF)


func frame(at: Vector2, focus: Vector2, half: float) -> Vector2:
	var dx := position.x - at.x
	var near := 1.0 - smoothstep(405, 965, absf(dx))
	var dy := clampf(position.y - 151.0 - at.y, -half + 146, half - 190)
	return focus.lerp(Vector2(clampf(dx * 0.32, -112, 112), dy), near)


func _standing(foot: Vector2) -> int:
	if _rider.is_on_floor():
		for k in _rail.size():
			var gap := foot - _rail[k].position
			if absf(gap.x) <= HALF + 10 and absf(gap.y) < 9:
				return k
	return -1


func _physics_process(dt: float) -> void:
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_take_trail_action() and _previous.distance_to(foot) < 134
	_previous = foot
	if absf(foot.x) > 1450:
		_board = -1
		_spray = false
		_carry = -1
		_clock.reflect(foot, -1, 0)
		return
	if not live or foot.y > -28:
		_carry = -1
	if not live or _rider.is_on_floor():
		_spray = false
	elif _board >= 0:
		_spray = true
	if live and _rider.snow_takeoff and Input.is_action_pressed("jump"):
		_cast_off(foot, dt)
	_board = _standing(foot) if live else -1
	if _board >= 0:
		var side := 0 if _board < 3 else 1
		var up := 55 if _echo else 24
		var high: bool = _rail[_board].position.y <= HUB[side].y - RADIUS + up
		if not _seen[side] and (high or _carry == side):
			_ring(side)
	elif live:
		_offer(foot, dt)
	if _carry >= 0 or _clock.beaming():
		_clock.reflect(foot, _carry, dt)
	if _rider.is_on_floor():
		_carry = -1
	# Spray from the race catches a missed transfer, but never pulls
	# a rider off the open viaduct or through a ceiling underneath it.
	if live and (_spray or (absf(foot.x) < 572 and foot.y < 0)):
		_rider.ease_descent(DRIFT if _spray else 495.0)
	_phase = fposmod(_phase + dt * RATE, TAU)
	for k in _rail.size():
		_rail[k].position = _seat(k)
	_clock.pose(_phase, _board, dt)


# Apply a single push as the skis leave the rim. The other wheel moves
# during the flight. Releasing jump or turning can still change the arc.
func _cast_off(foot: Vector2, dt: float) -> void:
	var turn := Input.get_axis("move_left", "move_right")
	var which := 0 if foot.x < 0 else 1
	if _board >= 0:
		var way := 1 if _board < 3 else -1
		if turn * way < 0.3 or foot.y > -137:
			return
		which = 1 if way > 0 else 0
	elif not _echo or not _rider._brake_held or absf(turn) > 0.15 \
			or absf(foot.y) > 26 or absf(foot.x - HUB[which].x) > 125:
		return
	var score := INF
	var push := Vector2.ZERO
	var gravity: float = _rider.gravity
	var aim := Vector2(408 * signf(turn), -390) if _board >= 0 else Vector2(0, -521)
	for time: float in [0.76, 0.86, 0.96, 1.06, 1.16]:
		for n in 3:
			var delta := _seat(3 * which + n, time) - foot
			var v := delta / time - Vector2.DOWN * gravity * 0.5 * (time + dt)
			var landing := v.y + gravity * time
			if absf(v.x) > 560 or landing < 235 or landing > DRIFT:
				continue
			var cost := v.distance_squared_to(aim)
			if cost < score:
				score = cost
				push = v
	if score < INF:
		if _board >= 0 and _seen[1 - which] and not _seen[which] and _clock.can_reflect():
			_carry = which
		_rider.velocity = push
		_rider._wind_foot = Vector2.INF
		_rider.trail_imprint.take_wind(_rider)


func _offer(foot: Vector2, dt: float) -> void:
	if _hint or not TrailOptions.values.input_hints or false not in _seen:
		return
	if absf(foot.x) > 418 or absf(foot.y) > 28 or not _rider.is_on_floor() or absf(_rider.velocity.x) > 27:
		_wait = 0
		return
	_wait += dt
	if _wait >= 0.82:
		var hud: Node = get_parent().world.get_node_or_null("HUD")
		if hud:
			hud.show_echo("跳上雪斗，随水轮升到顶。")
		_hint = true


func _ring(side: int) -> void:
	_seen[side] = true
	GameManager.set_story_flag(FLAGS[side])
	_clock.flash(side)
	_lamps[side].energy = 0.91
	SoundManager.play_home_bell(side == 1)
	if false not in _seen:
		_warm()
		GameManager.heal(24)
	SaveSystem.save()


func _warm() -> void:
	for patch in _rider.snow_patches:
		if patch.get_parent() == get_parent() and patch.kind == Patch.SLUSH and absf(patch.position.x - position.x) < 200:
			patch.kind = Patch.TRACK
			patch.queue_redraw()
