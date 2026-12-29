extends Node2D

const Lamp := preload("res://scripts/systems/PassLantern.gd")
const Rider := preload("res://scripts/player/RiderVisuals.gd")
const RATE := 0.165
const SCALE := 0.25
# Coach-space origin: on the rail directly below the open deck.
const AXLE := Vector2(855, 479)
const DECK := Vector2(855, 328)
const RUN := 202.0
const STEP := [0, 24, 1, 50, 4, 42, 6, 7, 51, 5, 54, 1, 24, 0]

var fare: int
var _body: Sprite2D
var _wheels: Array[Polygon2D] = []
var _steam: CPUParticles2D
var _rider: CharacterBody2D
var _station: Node2D
var _origin: Vector2
var _landed := false


func _ready() -> void:
	name = "ReturnCoach"
	z_as_relative = false
	z_index = -1
	_body = Sprite2D.new()
	_body.name = "Engine"
	_body.texture = load("res://assets/generated/foregrounds/return_coach.webp")
	_body.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_body.centered = false
	_body.offset = -AXLE
	_body.scale = Vector2.ONE * SCALE
	add_child(_body)
	# Rotate the exposed leading and trailing spokes inside their painted
	# rims. The coupled wheels and connecting rod stay on the body.
	for hub: Vector2 in [Vector2(248, 427), Vector2(1015, 428)]:
		var wheel := Polygon2D.new()
		var ring := PackedVector2Array()
		var uv := PackedVector2Array()
		for i in 24:
			var spoke := Vector2.from_angle(i * TAU / 24.0) * 39
			ring.append(spoke)
			uv.append(hub + spoke)
		wheel.position = hub - AXLE
		wheel.polygon = ring
		wheel.uv = uv
		wheel.texture = _body.texture
		_body.add_child(wheel)
		_wheels.append(wheel)
	Lamp.spill(_body, Vector2(124, 168) - AXLE, Vector2(172, 106), Lamp.AMBER, 0.81, -6, -1)
	_steam = CPUParticles2D.new()
	_steam.name = "Steam"
	_steam.position = (Vector2(237, 15) - AXLE) * SCALE
	_steam.amount = 19
	_steam.lifetime = 0.86
	_steam.direction = Vector2(0.36, -1)
	_steam.spread = 17.0
	_steam.initial_velocity_min = 56
	_steam.initial_velocity_max = 86
	_steam.gravity = Vector2(76, -8)
	_steam.texture = Lamp._falloff
	_steam.scale_amount_min = 0.15
	_steam.scale_amount_max = 0.34
	_steam.color_ramp = Gradient.new()
	_steam.color_ramp.colors = PackedColorArray([Color("#f4fcffaf"), Color("#d1e1ef00")])
	add_child(_steam)


func board(skier: CharacterBody2D, _start: Vector2, _destination: Vector2) -> void:
	_rider = skier
	_station = get_parent()
	_origin = global_position
	# The departing hillside is removed under cover. Carry this same
	# engine across the change, outside both hills until the new one exists.
	reparent(skier.get_parent())
	skier.face_passage_exit(true)
	SoundManager.play_home_bell(false)


func advance(entering: bool, depth: float, sprite: Sprite2D) -> void:
	if not entering and not _landed:
		_landed = true
		var world := _rider.get_parent()
		_station = world.active.get_node("ReturnPlatform")
		reparent(_station, false)
		rotation = 0.0
		_steam.restart()
		# A quit before the crossing retains the old camp and the full purse.
		# After it, even a manual save has the new camp and the single fare.
		world.make_camp(_rider.global_position)
		GameManager.add_gold(-fare)
		_rider.face_passage_exit(true)
	var step := smoothstep(0.0, 0.15, depth)
	var travel := RUN * pow(maxf(0.0, (depth - 0.15) / 0.85), 1.24)
	if entering:
		global_position = _origin - transform.x * travel
	else:
		position = Vector2.RIGHT * travel
	for wheel in _wheels:
		wheel.rotation = (-travel if entering else travel - 2 * RUN) / (52.0 * SCALE)

	# Keep the live rider (including her current outfit) in front of the
	# open car. Only her visual moves; the capsule stays on safe snow.
	if not entering and step < 0.5 and sprite.flip_h:
		_rider.face_passage_exit(false)
	var boots: Vector2 = Vector2.DOWN * _rider.get_node("CollisionShape2D").shape.get_rect().end.y
	boots = boots.lerp(_rider.to_local(to_global((DECK - AXLE) * SCALE)), step)
	boots.y -= sin(step * PI) * 15.0
	sprite.frame = STEP[roundi(step * (STEP.size() - 1))]
	sprite.modulate.a = 1.0
	sprite.scale = Rider.BASE_SCALE
	sprite.rotation = global_rotation * step - sin(PI * step) * 0.10
	sprite.get_node("TwinSkis").visible = step < 0.32
	var sole := (sprite.get_rect().position.y + Rider.Skis.CONTACT_ROW) * sprite.scale.y
	sprite.position = boots - Vector2.DOWN.rotated(sprite.rotation) * sole


func release(_arrived: bool) -> void:
	_rider.sprite.get_node("TwinSkis").show()
	if _landed:
		_rider.face_passage_exit(false)
		SoundManager.play_home_bell(true)
	else:
		reparent(_station, false)
		rotation = 0.0
	position = Vector2.ZERO
	reset_physics_interpolation()
