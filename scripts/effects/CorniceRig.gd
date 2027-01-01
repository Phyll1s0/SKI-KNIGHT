extends Node2D

const Lamp := preload("res://scripts/effects/DoorLight.gd")
const Star := preload("res://scripts/effects/StarChart.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Mirror := preload("res://scripts/effects/WellMirror.gd")
const ICE := Color("#82eafa")
const FIRE := Color("#ffd485")
const BRAID := Color("#993333")
const STAR := Color("#ffffea")
const HEIGHTS := [126.0, 139.0, 157.0]

var _posts: Array[Sprite2D] = []
var _pins := PackedVector2Array()
var _hut: Lamp
var _bird: Sprite2D
var _clock := 0.0
var _stage := -1
var _cross := false
var _west := true
var _warm := 0.0
var _shine := [0.0, 0.0]
var _pull := 0.0
var _hand: Vector2
var _lift := 0.0
var _joint: Vector2
var _wind := 1.0
var _flash := 0.0


func rig(key: String, feet: PackedVector2Array, won: bool) -> void:
	_stage = Lamp.JOBS.find(key)
	_cross = key == "night_arc"
	for i in 2:
		var side := 1 if i == 0 else -1
		var mast: Sprite2D
		if _stage == -1:
			mast = Lamp.piece(self, Lamp.MAST, feet[i], 116)
			_pins.append(feet[i] + Vector2(0, -93))
		else:
			var color := Lamp.BLUE if _stage == 1 else Lamp.RED
			var height: float = HEIGHTS[_stage]
			mast = Lamp.piece(self, color, feet[i], height)
			_pins.append(feet[i] + Vector2(0, -height * 0.765))
		mast.scale.x *= side
		_posts.append(mast)
		_shine[i] = 1.0 if won else 0.0
	if _stage >= 0:
		_hut = Lamp.new()
		_hut.hang(self, _stage, 87)
		_hut.z_index = 1
		if _stage == 2:
			_bird = Mirror.sunbird(self, 112)
			_bird.z_index = 2
			_bird.hide()
	for side in [-1, 1]:
		var anchor := Lamp.piece(self, Lamp.MAST, Vector2(side * 51, 4), 86)
		anchor.z_index = -1
	_joint = Vector2(0, -37)
	Lamp.piece(self, Lamp.SPOOL, _joint, 39)
	_warm = 1.0 if won else 0.0


func pose(dt: float, boot: Vector2, bank: int, won: bool, sails: bool, lift: bool, line: bool) -> void:
	_clock = fposmod(_clock + dt, 60.0 * TAU)
	if won and _warm == 0:
		_flash = 1.0
	_flash = maxf(0.0, _flash - 0.61 * dt)
	_warm = move_toward(_warm, 1 if won else 0, dt * 1.58)
	_hand = boot + Vector2.UP * 23
	_lift = move_toward(_lift, 1.0 if lift else 0.0, dt * 3.5)
	_pull = move_toward(_pull, 1.0 if line else 0.0, dt * (7 if line else 3))
	if bank != 0:
		_west = bank == 1
	elif absf(boot.x) > 377:
		_west = boot.x < 0
	for i in 2:
		var flag := _posts[i]
		var amount := 1.0 if won or bank == i + 1 else 0.0
		_shine[i] = move_toward(_shine[i], amount, dt * 3.38)
		flag.self_modulate = Color("#98a7cc").lerp(Color(1.29, 1.19, 1.01), _shine[i])
	if _stage >= 0:
		_hut.position = _pins[0].lerp(_pins[1], 0.5) + Vector2(0, lerpf(204, 64, _warm))
		_hut.rotation = 0.08 * sin(_clock * 2.51) + _flash * 0.32 * sin(_clock * 8)
		_hut.light(maxf(0.16, _warm + 0.48 * _flash))
	if _bird:
		_bird.visible = sails
		_wind = move_toward(_wind, 1 if _west else -1, dt * 3.2)
		var t := smoothstep(-253, 250, boot.x + _wind * 148)
		_bird.position = _pins[0].lerp(_pins[1], t) + Vector2(0, -58 - 82 * sin(t * PI) + 5 * sin(_clock * 4.0))
		_bird.flip_h = _wind < 0
	queue_redraw()


func _draw() -> void:
	if _stage >= 0:
		for i in 2:
			var pin := _pins[i] + Vector2.DOWN * 32
			var through := pin.lerp(_hut.position, 0.5) + Vector2(0, 8.0)
			_twine(PackedVector2Array([pin, through, _hut.position]), Lamp.GILT, 0.95)
		if _bird and _bird.visible:
			Glow.glow(self, _bird.position, Vector2(126, 73), Color(FIRE, 0.5))
	else:
		_constellation()
	for i in 2:
		var a: float = _shine[i]
		var pin := _pins[i]
		if _stage == -1 or a > 0:
			var color := ICE if _stage in [-1, 1] and i == 0 else FIRE
			Glow.glow(self, pin, Vector2.ONE * 69, Color(color, a * 0.4))
			Star.star(self, pin, 8 + 8 * a if _stage == -1 else a * 8, color, _clock)
	if _flash > 0:
		for i in 21:
			var t := 1 - _flash
			var point := _pins[0 if _west else 1] + Vector2.from_angle(0.38 * i - 3.25) * t * (57 + 6 * i)
			Star.star(self, point, 6 * _flash, Color(FIRE, _flash), _clock)
	_winch()


func _twine(points: PackedVector2Array, tint: Color, gauge: float) -> void:
	draw_polyline(points, Lamp.INK, gauge + 2.0, true)
	draw_polyline(points, tint, gauge, true)


func _winch() -> void:
	var amber := ICE if _stage == 1 or _stage < 0 else FIRE
	var strength := 0.51 + 0.42 * maxf(_pull, _lift)
	Glow.glow(self, _joint, Vector2(153, 99), Color(amber, strength * 0.5))
	if _pull > 0:
		# Stay above the snow even when both ends are down in the bowl.
		var rope := PackedVector2Array()
		var thread := _joint.lerp(_hand, _pull)
		for i in 19:
			var t := i / 18.0
			var bow := sin(t * PI) * (6 - 15 * _lift)
			rope.append(_joint.lerp(thread, t) + Vector2(0, bow))
		_twine(rope, BRAID.lerp(Lamp.GILT, _lift), 2.7)
	if TrailOptions.values.snow or _pull > 0:
		for i in 24:
			var t := fposmod(0.43 * _clock + i * 0.618, 1)
			var x := sin(1.32 * i + t * 1.9) * (44 + 87 * t)
			var rise := 144 + _lift * 154
			var snow := _joint + Vector2(x, -11 - t * rise)
			draw_line(snow, snow + Vector2(2.4 * sin(i), 6 + _lift * 11), Color(amber, strength * sin(PI * t)), 1.73, true)


func _constellation() -> void:
	# Distant companion stars lead over the long span. Two intersecting
	# trails mark the steep reverse passage beyond the paired telescopes.
	var a := _pins[0]
	var b := _pins[1]
	var arcs := 2 if _cross else 1
	for arc in arcs:
		var last := a
		for i in range(1, 13):
			var t := i / 12.0
			var here := a.lerp(b, t)
			var arc_y := -123.0 * sin(PI * t)
			if _cross:
				arc_y = (1 - arc * 2) * sin(TAU * t) * 53.0 - 87.0 * sin(PI * t)
			here.y += arc_y
			var ink := ICE.lerp(FIRE, t if arc == 0 else 1.0 - t)
			draw_line(last, here, Color(ink, 0.19 + 0.36 * _warm), 1.43, true)
			if i % 2 == 0 and i < 12:
				var beam := fposmod(_clock * 0.42, 1.0)
				var gleam := 1.0 - smoothstep(0.0, 0.17, absf(beam - (t if _west else 1.0 - t)))
				Star.star(self, here, (6 if _cross else 10) + 9 * gleam, ink, _clock + i)
			last = here
