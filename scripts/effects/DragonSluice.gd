extends "res://scripts/effects/ChimeIron.gd"

# The wheel and the bell chains are separate from the stone. The line
# ends on the red bar both before and after a catch.
var _rope := Vector2.ZERO
var _phase := 0.0
var _clock := 0.0
var _open := 0.0
var _speed := 0.0
var _catch := 0.0
var _flood := ShaderMaterial.new()
var _wheel: Sprite2D
var _grip: Sprite2D
var _bells: Array[Sprite2D] = []
var _lit := [false, false]
var _ring := [0.0, 0.0]


func hang(bank: float, fish: Array, lit: Array) -> void:
	var sheet := ColorRect.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.position = Vector2(-222, -24)
	sheet.size = Vector2(444, bank + 32)
	_flood.shader = preload("res://scripts/effects/RiverMist.gdshader")
	_flood.set_shader_parameter("gap", 0.157)
	_flood.set_shader_parameter("sun", 0.54)
	sheet.material = _flood
	sheet.z_index = -2
	add_child(sheet)
	_part(MASK, 205, Vector2(0, -21), Vector2(0.5, 0.88), -3)
	_wheel = _part(DRUM, 80, Vector2.ZERO, Vector2(0.5, 0.5), 1)
	_grip = _part(GRIP, 68, Vector2.ZERO, Vector2(0.5, 0.66), 1)
	for i in fish.size():
		var bell := _part(FISH, 113, fish[i], Vector2(0.5, 0.08), 1)
		if i == 0:
			bell.scale.x = -bell.scale.x
		_lit[i] = lit[i]
		_bells.append(bell)
	_open = float(true in _lit)


func strike(index: int) -> void:
	_lit[index] = true
	_ring[index] = 1.0


func pose(dt: float, grip: Vector2, held: bool, nearby: bool) -> void:
	_clock = fposmod(_clock + dt, TAU * 10)
	_open = move_toward(_open, float(true in _lit), dt * 1.8)
	_speed = move_toward(_speed, -1.56 if held else 0.19 if _open > 0.9 else 0.72, dt * 7.2)
	_phase += _speed * dt
	_flood.set_shader_parameter("phase", _phase)
	_flood.set_shader_parameter("head", 0.94 if held else _open * 0.61)
	_catch = move_toward(_catch, float(held or nearby), dt * 7.0)
	_rope = grip
	_grip.position = grip
	_grip.rotation = grip.angle() - PI * 0.5
	_wheel.rotation = _grip.rotation * 2.0
	for i in _bells.size():
		_ring[i] = maxf(0, _ring[i] - dt * 0.75)
		var sway := 0.065 * sin(_clock * 2.0 + i * PI)
		_bells[i].rotation = sway + _ring[i] * sin((1.0 - _ring[i]) * 16.0) * 0.5
		_bells[i].modulate = Color.WHITE if _lit[i] else PALE
	queue_redraw()


func _draw() -> void:
	var t := 0.5 + 0.5 * sin(_clock * 4.5)
	for side in [-1, 1]:
		_links(Vector2(side * 345, -844), Vector2(side * 74, -138), 17, Color("#62533e"))
		var eye := Vector2(side * 47, -116)
		Wash.glow(self, eye, Vector2(47, 22), Color(LIGHT, _open * 0.55))
	for i in _bells.size():
		var bell := _bells[i].position
		_links(bell + Vector2.UP * 540, bell, 12, Color("#9c7554"))
		var strength: float = (0.38 if _lit[i] else 0.13) + _ring[i] * 0.41
		Wash.glow(self, bell + Vector2.DOWN * 73, Vector2(94, 87), Color(BRASS, strength))
		if _ring[i] > 0.0:
			draw_arc(bell + Vector2.DOWN * 77, 55 + 88 * (1.0 - _ring[i]), 0, TAU, 50,
					Color(LIGHT, _ring[i]), 2, true)
	var tether := _rope - _rope.normalized() * 37
	_links(Vector2.ZERO, tether, 19, BRASS.lerp(LIGHT, _catch))
	Wash.glow(self, _rope, Vector2(83, 71), Color(LIGHT, 0.18 + _catch * 0.36 + t * 0.18))
