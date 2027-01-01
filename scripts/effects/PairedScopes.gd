extends Node2D

# From either end of the meridian the same four companion stars are
# visible. The two polar instruments instead bring a split halo into
# register. The mount itself remains the only interaction target.
const Chart := preload("res://scripts/effects/StarChart.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Home := preload("res://scripts/patrol/LastLantern.gd")
const SKY := ["sky_east", "sky_west"]
const STARS := ["dawn_light", "dusk_light"]
const WINDOWS := [Home.MILE, Home.LAKE, Home.HOME]
const FIELD := [Vector2(-57, -21), Vector2(-35, 13), Vector2(0, 0),
		Vector2(33, -29), Vector2(62, -20)]
const SUN := Color("#ffce69")
const BLUE := Color("#74f2ff")
const GLINT := Color("#ffeabd")

var paired := false
var _side := 1.0
var _polar := false
var _elapsed := 0.0
var _focus := 0.0
var _windows := PackedVector2Array()
var _peer: String
var _rider: Node2D


func mount(tripod, west: bool) -> void:
	name = "SkyReading"
	z_index = -1
	_rider = tripod.rider
	_side = -1.0 if west else 1.0
	_polar = tripod.data.flag in SKY
	var pair := SKY if _polar else STARS
	_peer = pair[0] if west else pair[1]
	_read()
	tripod.add_child(self)
	GameManager.story_flag_changed.connect(_changed)
	hide()
	set_process(false)


func _changed(key: String, _active: bool) -> void:
	if key == _peer or key in WINDOWS:
		_read()


func _read() -> void:
	paired = GameManager.has_story_flag(_peer)
	_windows.clear()
	if _polar:
		for i in 3:
			if GameManager.has_story_flag(WINDOWS[i]):
				_windows.append(Vector2((i - 1) * 24, 25 - abs(i - 1) * 6))


func settle(ring: Vector2, amount: float) -> void:
	position = ring
	_focus = amount
	visible = amount > 0.001
	set_process(visible)


func _process(dt: float) -> void:
	_elapsed = fposmod(_elapsed + dt, TAU * 25)
	if is_instance_valid(_rider) and absf(global_position.x - _rider.global_position.x) < 1280:
		queue_redraw()


func _draw() -> void:
	var star := Vector2(239 * _side, -84)
	var tint := SUN if _side > 0 else BLUE
	var normal := star.normalized().orthogonal()
	var strength := _focus * (0.92 + 0.08 * sin(2.3 * _elapsed))
	var width := 29.0 * strength
	var scatter := 0.23 * strength
	for i in 3:
		var edge := star + normal * (i - 1) * width
		var near := normal * 10.0
		var far := normal * width
		var light := tint.lerp(Color.WHITE, 0.42) if i == 1 else tint
		var clear := Color(light, 0.0)
		var flash := Color(light, scatter)
		draw_polygon(PackedVector2Array([-near, edge - far, edge + far, near]),
				PackedColorArray([flash, clear, clear, flash]))
	Glow.glow(self, Vector2.ZERO, Vector2(38, 45), Color(tint, strength * 0.88))
	for i in 25:
		var t := fposmod(0.31 * _elapsed + 0.617 * i, 1.0)
		var point := star.lerp(Vector2.ZERO, t) + normal * (1 - t) * 31 * sin(2.5 * i + t * 3.1)
		draw_circle(point, 0.8 + 0.38 * (i % 4), Color(GLINT, strength * sin(PI * t)), true, -1, true)
	Glow.glow(self, star, Vector2(125, 93), Color("#13205e", strength * 0.68))
	if _polar:
		_halo(star, strength)
	else:
		_meridian(star, strength)


func _meridian(at: Vector2, power: float) -> void:
	var previous: Vector2
	for i in FIELD.size():
		var here: Vector2 = at + FIELD[i]
		if i:
			draw_line(previous, here, Color(GLINT, power * 0.64), 1.3, true)
		previous = here
		Chart.star(self, here, 24.0 if i == 2 else 7.4, Color(SUN, power), _elapsed + 0.7 * i)
	if paired:
		var phase := _elapsed * 0.69
		draw_arc(at, 40, 0, TAU, 72, Color(BLUE, 0.52 * power), 1.3, true)
		Chart.star(self, at + Vector2.RIGHT.rotated(phase) * 40, 9, Color(BLUE, power), _elapsed)


func _halo(at: Vector2, power: float) -> void:
	for side in [1.0, -1.0]:
		var held: bool = side == _side or paired
		var alpha := power if held else 0.13 * power
		var start := PI * (0.5 if side < 0 else -0.5)
		var hue := SUN if side > 0 else BLUE
		# Prism and shade meet without adding another moon to the sky.
		for j in 3:
			var radius := 45.0 + j * 4
			var arc := Color(hue, alpha * (0.97 if j == 0 else 0.38))
			draw_arc(at, radius, start + 0.032, start + PI - 0.032, 48, arc, 2.7 - j * 0.72, true)
		for j in 13:
			var ray := Vector2.RIGHT.rotated(start + PI * (j + 0.5) / 13.0)
			draw_line(at + ray * 58, at + ray * (68 if j % 3 == 0 else 61), Color(hue, alpha), 1.4, true)
	for point in _windows:
		Chart.star(self, at + point, 6.7, Color(SUN, power), _elapsed + point.x)
	if paired:
		Chart.star(self, at + Vector2.UP * 11, 20, Color(Color.WHITE, power), _elapsed)
