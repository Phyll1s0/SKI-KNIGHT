extends Node2D

# A way back onto the crossings from the floor of the pool. The school
# gathers at a planted ski. The swimmer from the cirque keeps pace even
# without a stop. At high tide the rescued char also answers a jump.
const Ice := preload("res://scripts/patrol/FossilRun.gd")
const Fish := preload("res://scripts/effects/ArcticChar.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Lesson := preload("res://scripts/ui/SlopeLesson.gd")
const Link := preload("res://scripts/patrol/SpringLink.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const RETURN := "挥剑上桥"
const WAIT := "停下引鱼"
# Aiming points on solid banks. Leave room for loose and broken ice.
const BERTHS := {"narrows": [2326, 2210], "moor_line": [8790, 9338], "head_gate": [5930, 6598], "high_tide": [5910, 6740]}
var _rider: CharacterBody2D
var _marker: Vector2
var _banks := PackedVector2Array()
var _lesson: Lesson
var _scout := Fish.new()
var _companion: Ice.Animal
var _depth_x := INF
var _clock := 0.0
var _previous := Vector2.INF
var _call := 0.0
var _air := 0.0
var _flight := 0.0
var _target := Vector2.ZERO
var _plank := false
var _ring: Sprite2D
var _spring := false
var _side := 1
var _entry := Vector2.ZERO
var _lit := 0.0


static func join_pool(pool, key: String) -> void:
	if not BERTHS.has(key): return
	var turn := new()
	turn._rider = pool._rider
	turn._marker = pool._marker
	turn._lesson = pool.get_parent().world.lesson
	turn._plank = key == "narrows"
	for x: int in BERTHS[key]:
		for shelf in pool.get_parent().route.decks:
			var edge: PackedVector2Array = shelf.surface
			if x >= edge[0].x and x <= edge[-1].x:
				turn._banks.append(Land.foot(edge, x))
				break
	turn.name = "Upstream"
	turn.process_physics_priority = pool.process_physics_priority + 1
	pool.add_child(turn)
	turn._scout.golden = true
	turn._scout.scale = Vector2.ONE * 1.12
	turn._scout.hide()
	turn.add_child(turn._scout)
	if key == "high_tide" and GameManager.has_story_flag(Link.MARK):
		turn._ring = Goods.at(turn, Goods.BUOY, turn._marker + Vector2.DOWN * 6, 76, -1)
	if GameManager.has_story_flag(Ice.MARK):
		turn._companion = Ice.Animal.new()
		turn._companion.material = null
		turn.add_child(turn._companion)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_previous, foot)
	_previous = foot
	var gap := absf(foot.x - _marker.x)
	if not live or gap > 1050:
		_call = 0.0
		_air = 0.0
		_lit = 0
		_depth_x = INF
		_spring = false
		hide()
		return
	show()
	_clock = fposmod(_clock + dt, TAU * 4)
	_lit = maxf(0, _lit - dt)
	if _air > 0.0:
		_cross(dt, foot)
	else:
		_invite(dt, foot, gap)
	_swimmers(dt, foot)
	queue_redraw()


func _invite(dt: float, foot: Vector2, gap: float) -> void:
	var on_water := _rider.is_on_floor() and absf(foot.y - Land.foot(get_parent()._bed, foot.x).y) <= 9
	var ready: bool = on_water and gap < (225 if _companion else 182) and (_companion or _rider._brake_held)
	_call = move_toward(_call, 1.0 if ready else 0.0, dt * 7.5)
	_side = _rider._facing
	var takeoff: bool = _spring and _rider.snow_takeoff
	_spring = _ring != null and on_water and gap <= 175
	if takeoff:
		_lesson.learned(get_parent().JUMP)
		_lift(foot)
		return
	if not ready:
		if _ring and on_water and gap < 325:
			_lesson.suggest(self, "jump", get_parent().JUMP)
		elif on_water and gap < 398 and (foot.x - _marker.x) * _rider.velocity.x < 0:
			_lesson.suggest(self, "attack" if _companion else "brake", RETURN if _companion else WAIT)
		return
	_lesson.learned(WAIT)
	_lesson.suggest(self, "attack", RETURN)
	var cue := foot + Vector2(42 * _side, -19)
	if not Blade.cut_reaches(_rider, to_global(cue), Vector2(22, 24)):
		return
	_lesson.learned(RETURN)
	_lift(foot)


func _lift(foot: Vector2) -> void:
	_spring = false
	_entry = foot
	_target = _banks[1 if _side > 0 else 0]
	var high := 57.0
	var g: float = _rider.gravity
	var vy := sqrt(2.0 * g * (foot.y - _target.y + high))
	_flight = (vy + sqrt(2.0 * g * high)) / g
	_rider.launch_from_sling(Vector2((_target.x - foot.x) / _flight, -vy))
	_rider.trail_imprint.take_wind(_rider)
	get_parent()._pool.spray()
	_air = 0.001
	SoundManager.play_landing_snow(0.83)


func _cross(dt: float, foot: Vector2) -> void:
	_air += dt
	if _rider.is_on_floor():
		if foot.distance_to(_target) < 79:
			_lit = 1.0
			if _plank:
				_rider.hold_at_station()
				_rider.face_passage_exit(_side < 0)
			else:
				_rider.warm_runners()
			SoundManager.play_clasp()
		_air = 0
		_call = 0
		return
	if _air > 1.85:
		_air = 0
		return
	_rider.ease_descent(460)
	# A firm landing on the central timber, within reach of the knot,
	# even if the rider was still accelerating when the fish appeared.
	if _plank:
		_rider.velocity.x = clampf((_target.x - foot.x) * 6.0, -307, 307)
	elif _air < _flight and Input.get_axis("move_left", "move_right") * _side >= 0:
		# The planted brake can consume the initial horizontal impulse.
		# Let the rising current aim for the bank only after takeoff.
		_rider.velocity.x = (_target.x - foot.x) / maxf(0.14, _flight - _air)


func _swimmers(dt: float, foot: Vector2) -> void:
	var perch := _marker + Vector2(48 * sin(_clock * 4), 58 + 9 * sin(_clock * 6))
	var sound := foot + Vector2(42 * _side, -19)
	if _ring:
		perch = _marker + Vector2(4 * cos(_clock * 4), -34 + 6 * sin(_clock * 3))
		_ring.rotation = 0.053 * sin(_clock * 3)
		_scout.scale = Vector2.ONE * (0.54 + 0.54 * maxf(_call, minf(1, _air * 6)))
	var moving := perch.lerp(sound, _call)
	var glint := (1.0 if _ring else 0.48 + 0.51 * _call) * (1.0 - _lit)
	if _air > 0:
		var turn := clampf(_air * 1.68, 0, 1)
		moving = _entry + Vector2(145 * turn * _side, 14 - 119 * sin(PI * turn) + 49 * turn)
		glint = 1.0 - smoothstep(0.44, 1.0, turn)
	_scout.visible = glint > 0
	_scout.swim(moving, _side, _clock * 10, -0.43 - 0.1 * sin(_clock * 7), 1.0 - glint)
	_scout.modulate.a = glint
	if _companion:
		# Circle below the char, then dive back from the landing. Never
		# snap across the pool when a skier turns or reaches a bank.
		var home := _marker.x + sin(_clock * 1.5) * 174
		var aim := lerpf(home, foot.x - 36 * _side, _call)
		if not is_finite(_depth_x):
			_depth_x = aim
		var side := signf(aim - _depth_x) if absf(aim - _depth_x) > 3 else signf(_companion.scale.x)
		_depth_x = move_toward(_depth_x, aim, dt * lerpf(306, 1120, _call))
		var snow := Land.foot(get_parent()._bed, _depth_x)
		var leap := sin(clampf(_air * 2.21, 0, 1) * PI)
		var depth := 112 + 14 * sin(_clock * 3) - 199 * leap
		_companion.swim(snow + Vector2.DOWN * depth, _clock, -0.11 * side, 197, 0.71 + 0.24 * glint)
		_companion.scale.x *= side


func _draw() -> void:
	if _call > 0.0:
		Glow.glow(self, _scout.position, Vector2(108, 87), Color(1, 0.75, 0.17, 0.54 * _call * _scout.modulate.a))
	if _lit > 0:
		Glow.glow(self, _target, Vector2(179, 61), Color(0.58, 1, 0.93, _lit * 0.49))
