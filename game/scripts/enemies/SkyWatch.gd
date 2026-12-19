extends "res://scripts/enemies/AlpinePatrol.gd"

enum Beat { WATCH, TELL, DIVE, EXPOSED, RETURN }
const TELL_TIME := 0.58
const FLY_TIME := 0.34
const BANK := preload("res://assets/generated/animation/sky_watch_bank.webp")
const TURN_TIME := 0.27
# Anchor the face, not the variable spread of the painted wings.
const PIVOTS := [Vector2(178,321),Vector2(166,317),Vector2(151,301),
	Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,
	Vector2(151,314),Vector2(151,315),Vector2(143,318),
	Vector2(142,225),Vector2(143,238),Vector2(142,233),
	Vector2(151,309),Vector2(132,316),Vector2(102,405),
	Vector2(161,233),Vector2(170,235),Vector2(133,232),
	Vector2(153,307),Vector2(190,301),Vector2(243,300),
	Vector2(278,257),Vector2(334,254),Vector2(355,252)]
var state := Beat.WATCH
var home: Vector2
var start: Vector2
var target: Vector2
var banking := false

func _init() -> void:
	# Side trails set their own payout after instantiation.
	gold_min = 2
	gold_max = 4

func _ready() -> void:
	home = global_position
	pose_pages.append(BANK)
	super._ready()

func _enter(next: Beat) -> void:
	start = global_position
	state = next
	age = 0.0

func _acquire() -> void:
	var gap := rider.global_position-home
	if not rider.is_on_floor() or gap.y<56 or gap.y>240 or absf(gap.x)>215: return
	if not _has_target(336): return
	var ray := PhysicsRayQueryParameters2D.create(home,rider.global_position+Vector2.UP*6,1,[get_rid()])
	if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty(): return
	target = ray.to
	var previous := face
	_face_rider()
	banking = face != previous
	struck = false
	_enter(Beat.TELL)

func _act(_dt: float) -> void:
	if state in [Beat.TELL,Beat.DIVE] and not _has_target(486): _enter(Beat.RETURN)
	match state:
		Beat.WATCH:
			var hover := Vector2(19*sin(clock*1.7),9*sin(clock*3.6))
			move_and_collide(home+hover*smoothstep(0,0.55,age)-global_position)
			if age>0.65: _acquire()
		Beat.TELL:
			var load := smoothstep(0,TELL_TIME,age)
			var draw := home + Vector2(-face * 27,-24) * sin(PI * 0.77 * load)
			move_and_collide(start.lerp(draw,load)-global_position)
			if age>=TELL_TIME:
				_enter(Beat.DIVE)
				SoundManager.play_enemy_action(self,SoundManager.Action.SWISH)
		Beat.DIVE:
			# Fold the wings and hook in from above the captured patch. A roof can stop this arc.
			var u := clampf(age/FLY_TIME,0,1)
			var next := start.bezier_interpolate(start+Vector2(face*38,-18),
				target+Vector2(-face*43,-28),target,u*u*(2.0-u))
			var blocked := move_and_collide(next-global_position) != null
			if not blocked and global_position.distance_to(rider.global_position)<43: _hit("金翼霜蛾")
			if blocked or age>=FLY_TIME: _enter(Beat.EXPOSED)
		Beat.EXPOSED:
			if age >= 0.88: _enter(Beat.RETURN)
		Beat.RETURN:
			var to := start.bezier_interpolate(start+Vector2(face*19,-55),
				home+Vector2(face*52,-27),home,smoothstep(0,0.82,age))
			move_and_collide(to-global_position)
			if age>=0.90: _enter(Beat.WATCH)

func _pose(dt: float) -> void:
	var frame := motion.frame_at([0,7,6,1,8,9,2,10,11,2,9,8,1,6],clock,0.77,true)
	var tilt := 0.046*sin(clock*5.0)
	match state:
		Beat.TELL:
			if banking and age < TURN_TIME:
				# The new heading is locked. Cross the two front views
				# before exposing the new side without extending the tell.
				frame = motion.frame_at([23,22,21,20,19,18],age,TURN_TIME)
			else:
				frame = motion.frame_at([1,6,0,13,13,12,12],age,TELL_TIME)
			tilt = -0.14*smoothstep(0,TELL_TIME,age)
		Beat.DIVE:
			frame = motion.frame_at([12,13,12,14,14,15,15],age,FLY_TIME)
			tilt = -0.14 + 0.57*sin(PI * clampf(age/FLY_TIME,0,1)) + 0.14*smoothstep(0,FLY_TIME,age)
		Beat.EXPOSED:
			frame = motion.frame_at([15,2,16,17,16,2,9,2,16,17],age,0.88)
			tilt = -0.075 * sin(age * TAU / 0.44)
		Beat.RETURN:
			frame = motion.frame_at([17,6,7,0,1,9,10,11,9,6,0,7],age,0.90)
			tilt = -0.28 * sin(PI * clampf(age/0.90,0,1))
	_hover_pose(frame,PIVOTS[frame],0.236,tilt*face,dt)
	var squash := 0.15*(1-smoothstep(0,0.22,age)) if state==Beat.EXPOSED else 0.0
	sprite.scale *= Vector2(1+squash,1-squash)
	if state==Beat.TELL:
		sprite.self_modulate = Color.WHITE.lerp(Color(1.4,1.22,0.92),smoothstep(0,TELL_TIME,age))

func _draw() -> void:
	if state!=Beat.TELL or _is_dead: return
	var t := smoothstep(0, TELL_TIME, age)
	draw_set_transform(Vector2(face * 17, 3), -0.18 * face, Vector2(-face, 1))
	_effect(Tell.WING, Rect2(-9, -9, 30, 17), Color(1.0, 0.85, 0.59, 0.65 * t))
