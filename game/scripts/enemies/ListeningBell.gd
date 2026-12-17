extends "res://scripts/enemies/AlpinePatrol.gd"

enum Beat { LISTEN, RING, DIVE, WHIRL, REST, RETURN }
const PIVOTS := [Vector2(249,284), Vector2(239,283), Vector2(236,282),
	Vector2(162,279), Vector2(218,251), Vector2(226,268),
	Vector2(254,279),Vector2(235,267),Vector2(218,270),
	Vector2(196,263),Vector2(234,245),Vector2(190,215),
	Vector2(264,277),Vector2(243,277),Vector2(231,277),
	Vector2(249,263),Vector2(178,255),Vector2(201,260)]
const FORKS := preload("res://assets/generated/foregrounds/mountain_relics.webp")
const EARSHOT := 303.0
const RING_TIME := 0.47
const DIVE_TIME := 0.32
const WHIRL_TIME := 0.31
var state := Beat.LISTEN
var mark: Vector2
var start: Vector2
var quiet_until := 0.0
var echo_at: Vector2
@onready var home := global_position

func _ready() -> void:
	super._ready()
	if is_instance_valid(rider):
		rider.attack_performed.connect(_hear_swing)
		rider.landed.connect(_hear_landing)

func light_origin() -> Vector2:
	return global_position

func light_strength() -> float:
	if _is_dead or state == Beat.LISTEN or not is_instance_valid(rider): return 0.0
	var near := 1.0 - smoothstep(EARSHOT, EARSHOT + 90, global_position.distance_to(rider.global_position))
	var level := 1.0
	match state:
		Beat.RING: level = smoothstep(0.0, 0.14, age)
		Beat.RETURN: level = 1.0 - smoothstep(0.0, 0.68, age)
	return level * near

func _hear_swing(_at: Vector2, _flow: float) -> void:
	_listen()

func _hear_landing(descent: float) -> void:
	if descent < 74.0 or state != Beat.LISTEN or _is_dead: return
	if not GameManager.has_story_flag("back_mountain_echo"):
		_listen()
	elif _has_target(EARSHOT):
		quiet_until = clock + 0.42
		echo_at = rider.global_position + Vector2.DOWN * 24

func _listen() -> void:
	if _is_dead or state != Beat.LISTEN or not _has_target(EARSHOT): return
	_face_rider()
	# Answer the sound at its source, even if the skier slips away in the meantime.
	mark = rider.global_position - Vector2(34.0 * face, 24.0)
	var bank := _floor_below(mark, 85.0)
	if not bank.is_empty():
		mark.y = bank.position.y - 57.0
	struck = false
	_enter(Beat.RING)
	SoundManager.play_enemy_action(self, SoundManager.Action.BELL)

func _enter(next: Beat) -> void:
	state = next
	age = 0.0
	start = global_position

func _act(_dt: float) -> void:
	if state in [Beat.RING, Beat.DIVE, Beat.WHIRL] and not _has_target(460.0):
		_enter(Beat.RETURN)
	match state:
		Beat.LISTEN:
			var bob := Vector2.UP * 6.0 * sin(clock * 2.4) * smoothstep(0.0, 0.4, age)
			move_and_collide(home + bob - global_position)
			if rider.is_on_floor() and absf(rider.velocity.x) > 275:
				_listen()
		Beat.RING:
			if age >= RING_TIME: _enter(Beat.DIVE)
		Beat.DIVE:
			var to := start.lerp(mark, smoothstep(0, DIVE_TIME, age))
			if move_and_collide(to - global_position):
				_enter(Beat.RETURN)
			elif age >= DIVE_TIME:
				_enter(Beat.WHIRL)
				SoundManager.play_enemy_action(self, SoundManager.Action.SWISH)
		Beat.WHIRL:
			if age >= 0.04 and age < 0.26 and global_position.distance_to(rider.global_position) <= 69.0:
				_hit("听霜铃 · 环切", RiderImpact.HEAVY)
			if age >= WHIRL_TIME: _enter(Beat.REST)
		Beat.REST:
			if age >= 1.1: _enter(Beat.RETURN)
		Beat.RETURN:
			move_and_collide(start.lerp(home, smoothstep(0, 0.68, age)) - global_position)
			if age >= 0.68 and home.distance_to(global_position) < 3:
				_enter(Beat.LISTEN)

func _on_hit() -> void:
	if state == Beat.LISTEN: _listen()

func take_posture_damage(_amount: int, _from := Vector2.ZERO) -> bool:
	if not _is_dead and state in [Beat.RING, Beat.DIVE]:
		_enter(Beat.REST)
		return true
	return false

func _pose(dt: float) -> void:
	var frame := motion.frame_at([0,12,13,10,6,14,1,14,6,10,13,12],clock,1.27,true)
	var roll := 0.07 * sin(clock * 2.6)
	match state:
		Beat.RING:
			frame = motion.frame_at([13,6,14,1,15,7,2,2],age,RING_TIME)
			roll = sin(age * 40.0) * 0.15
		Beat.DIVE:
			frame = motion.frame_at([2,7,15,16,3,9,11],age,DIVE_TIME)
			roll = 0.13 * face * sin(PI * age / DIVE_TIME)
		Beat.WHIRL:
			frame = motion.frame_at([11,4,11,9,10],age,WHIRL_TIME)
			roll = -face * TAU * smoothstep(0.0, WHIRL_TIME, age)
		Beat.REST:
			frame = motion.frame_at([10,17,5,8,8,8,8,8,5,17,12,13],age,1.10)
			roll = 0.13 * face * sin(10.0 * age)
		Beat.RETURN:
			frame = motion.frame_at([13,10,6,14,15,7,2,7,14,6,13,12],age,0.68)
	_hover_pose(frame,PIVOTS[frame],0.236,roll,dt)
	if state == Beat.RING:
		sprite.scale *= Vector2(1.0, 1.0 - 0.09 * sin(PI * age / RING_TIME))
	elif state == Beat.DIVE:
		sprite.scale *= Vector2(1.0 + 0.075 * sin(PI * age / DIVE_TIME), 1.0)
	if state == Beat.WHIRL: sprite.rotation = roll

func _draw() -> void:
	if _is_dead: return
	if quiet_until > clock:
		var t := (quiet_until - clock) / 0.42
		var size := Vector2(113.0 - 50.0 * t, 29.0)
		var origin := to_local(echo_at) - Vector2(size.x * 0.5, size.y)
		draw_texture_rect_region(FORKS, Rect2(origin, size), Rect2(1034,657,484,212), Color(1,1,1,t))
	if state != Beat.WHIRL: return
	var alpha := smoothstep(0.0, 0.06, age) * (1 - smoothstep(0.24, WHIRL_TIME, age))
	for angle in [0.0, PI]:
		draw_set_transform(Vector2.ZERO, sprite.rotation + angle)
		_effect(Tell.WING, Rect2(0,-58,71,116), Color(0.58,1.18,1.95,alpha))
