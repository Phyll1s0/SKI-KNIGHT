extends Node2D

# The bronze rim stays level under both skis. The silk contracts below
# it, then the two pinhole figures swim out into the ice.
const Ties := preload("res://scripts/effects/HaulGrip.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Whales := preload("res://scripts/effects/StarWhale.gd")
const Stars := preload("res://scripts/effects/StarChart.gd")
const Cloth := preload("res://assets/generated/foregrounds/stitched_shade.png")
const CUT := Rect2(23, 92, 1994, 614)
const AMBER := Color("#ffe08c")
const ICE := Color("#83eeff")
var _eyes := PackedVector2Array()
var _wick: Vector2
var _cords := Node2D.new()
var _shade := Sprite2D.new()
var _shoal: Array[Whales] = []
var _clock := 0.0
var _press := 0.0
var _beam := 0.0
var _after := 0.0
var _reach := 0.0
var _approach := Vector2.ZERO
var _lit := false
var _awake := false


func _init() -> void:
	_shade.texture = Cloth
	_shade.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shade.region_enabled = true
	_shade.region_rect = CUT
	_shade.position.y = 5.0
	_shade.offset.y = CUT.size.y * 0.5
	add_child(_shade)
	_cords.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_cords.draw.connect(_suspend)
	add_child(_cords)
	for i in 2:
		var image := Whales.new()
		image.visible = false
		image.z_index = -3
		add_child(image)
		_shoal.append(image)


func tie(west: Vector2, east: Vector2, wick: Vector2) -> void:
	_wick = wick
	for ledge in [west, east]:
		var pin: Vector2 = ledge + Vector2.DOWN * 35
		_eyes.append(pin)
		Ties.pulley(self, pin)


func focus(dt: float, at: Vector2, lit: bool, pressure: float, age: float,
		target: Vector2, duration: float, wick: bool, reply: bool) -> void:
	_clock = fposmod(_clock + dt, TAU * 8)
	_reach = 1.0 - smoothstep(186, 575, absf(at.x))
	_approach = at
	_press = move_toward(_press, pressure, dt * 7)
	_lit = lit
	_awake = wick
	_after = 0.0 if age < 0 else 1.0 - smoothstep(0.03, 0.74, age)
	_beam = move_toward(_beam, maxf(_press, maxf(float(lit), _after)), dt * 5)
	var size := 413.0 / CUT.size.x
	_shade.scale = Vector2(size, size * (1.0 - _press * 0.25 + _after * 0.16))
	_shade.modulate = Color("#899ecd").lerp(Color(1.22, 1.06, 0.94),
			maxf(0.45 if wick else 0.13, _beam))
	for i in 2:
		var image := _shoal[i]
		var t := (age - i * 0.165) / maxf(0.1, duration)
		image.visible = t > 0 and t < 1.23
		if not image.visible:
			continue
		var way := signf(target.x)
		var lift := (126.0 if i else 196.0) * sin(t * PI)
		var shade := 0.92 if reply else 0.69
		var motion := Vector2(target.x * t, lerpf(78, target.y + 44, t) - lift)
		image.position = motion + Vector2(-way * (138 if i else 9), 46 if i else -8)
		var scale_x := 0.34 if i else 0.64
		image.scale = Vector2(way, 1) * scale_x * lerpf(0.44, 1.0, smoothstep(0, 0.69, t))
		image.modulate = Color(1.24, 1.06, 0.89, shade * smoothstep(0, 0.17, t) * (1.0 - smoothstep(0.82, 1.22, t)))
		image.swim(_clock, -0.29 * cos(t * PI), Whales.RISE if t < 0.3 else Whales.SURGE if t < 0.7 else Whales.COAST)
	_cords.queue_redraw()
	queue_redraw()


func _eye(way: float) -> Vector2:
	return Vector2(189 * way, _shade.position.y + 81.0 * _shade.scale.y)


func _suspend() -> void:
	for pin in _eyes:
		var way := signf(pin.x)
		var h := pin + Vector2(5 * way, 12)
		var eye := _eye(way)
		Ties.braid(_cords, h, eye)
		_cords.draw_arc(eye, 4, 0, TAU, 18, Color("#9f2629"), 2.5, true)


func _draw() -> void:
	var pressed := 32 * _press - 20 * _after
	var bottom := Vector2(0, 120 - pressed)
	var tint := AMBER if _awake else ICE
	Glow.glow(self, bottom, Vector2(320, 156), Color(tint, 0.18 + 0.42 * _beam))
	for pin in _eyes:
		var way := signf(pin.x)
		var anchor := pin + Vector2(5 * way, 12)
		var loop := _eye(way)
		for i in range(1, 10):
			var at := anchor.lerp(loop, i * 0.1)
			if _beam > 0:
				Stars.star(self, at + Vector2.UP * 7, _beam * 6.0, Color(AMBER, _beam), _clock + i)
		Glow.glow(self, anchor, Vector2.ONE * 48, Color(tint, _beam * 0.7))
	Glow.glow(self, Vector2.ZERO, Vector2(238, 24), Color(AMBER, _reach * 0.18 + _beam * 0.42))
	Glow.glow(self, _wick, Vector2(111, 74), Color(tint, _reach * 0.36 + _beam * 0.35))
	var power := maxf(_reach * 0.37, _beam)
	for i in 25:
		var t := fposmod(i * 0.382 + _clock * (0.41 + 0.11 * (i % 3)), 1.0)
		var point := Vector2(sin(i * 1.47) * 152 * t, lerpf(_wick.y, bottom.y, t))
		var flash := sin(t * PI) * power
		Stars.star(self, point, (3 if i % 4 else 6) * flash, Color(AMBER, flash), _clock + i)
	for way in [-1, 1]:
		var lip := Vector2(291 * way, 130)
		var near := 1.0 - smoothstep(168, 405, _approach.distance_to(lip))
		if near < 0.01:
			continue
		for i in 11:
			var t := fposmod(_clock * 0.85 + i * 0.511, 1)
			var point := lip - Vector2(way * (103 * t + 34 * sin(i * 4.22)), t * 157)
			Stars.star(self, point, 3 + i % 4, Color(ICE, 0.83 * near * sin(t * PI)), _clock + i)
	if _lit or _press > 0:
		for i in 19:
			var f := fposmod(_clock * 0.58 + i / 19.0, 1)
			var spot := Vector2(sin(i * 23.72) * 174, -f * 112.0)
			Stars.star(self, spot, 5.1 * _beam, Color(tint, _beam * sin(f * PI)), _clock)
