extends Node2D

const Calf := preload("res://scripts/effects/StarWhale.gd")
const Mirror := preload("res://scripts/effects/WellMirror.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Light := preload("res://scripts/effects/StarChart.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const COOL := Color("#75f0ff")
const WARM := Color("#ffd578")
const SEAT := Vector2(0, -106)
var _calf := Calf.new()
var _guide: Calf
var paired := false
var _rim: Polygon2D
var _rail: PackedVector2Array
var _clock := 0.0
var _side := 1
var _crest := 0.0
var _width := 0.0
var _age := -1.0
var _spray := 0.0
var _tip := COOL
var _lit := false
var _invite := 0.0


func prepare(rail: PackedVector2Array, side: int, span: float, together := false) -> void:
	_rail = rail
	_side = side
	_width = span
	_rim = Mirror.bezel(self, SEAT, 0.22)
	paired = together
	if paired:
		_guide = Calf.new()
		_guide.z_index = -3
		add_child(_guide)
	add_child(_calf)


func leap(clock: float, age: float, crest: float, helped: bool, spray: float, seen: bool, x: float) -> void:
	_clock = clock
	_age = age
	_crest = crest
	_spray = spray
	_lit = seen
	_invite = 0.0 if seen or age >= 0 else 1.0 - smoothstep(290, 710, absf(x))
	_tip = WARM if helped else COOL
	_rim.modulate = Color("#bbcde5") if not seen else Color(1.24, 1.13, 0.98)
	var calf_at := SEAT + Vector2(0, 7 * sin(_clock * 3.15))
	var pose := Calf.REST
	var size := 0.218
	var angle := 0.05 * sin(_clock * 3.15)
	if _invite > 0.0:
		var lift := _invite * smoothstep(0.34, 1.0, sin(clock * 4))
		calf_at.y -= lift * 14.0
		angle -= lift * 0.22
	if age >= 0:
		var t := minf(age / 1.16, 1.0)
		calf_at.x = _side * (t * (_width + 421.0))
		calf_at.y -= 180 * sin(PI * t) + t * 67
		size += 0.43 * sin(PI * t)
		angle = -0.31 * cos(PI * t)
		pose = Calf.BREACH if t < 0.35 else (Calf.COAST if t < 0.65 else Calf.DIVE)
		_calf.modulate.a = 1.0 - smoothstep(0.68, 1.0, t)
	else:
		_calf.modulate.a = 1.0
	_calf.visible = _calf.modulate.a > 0.0
	if _calf.visible:
		_calf.position = calf_at + Vector2(31 * size * _side, -83 * size)
		_calf.scale = Vector2(_side * size, size)
		_calf.swim(clock, angle, pose)
	if paired:
		_follow(age)
	queue_redraw()


# The second silhouette from the well answers beneath the real wave.
# Keep the mother lower and later so she never hides the crest or calf.
func _follow(age: float) -> void:
	var t := clampf((age - 0.14) / 1.35, 0, 1)
	_guide.visible = t > 0 and t < 1.0
	if not _guide.visible:
		return
	var size := 0.26 + 0.39 * sin(t * PI)
	_guide.position = Vector2(_side * (t * (_width + 340) - 74), -68 - 69 * sin(t * PI))
	_guide.scale = Vector2(size * _side, size)
	_guide.modulate = Color(1.28, 1.10, 0.84, 0.66 * sin(t * PI))
	_guide.swim(_clock, -0.13 * cos(t * PI), Calf.RISE if t < 0.4 else Calf.COAST)


func _draw() -> void:
	var wash := 0.38 if _age < 0 else 0.13
	draw_circle(SEAT, 78, Color("#17275dc0"), true, -1, true)
	Glow.glow(self, SEAT, Vector2(107, 109), Color(_tip, wash))
	for i in 7:
		var angle := fposmod(i * 0.91 + _clock * 0.56, TAU)
		var place := SEAT + Vector2.RIGHT.rotated(angle) * 73
		Light.star(self, place, 2.8 + 1.2 * sin(angle), _tip, _clock)
	# The calf blows one short arc towards the new bank. No text
	# or marker is needed on the normal, hints-off downhill.
	if _invite > 0:
		for i in 21:
			var beat := fposmod(_clock * 2 / PI - i * 0.013, 1)
			var t := clampf(beat * 1.53, 0, 1)
			var droplet := SEAT + Vector2((21 + t * 198) * _side, -105 * sin(2.75 * t))
			droplet.y += (i % 3 - 1) * t * 16
			draw_circle(droplet, 4.4 - 0.126 * i, Color(_tip, _invite * sin(t * PI)), true, -1, true)
	if _lit:
		Light.star(self, Vector2.UP * 197, 11.0, WARM, _clock)
	if _crest <= 103:
		return
	var wet := PackedVector2Array()
	for i in _rail.size():
		var p := _rail[i if _side > 0 else -1 - i]
		if absf(p.x) <= _crest:
			wet.append(p)
		else:
			wet.append(Land.foot(_rail, _side * _crest))
			break
	for i in range(1, wet.size()):
		var p := wet[i - 1]
		var q := wet[i]
		var tail := Vector2(-13 * _side, 39.0)
		var hue := COOL.lerp(_tip, smoothstep(458.0, _width, absf(p.x)))
		draw_polygon(PackedVector2Array([p,q,q+tail,p+tail]),
				PackedColorArray([Color(hue,0.95),Color(hue,0.95),Color(hue,0),Color(hue,0)]))
	draw_polyline(wet, Color("#10587c"), 10, true)
	draw_polyline(wet, COOL, 7, true)
	draw_polyline(wet, Color("#e4fcff"), 3, true)
	for j in 28:
		var t := fposmod(_clock * 0.43 + j * 0.129, 1)
		var x := lerpf(112, _width, t)
		if x > _crest:
			continue
		var ice := Land.foot(_rail, x * _side)
		Light.star(self, ice + Vector2.DOWN * (16 + 10 * sin(j + t * TAU)), 3.6, _tip, _clock)
	if _crest < _width:
		Glow.glow(self, wet[-1], Vector2(52,43), Color(COOL,0.94))
		return
	var foam := wet[-1]
	Glow.glow(self, foam, Vector2(118,76), Color(_tip, 0.7))
	for i in 35:
		var t := fposmod(_clock * 1.7 + i * 0.23, 1)
		var p := foam + Vector2((29 + 12 * sin(i * 3.5)) * t * _side, -sin(t * 2.46) * (21 + 8 * (i % 5)))
		p.y -= t * 139 * _spray
		draw_circle(p, 2.2 + 1.9 * sin(t*PI), Color(_tip,1-t), true, -1, true)
