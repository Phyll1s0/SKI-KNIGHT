extends CharacterBody2D

enum Kind { REEL, CALIPER, BELL }
enum Beat { PATROL, PREPARE, STRIKE, REST, HURT }
const ART := preload("res://assets/sprites/mine_machines.svg")
const RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const PREP := [0.48,0.57,0.64]
const ACTIVE := [0.43,0.34,0.84]
const NAMES := ["缆轮车","量冰钳","凿冰钟"]
@export var kind: Kind = Kind.REEL
@export var max_hp := 48
@export var attack_damage := 10
var hp := 48
var _is_dead := false
var beat := Beat.PATROL
var age := 0.0
var face := 1
var stride := 0.0
var compression := 0.0
var tagged := false
var cooldown := 0.65
var player: CharacterBody2D

func _ready() -> void:
	add_to_group("enemy")
	RULES.register_spawn(self)
	hp = max_hp

func _enter(next: Beat) -> void:
	beat = next
	age = 0
	if next==Beat.STRIKE:
		tagged = false
		if kind==Kind.BELL:
			velocity = Vector2(face*102,-277)
	if next==Beat.REST:
		cooldown = 1.15

func _physics_process(dt: float) -> void:
	if _is_dead:
		return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	age += dt
	cooldown = maxf(0,cooldown-dt)
	velocity.y += 980*dt
	var target := 0.0
	match beat:
		Beat.PATROL:
			face = RULES.patrol_direction(self,face,96)
			target = face*[41,26,31][kind]
			if is_instance_valid(player) and is_on_floor() and cooldown==0:
				var to := player.global_position-global_position
				if absf(to.x)<[175,137,112][kind] and absf(to.y)<44 and RULES.can_chase(self,player,120):
					face = 1 if to.x>=0 else -1
					_enter(Beat.PREPARE)
					target = 0
		Beat.PREPARE:
			if age>=PREP[kind]:
				_enter(Beat.STRIKE)
		Beat.STRIKE:
			if kind==Kind.REEL:
				target = face*285.0
				if RULES.patrol_direction(self,face,230)!=face:
					_enter(Beat.REST)
					target = 0
			elif kind==Kind.BELL:
				target = velocity.x
			if kind!=Kind.BELL and age>=ACTIVE[kind]:
				_enter(Beat.REST)
				target = 0
		Beat.REST,Beat.HURT:
			if age>=(0.67 if beat==Beat.REST else 0.22):
				_enter(Beat.PATROL)
	velocity.x = move_toward(velocity.x,target,dt*(970 if beat==Beat.STRIKE else 460))
	move_and_slide()
	stride += velocity.x*dt/11.0
	if beat==Beat.STRIKE:
		if kind==Kind.BELL:
			if age>0.08 and is_on_floor():
				_touch(global_position+Vector2.DOWN*15,77,32)
				_enter(Beat.REST)
		elif kind==Kind.CALIPER:
			_touch(global_position+Vector2(face*_tool_reach(),0),24,25)
		else:
			_touch(global_position+Vector2(face*25,1),26,23)
	var pose := smoothstep(0,PREP[kind],age) if beat==Beat.PREPARE else (-0.60 if beat==Beat.STRIKE else 0.0)
	compression = lerpf(compression,pose,1-exp(-14*dt))
	queue_redraw()

func _tool_reach() -> float:
	if beat==Beat.STRIKE:
		return 24.0 + 100.0*sin(PI*clampf(age/ACTIVE[kind],0,1))
	return 24.0

func _touch(at: Vector2,rx: float,ry: float) -> void:
	if tagged or not is_instance_valid(player):
		return
	var d := player.global_position-at
	if absf(d.x)<=rx and absf(d.y)<=ry:
		tagged = true
		player.take_damage(attack_damage, global_position, NAMES[kind], RiderImpact.HEAVY if kind==Kind.BELL else RiderImpact.LIGHT)

func take_damage(amount: int,source := Vector2.ZERO) -> void:
	if _is_dead:
		return
	hp -= amount
	if hp<=0:
		_is_dead = true
		GameManager.gain_exp(18)
		GameManager.drop_gold(4,get_parent(),global_position)
		GameManager.on_enemy_killed()
		set_physics_process(false)
		set_deferred("collision_layer",0)
		var fade := create_tween()
		fade.tween_property(self,"modulate:a",0.0,0.18)
		fade.tween_callback(queue_free)
	else:
		velocity.x = signf(global_position.x-source.x)*73.0
		cooldown = 0.62
		_enter(Beat.HURT)
	queue_redraw()

func _draw() -> void:
	var ink := Color("#344c55")
	var copper := Color("#d0a374")
	var flash := Color("#ffedc9") if beat==Beat.HURT and age<0.07 else Color.WHITE
	draw_set_transform(Vector2.ZERO,0,Vector2(face,1))
	for side in [-1,1]:
		var step := stride + (PI if side==1 else 0.0)
		var hub := Vector2(side*15,9)
		if kind==Kind.REEL:
			draw_circle(hub,9,ink,true,-1,true)
			draw_arc(hub,7,0,TAU,20,copper,2,true)
			draw_line(hub-Vector2.from_angle(step)*6,hub+Vector2.from_angle(step)*6,copper,2,true)
		else:
			var foot := Vector2(side*17+sin(step)*4,18-maxf(0,cos(step))*minf(absf(velocity.x)/16.0,3))
			var knee := hub+Vector2(side*6,-4+compression*4)
			draw_polyline(PackedVector2Array([hub+Vector2(0,-9),knee,foot]),ink,5,true)
			draw_line(foot-Vector2(4,1),foot+Vector2(7,-1),copper,3,true)
	var body := Vector2(-compression*3,compression*5+cos(stride*2)*0.65)
	draw_texture_rect_region(ART,Rect2(body+Vector2(-39,-46),Vector2(78,66)),Rect2(kind*96,0,96,80),flash)
	if kind==Kind.CALIPER:
		var end := Vector2(_tool_reach(),0)
		draw_line(body+Vector2(14,0),end,ink,6,true)
		draw_polyline(PackedVector2Array([end+Vector2(9,-8),end,end+Vector2(10,5)]),copper,3,true)
	if beat==Beat.PREPARE:
		draw_circle(body+Vector2(10,-13),2.5+3.0*compression,Color("#ffe29c"),true,-1,true)
		draw_line(Vector2(22,16),Vector2(22+compression*[97,100,60][kind],16),Color("#f0c489a8"),1.6,true)
	if kind==Kind.BELL and beat==Beat.REST and age<0.21:
		var t := age/0.21
		draw_arc(Vector2(0,17),maxf(2,77*t),PI,TAU,38,Color(0.72,0.94,1,1-t),2.5,true)
