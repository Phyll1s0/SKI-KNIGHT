extends "res://scripts/enemies/AlpinePatrol.gd"

enum Kind { REEL, CALIPER, BELL }
enum Beat { PATROL, PREPARE, STRIKE, REST, HURT }
const PREP := [0.48,0.57,0.64]
const ACTIVE := [0.43,0.34,0.84]
const NAMES := ["缆轮车","量冰钳","凿冰钟"]
const SCALE := [0.174,0.151,0.153]
# Measured travel per cycle, independent of the patrol and strike timers.
const STEP := [34, 29, 31]
const WALK := [
	[12,0,14,6,1,12,13,1,6,0],
	[0,12,1,13,7,6,14,6,12,0],
	[0,6,12,1,13,7,14,6,0],
]
const WIND := [
	[0,14,15,8,2,15,15],
	[0,12,14,8,15,15,2,2],
	[0,6,14,15,8,2,2,2],
]
const ATTACK := [
	[15,9,16,3,16,3,9],
	[15,16,9,3,3,9,16,17],
	[7,3,9,16,10,16,3,17],
]
const SETTLE := [
	[17,4,4,17,14,10,5,11,12,0],
	[17,5,5,17,15,8,14,12,0],
	[4,4,15,2,15,8,11,5,6,0],
]
const SOLES := [
	[Vector2(282,422),Vector2(282,423),Vector2(282,424),
		Vector2(282,415),Vector2(282,414),Vector2(282,416),
		Vector2(277,430),Vector2(277,434),Vector2(277,451),
		Vector2(277,417),Vector2(277,417),Vector2(277,417),
		Vector2(292,427),Vector2(283,427),Vector2(279,427),
		Vector2(295,426),Vector2(281,424),Vector2(276,426)],
	[Vector2(260,462),Vector2(267,462),Vector2(265,463),
		Vector2(298,442),Vector2(272,441),Vector2(268,440),
		Vector2(262,460),Vector2(262,461),Vector2(262,462),
		Vector2(262,446),Vector2(262,446),Vector2(262,446),
		Vector2(253,457),Vector2(243,461),Vector2(234,459),
		Vector2(271,441),Vector2(263,444),Vector2(235,442)],
	[Vector2(266,448),Vector2(258,444),Vector2(262,450),
		Vector2(265,417),Vector2(266,455),Vector2(262,451),
		Vector2(260,453),Vector2(260,447),Vector2(260,449),
		Vector2(260,444),Vector2(260,442),Vector2(260,459),
		Vector2(274,457),Vector2(256,450),Vector2(249,447),
		Vector2(266,456),Vector2(225,413),Vector2(225,446)]
]
@export var kind: Kind = Kind.REEL
var beat := Beat.PATROL
var cooldown := 0.65
var player: CharacterBody2D

func _ready() -> void:
	gold_min = 2
	gold_max = 4
	player = rider
	super._ready()

func light_origin() -> Vector2:
	return global_position + Vector2(face*14,-8)

func light_strength() -> float:
	if _is_dead: return 0.0
	match beat:
		Beat.PREPARE: return lerpf(0.2,0.92,smoothstep(0,PREP[kind]*0.55,age))
		Beat.STRIKE: return 0.92
		Beat.REST: return lerpf(0.92,0.20,smoothstep(0,0.43,age))
	return 0.2

func allows_patrol_contact() -> bool:
	return beat == Beat.PATROL

func _enter(next: Beat) -> void:
	beat = next
	age = 0.0
	if next == Beat.STRIKE:
		struck = false
		if kind == Kind.BELL:
			velocity = Vector2(face*102,-277)
		else:
			SoundManager.play_enemy_action(self,SoundManager.Action.RUSH if kind==Kind.REEL else SoundManager.Action.SWISH)
	if next == Beat.REST: cooldown = 1.15

