extends Sprite2D

# Only the bright front travels. There is no line to the rider or tracking after release.
const SPEED := 565.0
const SWEEP := preload("res://assets/generated/effects/ice_slash_effect.png")
var _rider: CharacterBody2D
var _travel := 0.0
var _heading := 1.0
var _range := 0.0
var _out := false

func _ready() -> void:
	texture = SWEEP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 2
	top_level = true
	hide()
	set_physics_process(false)

func gather(at: Vector2, direction: float, weight: float) -> void:
	_heading = direction
	flip_h = direction > 0
	_travel = 0
	_out = false
	global_position = at + Vector2(44*direction, -16)
	scale = Vector2(94,78) / texture.get_size() * lerpf(0.18, 1, weight)
	self_modulate = Color(0.56,0.89,1.0,0.85*weight)
	show()

func release(target: CharacterBody2D, limit: float) -> void:
	_rider = target
	_range = clampf((limit-global_position.x)*_heading, 0.0, 650.0) if limit != 0.0 else 650.0
	_out = true
	self_modulate = Color(1.0,1.25,1.45,1)
	set_physics_process(true)

func cancel() -> void:
	hide()
	_out = false
	set_physics_process(false)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_rider) or not _out:
		cancel()
		return
	var step := minf(SPEED * delta, _range-_travel)
	var offset := _rider.global_position-global_position
	var ahead := offset.x*_heading
	_travel += step
	global_position.x += step*_heading
	# Register the leading edge even on a long frame, never the trailing spray.
	if ahead >= -5 and ahead <= step+46 and absf(offset.y) < 53:
		_rider.take_damage(36,global_position, "风门巫师风刃", RiderImpact.HEAVY)
		cancel()
	elif _travel >= _range:
		cancel()
