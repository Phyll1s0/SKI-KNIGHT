extends "res://scripts/systems/CourseBell.gd"

# Carry a cut over this one rise. The bell belongs to the slope, not to
# the player's inventory: going back through a door leaves the sound behind.
var rider: CharacterBody2D
var reach: float
var practice := false
var region := 1
const CHIMES := preload("res://assets/generated/foregrounds/high_pass_chimes.webp")
const Contour := preload("res://scripts/systems/RidgeContour.gd")
const PIVOTS := [Vector2(205, 42), Vector2(578, 39), Vector2(958, 45), Vector2(1330, 41)]
var _run := 0.0
var _speed := 0.0
var _heading := 1
var _gold: CPUParticles2D
var _reflection: PointLight2D
var _steady := 0.39
var _afterglow: Tween


static func hang(host: Node2D, player: CharacterBody2D, bed: PackedVector2Array, x: float,
		chapter: int, span := 1050.0) -> Node2D:
	var bell := new()
	bell._place(host, player, bed, x, chapter, span)
	return bell


func _place(host: Node2D, player: CharacterBody2D, bed: PackedVector2Array, x: float,
		chapter: int, span: float) -> void:
	rider = player
	region = chapter
	reach = span
	position = Vector2(x, Contour.height_at(bed, x - 54.0) - 73.0)
	z_index = -1
	host.add_child(self)


func _draw_bronze() -> void:
	if region == 1:
		super._draw_bronze()
		return
	var index := region - 2
	var cut := Rect2(index * 384, 12, 384, 589)
	var factor := 0.118
	bronze.draw_texture_rect_region(CHIMES, Rect2((cut.position - PIVOTS[index]) * factor, cut.size * factor), cut)


func _ready() -> void:
	super._ready()
	if not practice:
		rider.attack_area.area_entered.connect(_contact)
		if region == 4:
			const Light := preload("res://scripts/systems/PassLantern.gd")
			bronze.modulate = Color("#8de4ff")
			_reflection = Light.spill(self, Vector2(0, 32), Vector2(194, 186), Light.BLUE, _steady, -9, -1)
	set_physics_process(false)


func _contact(area: Area2D) -> void:
	if area != bronze or not rider.attack_area.monitoring or (_ring and _ring.is_running()):
		return
	var facing: int = rider._strike_facing
	if (global_position.x - rider.global_position.x) * facing < 0:
		return
	if not carry() and not _reflection:
		strike(0.18 * facing)
		return
	strike(0.68 * facing)
	if _reflection:
		_flash()
	if region == 1:
		SoundManager.play_home_bell(false)
	else:
		SoundManager.play_pipe([0, 2, 1, 4][region - 2])


func _flash() -> void:
	if _afterglow:
		_afterglow.kill()
	_reflection.energy = 1.24
	_afterglow = create_tween()
	_afterglow.tween_property(_reflection, "energy", _steady, 0.86)


# The yard scores a lesson separately, but the skis feel the same impulse.
func carry() -> bool:
	var pace: float = rider.velocity.x * rider._strike_facing
	if pace < 160.0 or rider._brake_held:
		return false
	_heading = rider._strike_facing
	_speed = minf(rider.trail_speed(), pace + 122.0)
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
