extends Sprite2D

# The award and save still happen on the original input. Only the loose
# piece travels. Steering, falling and dismounting never wait for the hand.
const Parts := preload("res://scripts/effects/StationParts.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const DURATION := 0.34
var _rider: CharacterBody2D
var _shade: Color
var _start: Vector2
var _size: Vector2
var _hand: Vector2
var _age := 0.0


func collect(rider: CharacterBody2D, item: Sprite2D, tint: Color) -> void:
	texture = item.texture
	texture_filter = item.texture_filter
	# Individual AtlasTexture keepsakes are already cropped. Reapplying
	# an empty sprite region would make the piece vanish in the glove.
	region_enabled = item.region_enabled
	if region_enabled:
		region_filter_clip_enabled = true
		region_rect = item.region_rect
	flip_h = item.flip_h
	flip_v = item.flip_v
	scale = item.scale
	_begin(rider, item.to_global(item.get_rect().get_center()), tint)


func medicine(rider: CharacterBody2D, at: Vector2, flask := false) -> void:
	Parts.fit(self, Parts.FLASK if flask else Parts.ROLL, 31 if flask else 20)
	_begin(rider, at, Color("#ffdb89"))


func _begin(rider: CharacterBody2D, at: Vector2, tint: Color) -> void:
	name = "InHand"
	z_index = 3
	_rider = rider
	_shade = tint
	global_position = at
	_start = position
	_size = scale
	_hand = _start


func _physics_process(dt: float) -> void:
	_age += dt
	if _age > DURATION or not is_instance_valid(_rider) or _rider.is_traversing_depth() or _rider._is_dead:
		queue_free()
		return
	var host := get_parent() as Node2D
	var gap := host.to_local(_rider.global_position)
	if _start.distance_squared_to(gap) > 264.0 * 264.0:
		queue_free()
		return
	var grip: Vector2 = _rider.work_grip("gather")
	if grip.is_finite():
		_hand = host.to_local(grip)
	elif _age < 0.16 or absf(_rider.velocity.x) > 48.0:
		_hand = gap + Vector2(-signf(gap.x - _start.x) * 13, -10)
	var t := smoothstep(0.025, 0.225, _age)
	position = _start.lerp(_hand, t) + Vector2.UP * 14.0 * sin(PI * t)
	rotation = -signf(_hand.x - _start.x) * t * 0.28
	scale = _size * (1.0 - 0.63 * t)
	modulate.a = 1.0 - smoothstep(0.21, DURATION, _age)
	queue_redraw()


func _draw() -> void:
	var pulse := sin(_age / DURATION * PI)
	Glow.glow(self, Vector2.ZERO, Vector2.ONE * 48 / scale, Color(_shade, pulse * 0.34))
