extends Node2D

const ART := preload("res://assets/generated/foregrounds/spring_pipe.png")
const MOUTHS := Rect2(10, 175, 609, 337)
const HANDLE := Rect2(750, 35, 370, 589)
const CRUST := Rect2(120, 665, 368, 550)
const PIPE := Rect2(641, 825, 599, 194)
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const COLD := Color("#91deff")
var _held := Sprite2D.new()
var _ice := Node2D.new()
var _glass: Array[Sprite2D] = []
var _foam := ColorRect.new()
var _effect := ShaderMaterial.new()
var _nozzle: Vector2
var _pivot: Vector2
var _height: float
var _released := false
var _ended := false
var _clock := 0.0
var _crack := 0.0
var _power := 0.0
var _pulse := 0.0


func _piece(sprite: Sprite2D, region: Rect2, at: Vector2, height: float) -> void:
	sprite.texture = ART
	sprite.region_enabled = true
	sprite.region_rect = region
	sprite.region_filter_clip_enabled = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.scale = Vector2.ONE * height / region.size.y
	sprite.position = at
	add_child(sprite)


func fit(hand: Vector2, joint: Vector2, head: float, pipe_path: PackedVector2Array, frost: PackedVector2Array) -> void:
	_pivot = hand
	_nozzle = joint + Vector2(0, -49.5)
	_height = head + 50
	for i in range(1, pipe_path.size()):
		var a := pipe_path[i - 1]
		var b := pipe_path[i]
		var pipe := Sprite2D.new()
		_piece(pipe, PIPE, (a + b) * 0.5, (a.distance_to(b) + 4) * PIPE.size.y / PIPE.size.x)
		pipe.rotation = (b - a).angle()
		_glass.append(pipe)
	var pump := Sprite2D.new()
	_piece(pump, MOUTHS, joint + Vector2(0, -23), 62)
	_piece(_held, HANDLE, hand - Vector2.DOWN * 45, 99)
	_held.offset.y = HANDLE.size.y * 0.45
	add_child(_ice)
	for i in frost.size():
		var icicle := Sprite2D.new()
		_piece(icicle, CRUST, frost[i], [78, 67, 74, 53, 43][i])
		icicle.flip_h = i % 2 == 1
		icicle.modulate.a = 0.73 if i == 0 else 0.92
		icicle.reparent(_ice, false)
	_foam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foam.size = Vector2(256, _height + 50)
	_foam.position = _nozzle - Vector2(137, _foam.size.y - 10)
	_effect.shader = preload("res://scripts/effects/SpringWater.gdshader")
	_effect.set_shader_parameter("extent", _foam.size)
	_foam.material = _effect
	add_child(_foam)
	_foam.hide()


func show_pressure(released: bool, ended: bool) -> void:
	_ended = ended
	_released = released
	_power = 1.0 if released and not ended else 0.0
	_ice.visible = not released
	_light_pipes()
	_held.modulate = Color("#8297a3") if ended else Color.WHITE
	_held.rotation = 0
	_foam.visible = _power > 0.0
	set_process(not ended)
	queue_redraw()


func _light_pipes() -> void:
	for i in _glass.size():
		var active := _released and not _ended and _power * _glass.size() > i
		_glass[i].modulate = Color(1.0, 1.31, 1.42) if active else Color("#7b8ca0")


func shatter() -> void:
	_crack = 1.0
	_power = 0.0


func kick() -> void:
	_pulse = 1.0


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_clock = fposmod(_clock + delta, 120)
	if _released:
		_crack = maxf(0, _crack - delta * 1.35)
		_pulse = maxf(0, _pulse - delta * 1.25)
		if _power < 1.0:
			_power = minf(1, _power + delta * 2.13)
			_light_pipes()
		_held.rotation = -sin((1.0 - _crack) * 13.1) * _crack * 0.65
		_foam.visible = _power > 0.42
		_effect.set_shader_parameter("flow", smoothstep(0.42, 0.97, _power))
		_effect.set_shader_parameter("clock", _clock)
		_effect.set_shader_parameter("boost", _pulse)
	queue_redraw()


func _draw() -> void:
	if _ended: return
	if not _released:
		var pulse := 0.42 + sin(_clock * 5.3) * 0.13
		Glow.glow(self, _pivot, Vector2(58, 59), Color(COLD, pulse))
		return
	if _crack > 0:
		var dt := (1.0 - _crack) * 0.74
		for i in 17:
			var p := _pivot + Vector2(i * 7, -i) + Vector2(191 * sin(i * 2.4), -76 - 157 * fmod(i * 0.37, 1.0)) * dt
			p.y += 488 * dt * dt
			if p.y > 6: continue
			var tip := Vector2.UP.rotated(dt * (8 + i) + i) * (3 + i % 3)
			draw_colored_polygon(PackedVector2Array([p - tip, p + tip, p + tip.orthogonal()]),
					Color("#ebfcff") if i % 2 else Color(COLD, _crack))
	if _power < 0.72:
		var light := _pivot.lerp(_nozzle, _power / 0.72)
		Glow.glow(self, light, Vector2(111, 65), Color(COLD, 0.86))
	else:
		Glow.glow(self, _nozzle, Vector2(130, 109), Color(COLD, 0.29 + _pulse * 0.34))
		for i in 26:
			var t := fposmod(_clock * (0.57 + 0.035 * (i % 8)) + i * 0.383, 1.0)
			var lift := _height * (0.76 + 0.28 * sin(i * 5.2))
			var p := _nozzle + Vector2((147 * sin(i * 2.5) - 42.0) * t, -4.0 * lift * t * (1 - t))
			draw_circle(p, 1.0 + (i % 4) * 0.55, Color(0.84, 0.99, 1.0, 0.9 * sin(t * PI)))
