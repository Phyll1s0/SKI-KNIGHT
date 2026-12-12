extends CharacterBody2D

const RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const FLASH := preload("res://scenes/effects/HitEffect.tscn")
# Anchor the face, not the variable spread of the painted wings.
const PIVOTS := [Vector2(178,321),Vector2(166,317),Vector2(151,301),
	Vector2(253,252),Vector2(244,242),Vector2(242,237)]
enum Beat { WATCH, TELL, DIVE, EXPOSED, RETURN }
@export var lantern := false
var max_hp := 47
var attack_damage := 13
var exp_reward := 22
var gold_min := 2
var gold_max := 4
var hp: int
var _is_dead := false
var state := Beat.WATCH
var age := 0.0
var clock := 0.0
var home: Vector2
var start: Vector2
var launch: Vector2
var target: Vector2
var struck := false
@onready var sprite: Sprite2D = $Sprite2D
@onready var rider: CharacterBody2D = get_parent().get_node("Player")

func _ready() -> void:
	if lantern:
		max_hp = 76
		attack_damage = 19
	preload("res://scripts/systems/EnemyStageScaling.gd").apply(self,[&"attack_damage"])
	hp = max_hp
	home = global_position
	RULES.register_spawn(self)
	_pose()

func allows_patrol_contact() -> bool:
	return state == Beat.WATCH

func _enter(next: Beat) -> void:
	start = global_position
	state = next
	age = 0.0
	queue_redraw()

func _clear(a: Vector2, b: Vector2) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(a,b,1,[get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func _acquire() -> void:
	var gap := rider.global_position-home
	if not rider.is_on_floor() or gap.y<56 or gap.y>240 or absf(gap.x)>215: return
	if not RULES.can_chase(self,rider,240) or rider.is_traversing_depth(): return
	target = rider.global_position + Vector2.UP*6
	launch = Vector2(target.x,home.y) if lantern else home
	if not _clear(global_position,launch) or not _clear(launch,target): return
	sprite.flip_h = gap.x>0
	struck = false
	_enter(Beat.TELL)

func _physics_process(dt: float) -> void:
	if _is_dead or not is_instance_valid(rider): return
	clock += dt
	age += dt
	if state == Beat.WATCH and home.distance_squared_to(rider.global_position)>1000000: return
	if state in [Beat.TELL,Beat.DIVE] and (rider.is_traversing_depth() or not RULES.can_chase(self,rider,240)):
		_enter(Beat.RETURN)
	match state:
		Beat.WATCH:
			global_position = home + Vector2(19*sin(clock*1.7),9*sin(clock*3.6))
			if age>0.65: _acquire()
		Beat.TELL:
			var duration := 0.88 if lantern else 0.58
			global_position = start.lerp(launch,smoothstep(0,duration*0.68,age))
			queue_redraw()
			if age>=duration:
				_enter(Beat.DIVE)
				SoundManager.play_enemy_action(self,SoundManager.Action.HEAVY if lantern else SoundManager.Action.SWISH)
		Beat.DIVE:
			var t := clampf(age/(0.24 if lantern else 0.34),0,1)
			var next := start.lerp(target,t*t if lantern else smoothstep(0,1,t))
			var blocked := move_and_collide(next-global_position) != null
			var d := rider.global_position-global_position
			var contact := (t>=1 and absf(d.x)<72 and absf(d.y)<42) if lantern else d.length()<43
			if not blocked and contact and not struck and _clear(global_position,rider.global_position):
				struck = true
				rider.take_damage(attack_damage,global_position,"青焰悬灯" if lantern else "金翼霜蛾")
			if blocked or t>=1: _enter(Beat.EXPOSED)
		Beat.EXPOSED:
			if age >= (1.16 if lantern else 0.88): _enter(Beat.RETURN)
		Beat.RETURN:
			# Retrace the attack, including the lantern's horizontal approach.
			global_position = start.lerp(launch,smoothstep(0,0.45,age)).lerp(home,smoothstep(0.45,0.9,age))
			if age>=0.90: _enter(Beat.WATCH)
	_pose()

func _pose() -> void:
	var frame := [0,1,2,1][int(clock*12)%4] as int
	if lantern:
		frame = 3
		match state:
			Beat.TELL: frame = 4 if age<0.48 else 5
			Beat.DIVE: frame = 5
			Beat.EXPOSED: frame = 4 if age<0.18 else 3
	elif state == Beat.DIVE: frame = 1
	elif state == Beat.EXPOSED: frame = 2
	sprite.frame = frame
	sprite.offset = Vector2(256,256)-PIVOTS[frame]
	if sprite.flip_h: sprite.offset.x *= -1
	var squash := 0.17*(1-smoothstep(0,0.22,age)) if state==Beat.EXPOSED else 0.0
	sprite.scale = Vector2(1+squash,1-squash)*(0.203 if lantern else 0.236)
	sprite.self_modulate = Color(1.24,1.12,0.96) if state==Beat.TELL else Color.WHITE

func _draw() -> void:
	if state!=Beat.TELL or _is_dead: return
	var foot := to_local(target)+Vector2.DOWN*29
	var tint := Color("#70ffdf") if lantern else Color("#ffb450")
	var radius := 72 if lantern else 39
	var t := smoothstep(0,0.88 if lantern else 0.58,age)
	draw_line(foot-Vector2(radius,0),foot+Vector2(radius,0),Color("#232435"),7,true)
	draw_line(foot-Vector2(radius,0),foot+Vector2(radius,0),tint,3,true)
	for side in [-1,1]:
		var at := foot+Vector2(side*radius*(1-t),-3)
		draw_line(at,at+Vector2.UP*(6+12*t),tint,3,true)

func take_damage(amount: int, from: Vector2 = Vector2.ZERO) -> void:
	if _is_dead: return
	var effect := FLASH.instantiate()
	get_parent().add_child(effect)
	effect.strike(global_position,from)
	hp -= amount
	if hp>0: return
	_is_dead = true
	set_deferred("collision_layer",0)
	queue_redraw()
	GameManager.gain_exp(exp_reward)
	GameManager.drop_gold(randi_range(gold_min,gold_max),get_parent(),global_position)
	GameManager.on_enemy_killed()
	var fade := create_tween()
	fade.tween_property(self,"modulate:a",0.0,0.22)
	fade.tween_callback(queue_free)
