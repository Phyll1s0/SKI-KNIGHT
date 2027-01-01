extends "res://scripts/effects/ChimeIron.gd"

# The same two bronze mouths as the spillway, mirrored about the
# hot rib. A single bell can shine but both are needed to pour.
var paired := false
var _fish: Array[Sprite2D] = []
var _vessel: Sprite2D
var _rain: ColorRect
var _clock := 0.0
var _open := 0.0
var _cool := false


func hang(embers: Sprite2D, lit: Array) -> void:
	_vessel = embers
	paired = false not in lit
	for i in 2:
		var side := 2 * i - 1
		var brass := _part(FISH, 87, Vector2(side * 89, -235), Vector2(0.5, 0.08), 1)
		brass.scale.x *= side
		brass.modulate = Color.WHITE if lit[i] else Color("#698397")
		_fish.append(brass)
	_rain = ColorRect.new()
	_rain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rain.position = Vector2(-187, -164)
	_rain.size = Vector2(374, 177)
	var falls := ShaderMaterial.new()
	falls.shader = preload("res://scripts/effects/RiverMist.gdshader")
	falls.set_shader_parameter("gap", 0.185)
	falls.set_shader_parameter("sun", 0.38)
	_rain.material = falls
	_rain.hide()
	add_child(_rain)


func quench(engage: bool, dt: float) -> void:
	if engage and not _cool:
		SoundManager.play_clasp()
	_cool = engage
	if not engage and _open == 0:
		return
	_open = move_toward(_open, 1.0 if engage else 0.0, dt * 5.0)
	_clock = fposmod(_clock + dt, TAU * 20)
	_vessel.modulate = Color.WHITE.lerp(Color("#5ba9db5f"), _open)
	_rain.visible = _open > 0
	_rain.modulate.a = _open
	_rain.material.set_shader_parameter("phase", _clock * 0.79)
	_rain.material.set_shader_parameter("head", 0.32 * _open)
	for i in 2:
		_fish[i].rotation = (i * 2 - 1) * 0.09 * _open * sin(_clock * 7.0)
	queue_redraw()


func _draw() -> void:
	for bell in _fish:
		_links(bell.position + Vector2.UP * 577, bell.position, 13, Color("#927653"))
		if bell.modulate == Color.WHITE:
			Wash.glow(self, bell.position + Vector2.DOWN * 52, Vector2(79, 74), Color(BRASS, 0.42))
	if _open > 0:
		Wash.glow(self, Vector2.ZERO, Vector2(178, 79), Color(0.25, 0.82, 1, _open * 0.68))
