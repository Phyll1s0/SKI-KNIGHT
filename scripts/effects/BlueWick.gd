extends Node2D

const Parts := preload("res://scripts/effects/StationParts.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
var _fire: Sprite2D
var _time := 0.0
var _lit := false
var _age := 2.0


func mount(glass: Sprite2D) -> void:
	name = "Wick"
	glass.add_child(self)
	# Fit the core inside the panes and anchor the flame to the brass foot.
	position = Vector2(4, -285)
	scale = Vector2.ONE / glass.scale
	_fire = Parts.piece(self, Parts.WICK, 28, Vector2(0, 10))
	_fire.offset.y = -200
	_fire.self_modulate = Color("#caf7ff")


func kindle(active: bool, animate: bool) -> void:
	_lit = active
	_age = 0.0 if active and animate else 2.0
	_fire.visible = active
	_physics_process(0.0)


func _physics_process(dt: float) -> void:
	_time += dt
	_age = minf(_age + dt, 2.0)
	if _lit:
		var heat := smoothstep(0.06, 0.38, _age)
		_fire.scale.y = (21.0 + sin(8.1 * _time) * 1.9) * heat / Parts.WICK.size.y
		_fire.rotation = sin(_time * 4.9) * 0.058
	queue_redraw()


func _draw() -> void:
	if not _lit:
		# The unlit glass still has a bright rim, with no pool on the snow.
		var glint := 0.16 + 0.07 * sin(_time * 3.1)
		Glow.glow(self, Vector2(-6, -5), Vector2(17, 23), Color("#97dcff", glint))
		return
	var strike := sin(PI * clampf((_age - 0.08) / 0.67, 0, 1))
	Glow.glow(self, Vector2.ZERO, Vector2(60, 55) * (1.0 + strike), Color("#57e5ff", 0.27 + strike * 0.45))
	if _age < 0.87:
		for i in 9:
			var t := clampf((_age - 0.11 - 0.017 * i) * 1.72, 0, 1)
			var end := Vector2(56, 0).rotated(-PI * (0.18 + i * 0.079))
			Glow.glow(self, end * t + Vector2.DOWN * 12 * t * t, Vector2(4, 6), Color("#c5fdff", sin(t * PI)))
