extends Node2D

# Skis leave a short, arc-length trail through the world. Sampling it
# backwards keeps the load on the actual ledge when two slopes cross.
const Cargo := preload("res://scripts/patrol/SideGoods.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const DRAWBAR := 112.0
var rider: CharacterBody2D
var delivered: String
var knots: Array[Vector2] = []
var vehicle: Sprite2D
var load_type: int
var line: Line2D

func prepare(skier: CharacterBody2D, key: String, part: int) -> void:
	rider = skier
	delivered = key
	load_type = part
	z_index = -1

func _ready() -> void:
	line = Line2D.new()
	line.width = 2.2
	line.antialiased = true
	line.default_color = Color("#815245")
	add_child(line)
	if load_type in [Cargo.KITE, Cargo.CART]:
		vehicle = Cargo.at(self,load_type,Vector2.ZERO,57)
	else:
		vehicle = Timber.plant(self,Timber.SLED,Vector2.ZERO,50,0)
		Cargo.at(vehicle,load_type,Vector2(7,-125),149,1)
	visible = false
	GameManager.story_flag_changed.connect(_delivered)

func _delivered(key: String, value: bool) -> void:
	if key!=delivered or not value: return
	set_physics_process(false)
	var tween := create_tween().set_parallel()
	tween.tween_property(self,"modulate:a",0.0,0.38)
	tween.tween_property(vehicle,"position:x",vehicle.position.x+28*rider._facing,0.35)
	tween.chain().tween_callback(queue_free)

func _physics_process(dt: float) -> void:
	if not is_instance_valid(rider) or rider._is_dead or rider.is_traversing_depth():
		hide()
		knots.clear()
		return
	var foot := to_local(rider.global_position)+Vector2.DOWN*24
	if knots.is_empty() or foot.distance_to(knots.front())>72:
		knots.assign([foot])
		hide()
		return
	if foot.distance_to(knots.front())>2.0:
		knots.push_front(foot)
	var left := DRAWBAR
	for i in range(1,knots.size()):
		var segment := knots[i-1].distance_to(knots[i])
		if left > segment:
			left -= segment
			continue
		var sole := knots[i-1].move_toward(knots[i],left)
		knots.resize(i+1)
		var gap := foot-sole
		var direction := signf(gap.x)
		var grade := clampf((knots[i-1]-knots[i]).angle(), -0.56,0.56)
		if knots[i-1].x < knots[i].x: grade=clampf((knots[i]-knots[i-1]).angle(),-0.56,0.56)
		vehicle.rotation = lerp_angle(vehicle.rotation,grade,1.0-exp(-dt*19))
		vehicle.flip_h = direction<0 if load_type!=Cargo.KITE else direction>0
		vehicle.position = sole + Vector2.DOWN
		modulate.a = smoothstep(36.0,92.0,gap.length())
		var eye := sole+Vector2(32*direction,-12)
		var belt := foot+Vector2(-9*direction,-29)
		line.points = PackedVector2Array([eye,eye.lerp(belt,0.5)+Vector2.DOWN*8,belt])
		show()
		return