func _act(dt: float) -> void:
	cooldown = maxf(0,cooldown-dt)
	velocity.y += 980*dt
	var target := 0.0
	match beat:
		Beat.PATROL:
			face = RULES.patrol_direction(self,face,96)
			target = face*[41,26,31][kind]
			if is_instance_valid(player) and is_on_floor() and cooldown==0:
				var to := player.global_position-global_position
				if absf(to.x)<[175,137,112][kind] and absf(to.y)<44 and _has_target(254):
					face = 1 if to.x>=0 else -1
					_enter(Beat.PREPARE)
					target = 0
		Beat.PREPARE:
			if age>=PREP[kind]: _enter(Beat.STRIKE)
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
			if age>=(0.75 if beat==Beat.REST else 0.24): _enter(Beat.PATROL)
	velocity.x = move_toward(velocity.x,target,dt*(970 if beat==Beat.STRIKE else 460))
	move_and_slide()
	motion.walk(self,beat==Beat.PATROL,STEP[kind],dt)
	if beat==Beat.STRIKE:
		if kind==Kind.BELL:
			if age>0.08 and is_on_floor():
				SoundManager.play_enemy_action(self,SoundManager.Action.HEAVY)
				_touch(global_position+Vector2.DOWN*15,77,32)
				_enter(Beat.REST)
		elif kind==Kind.CALIPER:
			_touch(global_position+Vector2(face*_tool_reach(),0),24,25)
		else:
			_touch(global_position+Vector2(face*25,1),26,26)

func _tool_reach() -> float:
	if beat==Beat.STRIKE:
		return 24.0 + 100.0*sin(PI*clampf(age/ACTIVE[kind],0,1))
	return 24.0

func _touch(at: Vector2, rx: float, ry: float) -> void:
	if struck or not is_instance_valid(player) or not RULES.share_lane(self,player): return
	var d := player.global_position-at
	if absf(d.x)<=rx and absf(d.y)<=ry and RULES.can_chase(self,player,284):
		struck = true
		player.take_damage(attack_damage,global_position,NAMES[kind],RiderImpact.HEAVY if kind==Kind.BELL else RiderImpact.LIGHT)

func _on_hit() -> void:
	cooldown = 0.62
	_enter(Beat.HURT)

func _pose(dt: float) -> void:
	var frame := 0
	var lean := 0.0
	var load := 0.0
	match beat:
		Beat.PATROL:
			frame = _stride(WALK[kind])
			var transfer := sin(motion.stride * TAU)
			lean = transfer * 0.028
			load = 0.026 * transfer * transfer
		Beat.PREPARE:
			frame = _gather(motion.frame_at(WIND[kind],age,PREP[kind]))
			load = smoothstep(0,PREP[kind],age)*0.08
			lean = -load
		Beat.STRIKE:
			frame = motion.frame_at(ATTACK[kind],age,0.55 if kind==Kind.BELL else ACTIVE[kind])
			lean = 0.06
		Beat.REST:
			frame = motion.frame_at(SETTLE[kind],age,0.75)
			load = 0.12*(1.0-smoothstep(0,0.27,age))
		Beat.HURT:
			frame = motion.frame_at([5,5,11,0],age,0.24)
			load = 0.065*(1.0-smoothstep(0,0.24,age))
	_plant(frame,SOLES[kind][frame],SCALE[kind],dt,lean,load,0.79)
	if beat==Beat.PREPARE:
		sprite.self_modulate = Color.WHITE.lerp(Color(1.51,1.25,1.09),smoothstep(0,PREP[kind],age))

func _draw() -> void:
	if _is_dead: return
	draw_set_transform(Vector2.ZERO,0,Vector2(-face,1))
	if beat==Beat.PREPARE:
		var t := smoothstep(0,PREP[kind],age)
		var gap: float = [100,124,58][kind]
		_effect(Tell.SPRAY,Rect2(-gap-18,16-18*t,36,21*t), Color(1,0.77,0.43,t))
	if kind==Kind.BELL and beat==Beat.REST and age<0.26:
		_effect(Tell.SHARDS,Rect2(-77,-32,154,56),Color(1,1,1,1-age/0.26))
	if kind==Kind.CALIPER and beat==Beat.STRIKE:
		# Extend the actual brass slide and measuring jaw to their collision point.
		var reach := _tool_reach()
		draw_texture_rect_region(resting_sheet,Rect2(-reach,-3,reach-18,6),Rect2(191,814,45,31))
		draw_texture_rect_region(resting_sheet,Rect2(-reach-12,-19,27,28),Rect2(27,714,158,163))
