extends Node2D

# Jump from the hollow and hold the brake in the air to catch a silk.
# Stay on through the apex to change banks. Only a lit upswing throws.
const Land := preload("res://scripts/patrol/Relief.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Bar := preload("res://scripts/effects/SilkBar.gd")
const RIGS := {"fray_cliff": 14275, "wind_mill": 5956, "dyer_hall": 5590, "red_card": 13430}
# Open the arch around the stroke without touching the snow or its collider.
const BAY := {"fray_cliff": 904.0, "wind_mill": 1010.0, "dyer_hall": 530.0, "red_card": 627.0}
const TAKE := "起跳抓绸"
const SEND := "松手上桥"
const HUB := 34.0
const HAND := Vector2.UP * 41.0
var _rider: CharacterBody2D
var _rail: PackedVector2Array
var _rig := Bar.new()
var _length := 0.0
var _handle := Vector2.ZERO
var _last := Vector2.INF
var _seated := false
var _ready_hand := false
var _arc := 0.0
var _omega := 0.0
var _radius := 0.0
var _side := 0
var _glow := 0.0
var _tick := 0.0
var _cushion := 0.0


static func bay_width(key: String, edge: PackedVector2Array, normal: float) -> float:
	if RIGS.has(key) and edge[0].x < RIGS[key] and edge[-1].x > RIGS[key]:
		return BAY[key]
	return normal


static func dress(wing) -> void:
	var key: String = wing.route.id
	if not RIGS.has(key):
		return
	var x: float = RIGS[key]
	for deck: Dictionary in wing.route.decks:
		var rail: PackedVector2Array = deck.surface
		if rail[0].x >= x or rail[-1].x <= x or deck.has("fold"):
			continue
		var silk := new()
		silk.name = "SilkSwing"
		silk.position = Land.foot(rail, x) + Vector2.DOWN * HUB
		silk._length = Land.foot(wing.ground, x).y - silk.position.y - 122.0
		silk._handle = Vector2.DOWN * silk._length
		silk._rail = rail
		silk._rider = wing.rider
		silk.z_index = -1
		silk.process_physics_priority = wing.rider.process_physics_priority + 2
		wing.add_child(silk)
		silk.add_child(silk._rig)
		silk._rig.weave(key in ["dyer_hall", "wind_mill"])
		silk._rig.follow(silk._handle, 0, false)
		return


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_last, foot, 90)
	_last = foot
	if not live or absf(foot.x) > 1090:
		_seated = false
		_ready_hand = false
		_cushion = 0.0
		_side = 0
	if absf(foot.x) > 1600:
		return
	_tick = fposmod(_tick + dt, TAU * 4)
	if _rider.is_on_floor():
		_cushion = 0.0
		_seated = false
		_side = 0
		_ready_hand = live and absf(foot.x) < 425 and foot.y > _length + 40
		if _ready_hand and (absf(foot.x) < 110 or foot.x * _rider.velocity.x < 0):
			get_parent().world.lesson.suggest(self, "brake", TAKE)
	elif _cushion > 0.0:
		_cushion -= dt
		_rider.ease_descent(489)
	var hand := foot + HAND
	if _ready_hand and _rider._brake_held and not _rider._is_attacking and not _rider.is_on_floor() \
			and _rider.velocity.y < -85 and absf(hand.y - _handle.y) < 43 and absf(hand.x - _handle.x) < 68:
		_catch(hand)
	if _seated:
		if _rider._is_attacking or _rider._double_jump_used:
			_seated = false
			_side = 0
		elif _rider._brake_held:
			_swing(hand, dt)
		else:
			_release(foot)
	var rest := Vector2(sin(_tick * 2.25) * 11, _length)
	_handle = to_local(_rider.hold_bar()) if _seated else _handle.move_toward(rest, 440 * dt)
	var shine := 1.0 if _side != 0 else 0.0
	if _ready_hand and Gifts.active(Gifts.LAMP):
		shine = 0.48 + 0.18 * sin(6 * _tick)
	_glow = move_toward(_glow, shine, dt * 8)
	_rig.follow(_handle, _glow, _seated)


func _catch(hand: Vector2) -> void:
	_ready_hand = false
	_seated = true
	_rider._wind_foot = Vector2.INF
	_arc = clampf(atan2(hand.x, hand.y), -0.63, 0.63)
	_radius = hand.length()
	var side := signf(_rider.velocity.x) if absf(_rider.velocity.x) > 45 else float(_rider._facing)
	# Bank the incoming speed as swing height. The spring in the drum
	# supplies a short stroke even when jumping vertically from rest.
	var peak := lerpf(1.09, 1.35, smoothstep(20, 525, absf(_rider.velocity.x)))
	_omega = side * sqrt(2.0 * _rider.gravity / _length * (cos(_arc) - cos(peak)))
	get_parent().world.lesson.learned(TAKE)
	SoundManager.play_clasp()


func _swing(hand: Vector2, dt: float) -> void:
	_cushion = 1.9
	_omega -= dt * _rider.gravity * sin(_arc) / _length
	_arc += _omega * dt
	_radius = move_toward(_radius, _length, 257 * dt)
	var at := Vector2(sin(_arc), cos(_arc)) * _radius
	# Drive the next physical step. Collision and jump cuts stay with the skier.
	_rider.velocity = ((at - hand) / dt).limit_length(656) - Vector2.DOWN * _rider.gravity * dt
	var threshold := 0.40 if Gifts.active(Gifts.KITE) else 0.72
	if absf(_arc) < threshold:
		_side = 0
	elif _side == 0:
		_side = 1 if _arc > 0 else -1
		SoundManager.play_clasp()
	if _side != 0:
		get_parent().world.lesson.suggest(self, "brake", SEND)


func _release(foot: Vector2) -> void:
	_seated = false
	if _side == 0:
		return
	var x := position.x + foot.x
	var margin := x - _rail[0].x if _side < 0 else _rail[-1].x - x
	var reach := clampf((margin - 115.0) / 1.38, 115, 396)
	var speed := minf(246.0 + 0.34 * absf(_rider.velocity.x), reach)
	var turn := Land.foot(_rail, x + _side * speed).y
	var lift := maxf(position.y + foot.y - turn + 53.0, 100.0)
	_rider.launch_from_sling(Vector2(_side * speed, -sqrt(2.0 * _rider.gravity * lift)))
	_side = 0
	get_parent().world.lesson.learned(SEND)
	SoundManager.play_player_jump()
