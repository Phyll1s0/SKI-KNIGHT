extends Node2D

signal hoisted

# Pivot, toothed wheel, double cable and striking surface all follow one arc.
const Brass := preload("res://scripts/systems/ChoirBrass.gd")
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
var _warned := false

func _ready() -> void:
	_gear = Brass.piece(self,Brass.WHEEL,Vector2.ZERO,103)
	add_child(_arm)
	_hammer = Brass.piece(_arm,Brass.STRIKER,Vector2.DOWN*175,93,Vector2(0.5,0.08))
	_arm.draw.connect(_rope)
	_gear.z_index = 1
	if not latch.is_empty() and GameManager.has_story_flag(latch):
		_hoisted = 1.0
		_settle(1.0)
		set_physics_process(false)
	else:
		_move(arc)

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

func swinging() -> bool:
	return _hoisted == 0.0 and is_visible_in_tree()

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
	var earlier := head()
	var previous := absf(angle)
	_time += dt
	_move(cos(_time*speed)*arc)
	var inbound := absf(angle) < previous
	if not inbound:
		_warned = false
	elif not _warned and is_visible_in_tree():
		# The wheel can be outside the viewport on a steep return.
		# Let the iron announce its stroke as it comes into view.
		if get_viewport_rect().grow(46).has_point(_hammer.get_global_transform_with_canvas().origin):
			SoundManager.play_enemy_action(_hammer, SoundManager.Action.SWISH)
			_warned = true
	var heat := 1.0 - smoothstep(0.08, 0.62, absf(angle))
	if inbound:
		heat = maxf(heat, 1.0 - smoothstep(0.74, 1.0, absf(angle) / arc))
	_hammer.self_modulate = Color.WHITE.lerp(Color(1.50, 1.21, 0.96), heat)
	var point := head()
	var cut := Brass.cut_reaches(rider, point, Vector2(19,30))
	# Only loose clappers on the mining trail answer the helmet.
	# Neither a retreating head nor a locked trial can spend the guard.
	# A tipped head can clip the helmet with a corner even when its
	# centre is higher than the upright half-height of 55.
	var gap := point - rider.global_position
	var reach := absf(sin(angle)) * 32 + absf(cos(angle)) * 55 + (20 if gap.y < 0 else 8)
	var caught: bool = not cut and latch.is_empty() and absf(gap.x) <= 84 and absf(gap.y) <= reach \
			and (earlier.x - point.x) * gap.x > 0 and rider.brace_impact(point)
	if cut or caught:
		_lift_angle = angle
		_hoisted = 0.001
		if cut:
			rider.meet_steel(point)
		SoundManager.play_home_bell(true)
		if not latch.is_empty():
			GameManager.set_story_flag(latch)
			SaveSystem.save()
		hoisted.emit()
		return
	var offset := _arm.to_local(rider.global_position)-_arm.to_local(point)
	if absf(offset.x)<32 and absf(offset.y)<55:
		if latch.is_empty():
			rider.take_damage(12,point,"铸钟摆锤")
		else:
			rider.take_damage(32,point,"铸钟摆锤",RiderImpact.HEAVY)
