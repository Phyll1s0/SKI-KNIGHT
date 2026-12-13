extends Node2D

# Pivot, toothed wheel, double cable and striking surface all follow one arc.
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
const Contact := preload("res://scripts/effects/SteelContact.gd")
var rider: CharacterBody2D
var latch: String
var speed := 2.7
var arc := 0.95
var angle := 0.0
var _time := 0.0
var _hoisted := 0.0
var _lift_angle := 0.0
var _gear: Sprite2D
var _hammer: Sprite2D
var _arm := Node2D.new()
var _last_side := 0

func _ready() -> void:
	_gear = Brass.piece(self,Brass.WHEEL,Vector2.ZERO,103)
	add_child(_arm)
	_hammer = Brass.piece(_arm,Brass.STRIKER,Vector2.DOWN*175,93,Vector2(0.5,0.08))
	_arm.draw.connect(_rope)
	_gear.z_index = 1
	if GameManager.has_story_flag(latch):
		_hoisted = 1.0
		_settle(1.0)
		set_physics_process(false)
	else:
		_move(arc)
		_last_side = 1

func _rope() -> void:
	var hook := _hammer.position
	for offset in [-5,5]:
		var root := Vector2(offset,0)
		var end := hook + root * 0.72
		_arm.draw_line(root,end,Color("#261e1a"),5.0,true)
		_arm.draw_line(root,end,Color("#94633b"),2.9,true)
		_arm.draw_line(root-Vector2.RIGHT,end-Vector2.RIGHT,Color("#ebcb8a"),0.85,true)

func _move(value: float) -> void:
	angle = value
	_arm.rotation = value
	_gear.rotation = value*0.71-_hoisted*3.0

func _settle(t: float) -> void:
	var s := smoothstep(0,1,t)
	_move(_lift_angle*(1.0-s)+sin(t*TAU)*0.52*(1.0-s))
	_hammer.position.y = lerpf(175,28,s)
	_hammer.self_modulate = Color(1.38,1.12,0.60).lerp(Color("#598cbe"),s)
	_arm.queue_redraw()

func head() -> Vector2:
	return _arm.to_global(_hammer.position+Vector2.DOWN*50)

func _physics_process(dt: float) -> void:
	if _hoisted > 0.0:
		_hoisted = minf(1.0,_hoisted+dt*1.25)
		_settle(_hoisted)
		if _hoisted >= 1: set_physics_process(false)
		return
	if not is_instance_valid(rider) or rider.is_traversing_depth(): return
	var distance := rider.global_position-global_position
	if absf(distance.x)>720 or absf(distance.y-260)>490: return
	_time += dt
	_move(cos(_time*speed)*arc)
	var side := signi(roundi(angle*100.0))
	if side != 0 and side != _last_side:
		SoundManager.play_enemy_action(self,SoundManager.Action.SWISH)
		_last_side = side
	_hammer.self_modulate = Color.WHITE.lerp(Color(1.50,1.21,0.96),1.0-smoothstep(0.08,0.62,absf(angle)))
	var point := head()
	if Brass.cut_reaches(rider,point,Vector2(19,30)):
		_lift_angle = angle
		_hoisted = 0.001
		var sparks := Contact.new()
		sparks.direction = rider._strike_facing
		sparks.weight = 1.36
		add_child(sparks)
		sparks.global_position = point
		GameManager.set_story_flag(latch)
		SoundManager.play_home_bell(true)
		SaveSystem.save()
		return
	var offset := _arm.to_local(rider.global_position)-_arm.to_local(point)
	if absf(offset.x)<32 and absf(offset.y)<55:
		rider.take_damage(32,point,"铸钟摆锤",RiderImpact.HEAVY)
