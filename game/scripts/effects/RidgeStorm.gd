extends Node2D

# Keep a continuous snowfield in world space. Turning the wind changes
# velocity, never the location of a flake or the phase of the next gust.
var spindrift: CPUParticles2D
var strength := 0.0
var drift := 0.0
var _clock := 0.0
var _travel := 0.0
var _flakes := PackedVector3Array()

func _ready() -> void:
	z_index = -1
	spindrift.local_coords = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 3158
	for i in 264:
		_flakes.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.42, 1.0)))

func advance(dt: float, direction: float, exposure: float, enclosed: bool) -> void:
	_clock += dt
	var gust := 0.86 + 0.14 * sin(_clock * 3.1 + sin(_clock * 1.7))
	strength = 0.0 if enclosed else move_toward(strength, exposure * gust, dt * 3.4)
	drift = move_toward(drift, direction * strength, dt * 8.0)
	_travel += drift * 615.0 * dt
	visible = not enclosed and TrailOptions.values.snow
	spindrift.visible = visible and strength > 0.04
	spindrift.emitting = spindrift.visible
	if visible:
		spindrift.global_position = get_canvas_transform().affine_inverse() * get_viewport_rect().get_center()
		spindrift.modulate.a = strength * 0.58
		spindrift.direction = Vector2(drift, 0.15)
		spindrift.gravity.x = drift * 72.0
		queue_redraw()

func _draw() -> void:
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var span := view.size + Vector2(80, 80)
	for flake in _flakes:
		var depth := flake.z
		var curl := sin(_clock * 2.5 + flake.x * TAU)
		var x := flake.x * span.x + depth * (_travel + curl * 15.0)
		var y := flake.y * span.y + depth * (_clock * 87.0 + curl * 9.0)
		var p := view.position - Vector2(40,40) + Vector2(
			fposmod(x - view.position.x, span.x), fposmod(y - view.position.y, span.y))
		var tail := Vector2(drift * (7.0 + 5.0 * curl), 2.2 + curl) * depth
		var opacity := depth * (0.10 + strength * (0.42 + curl * 0.14))
		draw_line(p, p + tail, Color(0.87, 0.95, 1.0, opacity), 1.85 * depth, true)
