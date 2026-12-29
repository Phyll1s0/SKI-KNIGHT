extends "res://scripts/systems/HomewardMentor.gd"

# Follow the actual ski contacts, including jumps to the upper route. No body,
# interaction target or pathfinding: the mentor cannot set off a switch.
const Powder := preload("res://scripts/player/RiderVfx.gd")
const GAP := 126.0
const ROOMS := ["snow_king_arena", "new_snow_descent", "summit_ribbon"]
var _rider
var _path: Array[Vector4] = []
var _distance := 0.0
var _rest := 0.0
var _speed := 0.0
var _drift := 0.0


func _ready() -> void:
	super._ready()
	_rider = get_parent()._player
	_wear_skis = true
	z_index = 1
	modulate = Color(0.88,0.96,1.0,0.0)
	hide()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_rider) or _rider._is_dead or _rider.is_traversing_depth() \
			or get_parent()._active_map_room_id not in ROOMS or _rider.position.x < 3200:
		_clear()
		return
	var boots: Vector2 = _rider.position
	var planted: bool = _rider.is_on_floor()
	boots.y += _rider._skis.foot_y if planted else 24.0
	var pitch: float = _rider._skis.bank_angle if planted else clampf(_rider.velocity.y*0.00055,-0.4,0.4)
	var step := Vector4(boots.x,boots.y,pitch,0.0 if planted else 1.0)
	if _path.is_empty():
		_path.append(step)
		return
	var last := Vector2(_path.back().x,_path.back().y)
	var stride := boots.distance_to(last)
	if stride > 72.0:
		_clear()
		return
	if stride >= 2.0:
		_path.append(step)
		_distance += stride
	if not visible:
		if _distance < GAP:
			return
		show()
		position = Vector2(_path[0].x,_path[0].y)
	var start := position
	while _path.size() > 1:
		var next := Vector2(_path[1].x,_path[1].y)
		var arc := position.distance_to(next)
		if _distance - arc < GAP and (stride >= 2.0 or _path[0].w == 0.0 or start.distance_to(position) > 6.0):
			break
		_distance -= arc
		_path.pop_front()
		position = next
	rotation = lerp_angle(rotation,_path[0].z,1.0-exp(-19.0*delta))
	var motion := position.x - start.x
	if absf(motion) > 0.8:
		facing = signf(motion)
	_rest = _rest + delta if position == start else 0.0
	_speed = lerpf(_speed, absf(motion)/delta, 1.0-exp(-9.0*delta))
	var alpha := smoothstep(38.0,98.0,boots.distance_to(position))
	modulate.a = move_toward(modulate.a,alpha,delta*4)
	var airborne := pose == Pose.LEAP
	_choose_pose()
	_tilt = lerpf(_tilt,0.06 if pose == Pose.PUSH else -0.03,1.0-exp(-6.0*delta))
	_drift = maxf(0.0,_drift - delta)
	if modulate.a > 0.72 and pose != Pose.LEAP and (airborne or (_speed > 175 and _drift <= 0.0)):
		var strength := clampf(_speed/1220.0,0.21,0.55)
		Powder.snow_plume(get_parent(),global_position,strength,airborne,-facing,rotation,false,true)
		_drift = 0.09


func _choose_pose() -> void:
	if _path[0].w > 0.0:
		pose = Pose.LEAP
	elif _rest > 0.54:
		pose = Pose.STILL
	elif _rest > 0.11:
		pose = Pose.STOP
	elif _speed > 620:
		pose = Pose.TUCK
	elif _speed > 435:
		pose = Pose.CARVE
	elif _speed > 196:
		pose = Pose.GLIDE
	else:
		pose = Pose.PUSH


func _clear() -> void:
	if _path.is_empty():
		return
	hide()
	_path.clear()
	modulate.a = 0.0
	_distance = 0.0
	_rest = 0.0
	_speed = 0.0
	_drift = 0.0
	pose = Pose.STILL
