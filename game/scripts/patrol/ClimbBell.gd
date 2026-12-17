extends "res://scripts/systems/CourseBell.gd"

# Carry a cut over this one rise. The bell belongs to the slope, not to
# the player's inventory: going back through a door leaves the sound behind.
var rider: CharacterBody2D
var reach: float
var practice := false
var _run := 0.0
var _speed := 0.0
var _heading := 1
var _gold: CPUParticles2D


func _ready() -> void:
	super._ready()
	if not practice:
		rider.attack_area.area_entered.connect(_contact)
	set_physics_process(false)


func _contact(area: Area2D) -> void:
	if area != bronze or not rider.attack_area.monitoring or (_ring and _ring.is_running()):
		return
	var facing: int = rider._strike_facing
	if (global_position.x - rider.global_position.x) * facing < 0:
		return
	if not carry():
		strike(0.18 * facing)
		return
	strike(0.68 * facing)
	SoundManager.play_home_bell(false)


# The yard scores a lesson separately, but the skis feel the same impulse.
func carry() -> bool:
	var pace: float = rider.velocity.x * rider._strike_facing
	if pace < 160.0 or rider._brake_held:
		return false
	_heading = rider._strike_facing
	_speed = minf(rider.max_ski_speed, pace + 122.0)
	_run = 3.6
	if not _gold:
		_gold = _powder()
	_gold.emitting = true
	set_physics_process(true)
	return true


func _physics_process(delta: float) -> void:
	_run -= delta
	var along := Input.get_axis("move_left", "move_right") * _heading
	var pace := rider.velocity.x * _heading
	if _run <= 0.0 or along <= 0.0 or pace < 82.0 or rider._is_dead or rider._brake_held \
			or rider._hurt_control_timer > 0.0 or rider.is_traversing_depth() \
			or (rider.global_position.x - global_position.x) * _heading >= reach:
		_gold.emitting = false
		set_physics_process(false)
		return
	var slope := rider.get_floor_normal() if rider.is_on_floor() else Vector2.UP
	_gold.global_position = rider.global_position + Vector2(-25 * _heading, 21).rotated(slope.angle() + PI * 0.5)
	_gold.direction = Vector2(-_heading, -0.4)
	_gold.emitting = rider.is_on_floor()
	if slope.x * _heading < -0.08 and pace < _speed:
		rider.velocity.x = _heading * move_toward(pace, _speed, 1580.0 * delta)


# Keep a few flecks in the existing ski spray, never a line to the next target.
func _powder() -> CPUParticles2D:
	var spray := CPUParticles2D.new()
	spray.emitting = false
	spray.amount = 17
	spray.lifetime = 0.27
	spray.initial_velocity_min = 38.0
	spray.initial_velocity_max = 92.0
	spray.gravity = Vector2(0, 175)
	spray.scale_amount_min = 1.3
	spray.scale_amount_max = 3.8
	spray.color_ramp = Gradient.new()
	spray.color_ramp.colors = PackedColorArray([Color("#fff7cb"), Color("#ffbb52"), Color("#ffe6b100")])
	spray.z_index = 3
	add_child(spray)
	return spray
