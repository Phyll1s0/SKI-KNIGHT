extends Node2D

const WORKS := preload("res://assets/generated/foregrounds/wayside_works.webp")
const Land := preload("res://scripts/patrol/Relief.gd")
const RATE := 0.21
const SCALE := 0.35
var car: Sprite2D
var passenger: Sprite2D
var wheels: ShaderMaterial
var platform: Node2D
var origin: Vector2
var berth: Vector2
var landed := false
var track: PackedVector2Array
var runout := 0.0


func _ready() -> void:
	name = "RedTram"
	z_as_relative = false
	z_index = -2
	car = Sprite2D.new()
	car.texture = WORKS
	car.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	car.region_enabled = true
	car.region_rect = Rect2(22, 688, 624, 526)
	car.region_filter_clip_enabled = true
	car.centered = false
	car.scale = Vector2.ONE * SCALE
	car.offset = Vector2(-302, -498)
	wheels = ShaderMaterial.new()
	wheels.shader = preload("res://scripts/effects/TramWheels.gdshader")
	car.material = wheels
	add_child(car)
	var door := get_parent()
	var side := door.get_parent()
	track = side._support(door.position)
	rotation = (Land.foot(track, door.position.x + 48) - Land.foot(track, door.position.x - 48)).angle()
	set_physics_process(false)


func power(running: bool) -> void:
	var color := Color("#e1e5ef") if running else Color("#758196")
	if running and car.modulate == Color("#758196"):
		var start := create_tween().set_trans(Tween.TRANS_SINE)
		start.tween_property(car, "modulate", color, 0.42)
		SoundManager.play_home_bell(true)
	else:
		car.modulate = color


func board(skier: CharacterBody2D, start: Vector2, destination: Vector2) -> void:
	# A room is unloaded at the midpoint. Keep the one vehicle, including
	# its passenger and turning wheels, alive across that handoff.
	platform = get_parent()
	reparent(skier.get_parent())
	origin = start
	berth = destination + Vector2.DOWN * 26.5
	passenger = Sprite2D.new()
	passenger.name = "WindowSeat"
	passenger.texture = skier.sprite.texture
	passenger.region_enabled = true
	passenger.region_rect = Rect2(82, 17, 79, 80)
	passenger.region_filter_clip_enabled = true
	passenger.scale = Vector2.ONE * 0.405
	passenger.position = Vector2(29, -105)
	passenger.modulate = Color(1.0, 0.87, 0.69, 0.0)
	add_child(passenger)
	SoundManager.play_home_bell(false)


func advance(entering: bool, depth: float, rider: Sprite2D) -> void:
	var distance := 117.0 * pow(maxf(0.0, (depth - 0.2) / 0.8), 1.7)
	if entering:
		global_position = origin + Vector2.RIGHT.rotated(rotation) * distance
		wheels.set_shader_parameter("roll", distance / 22.0)
	else:
		if not landed:
			landed = true
			var hill = get_parent().active
			track = hill._support(hill.to_local(berth))
			rotation = 0.0
			reset_physics_interpolation()
		global_position = berth - Vector2.RIGHT * (48.0 + distance)
		wheels.set_shader_parameter("roll", (234.0 - distance) / 22.0)
	# Bring the actual skier up to the sill before the red body of the
	# carriage masks the boots. Reverse the step on the arrival platform.
	var step := smoothstep(0.02, 0.41, depth)
	var inside := smoothstep(0.36, 0.92, step)
	var seat: Vector2 = rider.get_parent().to_local(passenger.global_position)
	rider.position = rider.position.lerp(seat + Vector2.DOWN * 20, step)
	rider.position.y -= 9.0 * sin(PI * step)
	rider.modulate.a = 1.0 - inside
	passenger.modulate.a = inside * 0.93


func release(arrived: bool) -> void:
	if not landed and is_instance_valid(platform) and platform.is_inside_tree():
		# Cancelling before the handoff must leave a working tram at the station.
		passenger.queue_free()
		reparent(platform)
		position = Vector2.ZERO
		wheels.set_shader_parameter("roll", 0.0)
		reset_physics_interpolation()
		return
	if not arrived or not landed:
		queue_free()
		return
	passenger.hide()
	SoundManager.play_home_bell(true)
	reparent(get_parent().active)
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	runout += dt
	var distance := 410.0 * runout * runout
	var x := berth.x - 48.0 + distance
	if runout > 1.85 or x > track[-1].x - 122:
		queue_free()
		return
	position = Land.foot(track, x)
	rotation = (Land.foot(track, x + 48) - Land.foot(track, x - 48)).angle()
	wheels.set_shader_parameter("roll", (234.0 + distance) / 22.0)
	modulate.a = 1.0 - smoothstep(1.12, 1.78, runout)
