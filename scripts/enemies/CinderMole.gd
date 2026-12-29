extends "res://scripts/enemies/AlpinePatrol.gd"

# The miner's headlamp runs along the bank toward a fixed eruption point.
enum Beat { TROT, DIG, TUNNEL, BURST, SPENT }
const SOLES := [Vector2(258,416),Vector2(250,421),Vector2(252,424),
	Vector2(226,440),Vector2(245,442),Vector2(254,441),
	Vector2(256,431),Vector2(247,429),Vector2(249,437),
	Vector2(227,447),Vector2(253,446),Vector2(253,440),
	Vector2(264,425),Vector2(248,426),Vector2(255,430),
	Vector2(264,414),Vector2(256,417),Vector2(248,415)]
const EMBER := Color("#ffab4f")
const DIG_TIME := 0.51
const TRAVEL := 0.56
@export var first_wait := 0.45
@export var territory := 236.0
var emerge_time := 0.0
var state := Beat.TROT
var path := PackedVector2Array()
var goal := Vector2.ZERO
var lamp := Vector2.ZERO
var distance := 0.0

func light_origin() -> Vector2:
	return lamp+Vector2.UP*12 if state == Beat.TUNNEL else global_position+Vector2(face*21,-15)

func light_strength() -> float:
	if _is_dead: return 0.0
	match state:
		Beat.TROT: return 0.0
		Beat.DIG: return 0.94 * smoothstep(0.0, 0.1, age)
		Beat.SPENT: return 0.94 * (1.0 - smoothstep(0.0, 0.23, age))
	return 0.94

func _enter(next: Beat) -> void:
	state = next
	age = 0.0
	if state == Beat.BURST:
		SoundManager.play_enemy_action(self,SoundManager.Action.HEAVY)
	if state == Beat.TROT: first_wait = 0.38

func _begin() -> void:
	var surface := _floor_below(global_position,63)
	if surface.is_empty(): return
	_face_rider()
	path = _snow_line(surface.position,face,29)
	var home: Vector2 = get_meta("combat_spawn_position")
	var room := minf(territory-(global_position.x-home.x)*face,9.0*(path.size()-1)-29)
	if room < 44: return
	distance = clampf(absf(rider.global_position.x-global_position.x),44,room)
	goal = _on_line(path,distance)
	if RULES.near_shelter(self,goal): return
	lamp = path[0]
	struck = false
	velocity.x = 0.0
	_enter(Beat.DIG)

func _act(dt: float) -> void:
	var target := 0.0
	velocity.y += dt*1440.0
	if age < emerge_time:
		move_and_slide()
		return
	match state:
		Beat.TROT:
			face = RULES.patrol_direction(self,face,territory*0.27)
			if emerge_time > 0.0:
				age -= emerge_time
				emerge_time = 0.0
			if age >= first_wait and is_on_floor() and _has_target(territory+10) and absf(rider.global_position.y-global_position.y)<84:
				_begin()
			if state == Beat.TROT: target = face*43.0
		Beat.DIG:
			if not _has_target(348): _enter(Beat.SPENT)
			elif age >= DIG_TIME:
				_enter(Beat.TUNNEL)
				SoundManager.play_enemy_action(self,SoundManager.Action.RUSH)
		Beat.TUNNEL:
			lamp = _on_line(path,distance*smoothstep(0,TRAVEL,age))
			var dx := lamp.x-global_position.x
			target = clampf(dx/dt,-605.0,605.0)
			if is_on_wall() or not _has_target(410) or not RULES.has_footing_ahead(self,face):
				target = 0.0
				velocity.x = 0.0
				_enter(Beat.SPENT)
			elif age >= TRAVEL:
				target = 0
				velocity.x = 0.0
				_enter(Beat.BURST)
		Beat.BURST:
			var d := rider.global_position-global_position
			if age >= 0.075 and age < 0.25 and absf(d.x)<47 and d.y > -71 and d.y<34:
				_hit("烬灯鼹 · 破雪",RiderImpact.HEAVY)
			if age > 0.36: _enter(Beat.SPENT)
		Beat.SPENT:
			if age > 0.94: _enter(Beat.TROT)
	velocity.x = target if state == Beat.TUNNEL else move_toward(velocity.x,target,dt*875)
	move_and_slide()
	motion.walk(self,state==Beat.TROT,48,dt)

func allows_patrol_contact() -> bool:
	# The first exposed frames belong to the eruption, not a weaker body graze.
	if age < emerge_time or state == Beat.TUNNEL or (state == Beat.BURST and age < 0.25): return false
	return super.allows_patrol_contact()

func has_solid_body() -> bool:
	return age >= emerge_time and state != Beat.TUNNEL and super.has_solid_body()

func take_damage(amount: int, source := Vector2.ZERO) -> void:
	if has_solid_body(): super.take_damage(amount,source)

func _on_hit() -> void:
	if state == Beat.DIG: _enter(Beat.SPENT)

func _pose(dt: float) -> void:
	var frame := 0
	var load := 0.021*sin(clock*4.6)
	match state:
		Beat.TROT:
			if age < emerge_time:
				frame = motion.frame_at([9,3,8,2,16,0],age,emerge_time)
				load = 0.80*(1.0-smoothstep(0.0,emerge_time,age))
			else:
				frame = _stride([0,14,12,6,15,1,13,7])
				load += 0.033*sin(motion.stride*TAU*2)
		Beat.DIG:
			frame = _gather(motion.frame_at([0,16,2,8,3,9,9],age,DIG_TIME))
			load = smoothstep(0.29,DIG_TIME,age)*0.8
		Beat.TUNNEL:
			frame = 3
			load = 0.80
		Beat.BURST:
			frame = motion.frame_at([9,4,10,10,4,17],age,0.36)
			load = -0.14*(1-smoothstep(0,0.23,age))
		Beat.SPENT:
			frame = motion.frame_at([17,5,5,5,5,11,16,8,0],age,0.94)
			load = 0.095*(1-smoothstep(0,0.38,age))
	_plant(frame,SOLES[frame],0.165,dt,0,load)
	sprite.visible = state != Beat.TUNNEL

func _draw() -> void:
	if _is_dead: return
	if age < emerge_time:
		draw_set_transform(Vector2(0,body.shape.get_rect().end.y))
		_effect(Tell.SPRAY,Rect2(-38,-22,76,24),Color(1,0.91,0.74,sin(PI*age/emerge_time)))
	if state == Beat.DIG:
		draw_set_transform(Vector2(0,body.shape.get_rect().end.y),0,Vector2(-face,1))
		_effect(Tell.SPRAY,Rect2(-6,-14,33,16),Color(EMBER,smoothstep(0,DIG_TIME,age)))
	if state == Beat.TUNNEL:
		draw_set_transform(to_local(lamp),0,Vector2(-face,1))
		_effect(Tell.SPRAY,Rect2(-23,-22,64,28))
		_effect(Tell.GEODE,Rect2(-7,-13,15,15),EMBER)
	if state == Beat.BURST:
		draw_set_transform(to_local(goal))
		_effect(Tell.SHARDS,Rect2(-48,-49,96,55),Color(1,0.9,0.76,1-smoothstep(0.1,0.35,age)))
