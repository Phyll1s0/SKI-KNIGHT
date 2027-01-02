extends "res://scripts/enemies/AlpinePatrol.gd"

# A second edge traces the FIRST glide. It does not home, cross a wall,
# or deal an extra hit to someone who already caught the leading edge.
enum Beat { GLIDE, FOLD, CROSS, POISE, ECHO, BRAKE }
const SOLES := [Vector2(235,450),Vector2(215,450),Vector2(223,446),
	Vector2(225,453),Vector2(224,454),Vector2(261,449),
	Vector2(250,455),Vector2(195,453),Vector2(224,449),
	Vector2(218,403),Vector2(199,445),Vector2(245,436),
	Vector2(232,435),Vector2(201,447),Vector2(204,449),
	Vector2(241,448),Vector2(205,424),Vector2(213,428)]
const TRACE := Color("#8adcfb")
const FOLD_TIME := 0.56
const GLIDE_TIME := 0.41
const DELAY := 0.39
var state := Beat.GLIDE
var stroke := PackedVector2Array()
var start := Vector2.ZERO
var ghost := Vector2.ZERO
var distance := 0.0

func _enter(next: Beat) -> void:
	state = next
	age = 0.0

func _prepare() -> void:
	var ground := _floor_below(global_position,77)
	if ground.is_empty(): return
	_face_rider()
	stroke = _snow_line(ground.position,face,39)
	var home: Vector2 = get_meta("combat_spawn_position")
	var limit := minf(276-(global_position.x-home.x)*face,(stroke.size()-1)*9-28)
	if limit < 81: return
	start = ground.position
	ghost = start
	distance = minf(limit,absf(rider.global_position.x-start.x)+66)
	struck = false
	velocity.x = 0
	_enter(Beat.FOLD)

func _sweep(p: Vector2, label: String) -> void:
	var d := rider.global_position-p
	if absf(d.x)<=39 and d.y<=7 and d.y>=-57: _hit(label)

func _act(dt: float) -> void:
	var target := 0.0
	if state not in [Beat.GLIDE,Beat.BRAKE] and not _has_target(438):
		# Losing the lane mid-sweep cancels the stroke. Carrying its
		# peak speed into an ordinary glide runs far beyond the warning.
		if state == Beat.CROSS:
			velocity.x = 0.0
		_enter(Beat.BRAKE)
	match state:
		Beat.GLIDE:
			face = RULES.patrol_direction(self,face,91)
			target = face*73.0
			if age>=0.52 and is_on_floor() and _has_target(254) and absf(rider.global_position.y-global_position.y)<79:
				_prepare()
				if state == Beat.FOLD: target = 0
		Beat.FOLD:
			if age>=FOLD_TIME:
				SoundManager.play_enemy_action(self,SoundManager.Action.SWISH)
				_enter(Beat.CROSS)
		Beat.CROSS:
			var ahead := distance*smoothstep(0,GLIDE_TIME,age)
			var here := (global_position.x-start.x)*face
			target = clampf((ahead-here)/dt,0.0,1080)*face
			_sweep(_on_line(stroke,here),"镜舞者 · 掠镜")
			if age>=GLIDE_TIME or not RULES.has_footing_ahead(self,face) or is_on_wall():
				distance = maxf(0,here)
				velocity.x = 0
				target = 0
				_enter(Beat.POISE)
		Beat.POISE:
			if age>=DELAY:
				SoundManager.play_enemy_action(self,SoundManager.Action.FROST)
				_enter(Beat.ECHO)
		Beat.ECHO:
			ghost = _on_line(stroke,distance*smoothstep(0,GLIDE_TIME,age))
			_sweep(ghost,"镜舞者 · 重影")
			if age>=GLIDE_TIME: _enter(Beat.BRAKE)
		Beat.BRAKE:
			if age>=1.04: _enter(Beat.GLIDE)
	velocity.x = target if state==Beat.CROSS else move_toward(velocity.x,target,950*dt)
	velocity.y += 1380*dt
	move_and_slide()
	motion.walk(self,state==Beat.GLIDE,79,dt)

func register_player_melee_hit(_flow: float) -> bool:
	if state == Beat.POISE:
		_enter(Beat.BRAKE)
		return true
	return false

func _pose(dt: float) -> void:
	var frame := 0
	var load := 0.018*sin(clock*4.6)
	match state:
		Beat.GLIDE:
			frame = _stride([6,12,1,7,13,15,14,17])
			load += 0.035*cos(motion.stride*TAU)
		Beat.FOLD:
			frame = _gather(motion.frame_at([6,17,8,16,16,2,2],age,FOLD_TIME))
			load = 0.11*smoothstep(0,FOLD_TIME,age)
		Beat.CROSS: frame = motion.frame_at([9,3,3,12,1,7],age,GLIDE_TIME)
		Beat.POISE: frame = motion.frame_at([7,13,10,4,4],age,DELAY)
		Beat.ECHO: frame = motion.frame_at([4,4,10,11],age,GLIDE_TIME)
		Beat.BRAKE:
			frame = motion.frame_at([11,5,5,5,5,16,2,8,17,6,0],age,1.04)
			load = 0.13*(1-smoothstep(0,0.42,age))
	_plant(frame,SOLES[frame],0.215,dt,0,load,0.73)

func _draw() -> void:
	if _is_dead: return
	if state == Beat.FOLD:
		draw_set_transform(Vector2(0,body.shape.get_rect().end.y),0,Vector2(-face,1))
		_effect(Tell.SPRAY,Rect2(-7,-11,32,12),Color(TRACE,smoothstep(0,FOLD_TIME,age)))
	if state in [Beat.POISE,Beat.ECHO]:
		var t := smoothstep(0,DELAY,age) if state == Beat.POISE else (1-smoothstep(0.29,GLIDE_TIME,age))
		draw_set_transform(to_local(ghost),0,Vector2(-face,1)*0.215)
		draw_texture_rect_region(resting_sheet,Rect2(-SOLES[3],Vector2(512,512)),Rect2(0,512,512,512),Color(TRACE,t*0.71))
		draw_set_transform(to_local(ghost))
		_effect(Tell.SPRAY,Rect2(-35,-25,70,29),Color(TRACE,t))
