extends Node2D

const Fish := preload("res://scripts/effects/ArcticChar.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Blade := preload("res://scripts/systems/ChoirBrass.gd")
const COLORS := ["#ff6049", "#ffac59", "#ffe789", "#91ffd9", "#5edaff", "#819cff", "#c382ff"]
var _high := 0.0
var _span := 0.0
var _gap := 0.0
var _time := 0.0
var _rush := 0.0
var _rate := 0.0
var _phase := 0.0
var _flood := ShaderMaterial.new()
var _wheel: Sprite2D
var _fish: Array[Fish] = []


func pour(height: float, split: bool, hot: bool) -> void:
	_high = height
	_span = 757 if split else 554 if height > 360 else 475
	_gap = 0.31 if split else 0.185
	var veil := ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.size = Vector2(_span, height + 28)
	veil.position = Vector2(-0.5 * _span, -height)
	_flood.shader = preload("res://scripts/effects/RiverMist.gdshader")
	_flood.set_shader_parameter("gap", _gap)
	_flood.set_shader_parameter("sun", 0.86 if hot else 0.2)
	veil.material = _flood
	veil.z_index = -3
	add_child(veil)
	_wheel = Blade.piece(self, Blade.WHEEL, Vector2(0, -48), 108)
	_wheel.z_index = -1
	for i in 4:
		var trout := Fish.new()
		trout.golden = i == 0
		trout.scale.y = 0.98 if i == 0 else 0.57 + i * 0.063
		trout.z_index = -2
		_fish.append(trout)
		add_child(trout)


func move(dt: float, open: bool, power: float) -> void:
	_time = fposmod(_time + dt, TAU * 60)
	_rush = move_toward(_rush, 1 if open else power * 0.21, dt * 3.8)
	_rate = move_toward(_rate, -1.55 if open else 0.87, dt * 11)
	_phase += _rate * dt
	_wheel.rotation += _rate * dt * 2.2
	_flood.set_shader_parameter("phase", _phase)
	_flood.set_shader_parameter("head", _rush)
	for i in _fish.size():
		var way := 1 if i % 2 == 0 else -1
		var t := fposmod(_time * (0.42 + i * 0.049) + 0.27 * i, 1)
		var stretch := 110 + 118 * _rush
		var rise := (0.26 if i else 0.49) * (_high - 88) + _rush * (_high * 0.57)
		var arc := sin(t * PI)
		var at := Vector2((t - 0.5) * stretch * way, 1 - rise * arc)
		at.x += way * (64 + 18 * i)
		_fish[i].modulate.a = smoothstep(0.0, 0.36, arc)
		_fish[i].swim(at, way, _time * 17 + i, atan2(-cos(t * PI) * rise * PI, stretch), 0.12)
	queue_redraw()


func _draw() -> void:
	var centre := Vector2(0, -48)
	Wash.glow(self, centre, Vector2(91,104), Color(1, 0.78, 0.42, 0.74 if _rush < 0.04 else 0.28))
	var pulse := sin(_time * 4.9) * 0.5 + 0.5
	draw_arc(centre, 48 + 6 * pulse, 0, TAU, 47, Color(1, 0.84, 0.48, 0.3 + 0.5 * pulse), 2.1, true)
	for i in 64:
		var t := fposmod(_time * (0.81 + i % 4 * 0.12) + i * 0.282, 1)
		var way := 1 if i % 2 == 0 else -1
		var wave := sin(PI * t)
		var x := way * (41 + (0.51 + 0.42 * sin(6.9 * i)) * (141 + 37 * _rush) * t)
		var s := Vector2(x, 4 - wave * (13 + 85 * _rush + i % 19 * 4))
		var c := Color(0.77, 0.96, 1, 0.84 * wave)
		draw_line(s, s + Vector2(3 * way, -(7 + _rush * 5) * cos(PI * t)), c, 0.9 + 0.64 * (i % 4), true)
	# A faint mist bow clings to the valve. The same bow climbs to
	# the head of the flume while the fish and the skier run upstream.
	var arc := Vector2(0, -36 - (_high - 178) * _rush)
	var radius := minf(239, 0.51 * _high) + _rush * 21
	var alpha := 0.049 + 0.31 * _rush
	if _rush > 0.1:
		Wash.glow(self, arc + Vector2.UP * radius, Vector2(253, 69), Color(1, 0.92, 0.66, 0.27 * _rush))
	var colors := PackedColorArray()
	var points := PackedVector2Array()
	for band in COLORS.size():
		colors.clear()
		points.clear()
		for j in 51:
			var u := j / 50.0
			var aim := Vector2.from_angle(PI * (0.963 + u * 1.074))
			var flow := sin(_time * 2.3 - u * 16 - band * 0.18)
			var ray := arc + aim * (radius - 3.15 * band + 1.56 * flow)
			var fade := smoothstep(0, 0.62, sin(u * PI))
			points.append(ray)
			colors.append(Color(COLORS[band], alpha * fade * (0.8 + 0.2 * flow)))
			if band == 2 and j % 4 == 0:
				var wink := maxf(0, sin(2.8 * _time + j * 7.23))
				Wash.glow(self, ray, Vector2(13, 13), Color(1, 0.97, 0.78, wink * fade * _rush))
		draw_polyline_colors(points, colors, 6.7, true)
