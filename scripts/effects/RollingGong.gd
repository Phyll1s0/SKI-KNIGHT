extends Node2D

const Sun := preload("res://scripts/effects/SunBrass.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Tray := preload("res://scripts/effects/WorkshopTray.gd")
const Lamp := preload("res://scripts/systems/PassLantern.gd")
const GOLD := Color("#ffc661")
const COLD := Color("#95c2db")
const MOUTH := 408.0
const WIDTH := 113.0

var _rim: Sprite2D
var _ski: Sprite2D
var _pip: Sprite2D
var _flare: PointLight2D
var _plate: Node2D
var _bells: Array[Sprite2D] = []
var _knots := PackedVector2Array()
var _spark: Sprite2D
var _throw: Vector2
var _radius := 0.0
var _heat := 0.0
var _way := 1.0
var _carry := 0.0
var _age := 0.0
var _greeting := 0.0
var _beats := [0.0, 0.0]
var _lit := [false, false]


func fit(plate: Node2D, radius: float, half: float, notes: PackedVector2Array, source: Vector2) -> void:
	_plate = plate
	_throw = source
	_radius = radius
	var hub := Vector2.DOWN * radius
	_rim = Sun.piece(plate, Sun.GONG, hub, 2 * radius + 2.0)
	_ski = Sun.piece(plate, Sun.RUNNER, Vector2.ZERO, half * 2.0)
	_pip = Tray.sprite(plate, Tray.CAST, 34, hub)
	_pip.offset = Vector2.ZERO
	_flare = Lamp.spill(plate, hub, Vector2(390, 281), GOLD, 0.0, -6, -1)
	_spark = Sun.piece(self, Sun.PENDANT, source, 31)
	_spark.offset.y -= 310
	_spark.visible = false
	var arm := MOUTH * WIDTH / Sun.CELLS[Sun.BELL].size.x
	for note in notes:
		var knot := note + Vector2.UP * arm
		_knots.append(knot)
		_bells.append(Sun.piece(self, Sun.BELL, knot, WIDTH))


func fly(ratio: float) -> void:
	_spark.visible = ratio > 0 and ratio < 1
	if _spark.visible:
		_spark.position = _throw.lerp(_plate.position, ratio) + Vector2.UP * 122 * sin(PI * ratio)
		_spark.rotation = -1.19 + 0.49 * ratio
		_spark.modulate.a = smoothstep(0.0, 0.11, ratio)


func ready_to_strike(index: int) -> bool:
	return _beats[index] <= 0.1


func call_bell(index: int) -> void:
	_beats[index] = 1.0
	_lit[index] = true


func tune(index: int, lit: bool) -> void:
	_lit[index] = lit


func mouth(index: int) -> Vector2:
	return _bells[index].to_global(Vector2(0, MOUTH))


func turn(dt: float, power: bool, spin: float, wait: bool, ember: bool) -> void:
	_age = fposmod(_age + dt, TAU * 20)
	_heat = move_toward(_heat, 1.0 if power else 0.0, dt * 5.4)
	_carry = move_toward(_carry, minf(1.0, absf(spin) * 0.0025), dt * 5.0)
	_greeting = move_toward(_greeting, 1.0 if wait else 0.0, dt * 6.0)
	if spin != 0.0:
		_way = signf(spin)
	_rim.rotation = fposmod(_rim.rotation + spin * dt / _radius, TAU)
	_rim.self_modulate = Color("#627991").lerp(Color.WHITE, _heat)
	_ski.visible = _heat > 0
	_ski.self_modulate.a = _heat
	_pip.visible = ember and _heat > 0
	_pip.self_modulate = Color(1.4, 1.02, 0.68, _heat)
	_flare.energy = _heat * (0.57 + 0.30 * _carry + 0.32 * _greeting)
	for i in _bells.size():
		_beats[i] = maxf(0.0, _beats[i] - 0.62 * dt)
		var pulse: float = _beats[i]
		var bell := _bells[i]
		bell.rotation = 0.025 * sin(1.6 * _age + i) - sin((1 - pulse) * 13) * pulse * 0.67
		bell.self_modulate = Color("#6e8396").lerp(
				Color(1.61, 1.33, 0.80) if _lit[i] else Color.WHITE, _heat)
	queue_redraw()


func _draw() -> void:
	var hub := _plate.position + Vector2.DOWN * _radius
	if _spark.visible:
		Glow.glow(self, _spark.position, Vector2.ONE * 231, Color(GOLD, 0.79))
		for i in 7:
			draw_circle(_spark.position + Vector2(-13 * i, 16 * sin(6.7 * _age + i)), 4 - 0.4 * i,
					Color(GOLD, 0.87 - i * 0.11), true, -1, true)
	for i in _knots.size():
		var hit := to_local(mouth(i))
		Sun.chain(self, _knots[i], 957)
		var pulse: float = _beats[i]
		var bright := _heat * (1.0 - smoothstep(199, 545, absf(hit.x - hub.x)))
		var hue := GOLD if _lit[i] else COLD
		Glow.glow(self, hit, Vector2(237, 206), Color(hue, 0.09 + bright * 0.39 + pulse * 0.52))
		if pulse > 0.57:
			var t := (1 - pulse) / 0.43
			draw_arc(hit, 35 + 147 * t, 0.0, TAU, 64, Color(GOLD, 0.79 * (1 - t)), 2, true)
	if _heat <= 0:
		return
	var glow := 0.19 + 0.42 * _greeting + 0.17 * _carry + 0.05 * sin(3 * _age)
	Glow.glow(self, hub, Vector2(281, 207), Color(GOLD, glow * _heat))
	if _carry > 0:
		for i in 13:
			var t := fposmod(2.8 * _age + float(i) / 13.0, 1)
			var point := hub + Vector2(-_way * t * 142, _radius - (17 + (i * 17) % 51) * sin(t * PI))
			draw_circle(point, 3.3 * (1 - t), Color(GOLD, _carry * (1 - t)), true, -1, true)
