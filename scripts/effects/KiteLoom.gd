extends Node2D

# The leading swallow leaves the roller, then pulls out the next length
# behind it. Only the embroidered hem ripples under a taut ski edge.
const Lamp := preload("res://scripts/effects/DoorLight.gd")
const Star := preload("res://scripts/effects/StarChart.gd")
const Cloth := preload("res://scripts/effects/RidgeStandard.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Mirror := preload("res://scripts/effects/WellMirror.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const LIGHT := Color("#fff4ce")
const FIRE := Color("#ffba56")
const SHADE := Color("#271a25")
const DYE := preload("res://scripts/effects/ReturnDye.gdshader")
const BAYS := 92

var _back := Node2D.new()

var _posts := PackedVector2Array()
var _anchors := PackedVector2Array()
var _steps: Array
var _travel: Array
var _lines: Array[PackedVector2Array] = []
var _birds: Array[Sprite2D] = []
var _drums: Array[Sprite2D] = []
var _pinned: Array[Vector2] = []
var _clock := 0.0
var _near: Vector2
var _flight := 0.0
var _snow := 0.0
var _stage := 0


func weave(ground: PackedVector2Array, rows: Array, turns: Array, sides: Array) -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var dye := ShaderMaterial.new()
	dye.shader = DYE
	_back.material = dye
	add_child(_back)
	_back.draw.connect(_band.bind(1, _back))
	_travel = sides
	for i in 3:
		var band := PackedVector2Array(rows[i])
		_lines.append(band)
		var end := band[0 if sides[i] > 0 else 1]
		var root := Land.foot(ground, end.x)
		_posts.append(root)
		_anchors.append(end)
		_pinned.append(Land.foot(band, turns[i]) + Vector2.UP * 99)
		if i < 2:
			var post := Lamp.piece(self, Lamp.MAST, root + Vector2.DOWN * 5, 135 + 18 * i)
			post.z_index = -1
		var spool := Lamp.piece(self, Lamp.SPOOL, end + Vector2.DOWN * 27, 26)
		spool.rotation = PI / 2
		_drums.append(spool)
		var bird := Mirror.sunbird(self, 119 if i == 0 else 84)
		_birds.append(bird)
	var landing := _lines[2][1]
	_anchors.append(landing)
	var other := Land.foot(ground, landing.x)
	_posts.append(other)
	Lamp.piece(self, Lamp.MAST, other + Vector2.DOWN * 5, 163).z_index = -1


func pose(dt: float, stretch: Array[float], rider: Vector2, free: bool, aloft: bool) -> void:
	_clock = fposmod(_clock + dt, 40 * TAU)
	_steps = stretch
	_near = rider
	_stage = 2 if stretch[2] > 0 else (1 if stretch[1] > 0 else 0)
	var open := smoothstep(0, 1, stretch[_stage])
	var thread := _pinned[_stage]
	if _stage:
		thread = _pinned[_stage-1].lerp(thread, open)
		thread.y -= 82 * sin(open * PI)
	_snow = move_toward(_snow, 1.0 if aloft else 0.0, dt * 5.0)
	_flight = minf(1.0, _flight + dt * 0.88) if free else 0.0
	var go := smoothstep(0.0, 1.0, _flight)
	for i in 3:
		var bird := _birds[i]
		bird.visible = i == 0 or free and go > 0.06
		bird.flip_h = _stage == 1
		var aim := thread
		var dx := 56 * sin(1.9 * _clock + i)
		var avoid := 1.0 - smoothstep(38, 160, thread.distance_to(rider + Vector2.UP * 40))
		var ahead := clampf(rider.x - thread.x, 0.0, 938.0)
		aim.x += dx + go * (200 - i * 138 + ahead)
		aim.y += 19 * sin(_clock * 2.9 - i * 0.8) - avoid * 77 * (1.0 - go)
		aim.y += (-51 - i * 57 + 0.23 * ahead) * go
		bird.position = aim
		bird.rotation = 0.1 * sin(2.1 * _clock + i) - (0.16 + 0.19 * i) * sin(_flight * PI)
		var roller := _drums[i]
		roller.visible = _steps[i] > 0 or i == _stage + 1
		roller.modulate = Color("#936369").lerp(Color.WHITE, _steps[i])
		var u := smoothstep(0, 1, _steps[i])
		roller.position = _anchors[i].lerp(_lines[i][0 if i == 1 else 1], u) + Vector2.DOWN * 27
		roller.rotation = PI / 2 + 0.17 * sin(u * TAU * 3)
	_back.queue_redraw()
	queue_redraw()


func _draw() -> void:
	if _steps.is_empty():
		return
	for i in 4:
		if i > _stage + 1:
			continue
		var end := _anchors[i]
		var foot := _posts[i] - Vector2(0, 102)
		var strength := 1.0 if i <= _stage or _stage == 2 else 0.48
		if i == 3 and _stage != 2:
			continue
		if i == 2:
			var elbow := _lines[1][0]
			var shoe := _anchors[0]
			_pole(shoe, elbow, strength)
			_rope(_posts[0] + Vector2.UP * 63, elbow, strength * 0.72)
			foot = elbow
		if i == 3 and _steps[2] == 1:
			_rope(foot, Land.foot(_lines[2], end.x - 68), strength)
		_pole(foot, end, strength)
		if i == 1 and _steps[0] == 1:
			_rope(end, _lines[0][1], strength)
	_band(0, self)
	_band(2, self)
	for i in 3:
		if not _birds[i].visible:
			continue
		var leader := _birds[i].position
		Glow.glow(self, leader, Vector2(113, 65), Color(FIRE, 0.45))
		for k in 6:
			var t := fposmod(_clock * 0.8 + k / 6.0, 1.0)
			Star.star(self, leader + Vector2(-_travel[_stage] * (29 + 82 * t), sin(3 * t + k) * 21),
					5.8 * sin(PI * t), LIGHT, _clock + k)


func _pole(start: Vector2, end: Vector2, amount: float) -> void:
	var dir := start.direction_to(end)
	var facing := dir.orthogonal()
	var shine := facing * 3
	draw_line(start, end, Color(SHADE, amount), 12.0, true)
	draw_line(start, end, Color("#754136", amount), 8.5, true)
	draw_line(start + shine, end + shine, Color("#d59c63", amount), 2.1, true)
	var sections := maxi(1, roundi(start.distance_to(end) / 98.0))
	for n in sections:
		var lash := end.lerp(start, (n + 0.14) / sections)
		for j in [-3, 0, 3]:
			var tie: Vector2 = lash + dir * j
			draw_line(tie - facing * 7, tie + facing * 7 + dir * 2,
					Color(Lamp.GILT if j else SHADE, amount), 2.9, true)
	draw_circle(end, 8.1, Color(SHADE, amount), true, -1, true)
	draw_circle(end, 5.7, Color(FIRE, amount), true, -1, true)


func _rope(start: Vector2, end: Vector2, amount: float) -> void:
	draw_line(start, end, Color(SHADE, amount), 5.0, true)
	draw_line(start, end, Color(Lamp.GILT, amount), 1.86, true)
	draw_circle(end, 8, Color(SHADE, amount), true, -1, true)
	draw_circle(end, 5.7, Color(FIRE, amount), true, -1, true)


func _band(i: int, fabric: Node2D) -> void:
	if _steps.is_empty() or _steps[i] <= 0.0:
		return
	var roll: float = smoothstep(0, 1, _steps[i])
	var anchor := _anchors[i]
	var row := _lines[i]
	var width := row[1].x - row[0].x
	for half in 2:
		var begin := half * 0.5
		if width * (roll - begin) > 3.0:
			_panel(i, anchor, width, roll, begin, fabric)


func _panel(i: int, anchor: Vector2, width: float, roll: float, begin: float, fabric: Node2D) -> void:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var yarn := PackedVector2Array()
	var tint := PackedColorArray()
	var span := Cloth.RUNNER
	var portion := minf(0.5, roll - begin)
	var count := ceili(portion * BAYS)
	var gap := _near.y - Land.foot(_lines[i], _near.x).y
	var under := gap > 42.0 and gap < 158.0
	var pitch := [55.0, 65.0, 86.0]
	for j in count + 1:
		var u := portion * float(j) / count
		var x: float = anchor.x + width * (begin + u) * _travel[i]
		var y := Land.foot(_lines[i], x).y
		var curl := 5.0 * sin(x * 0.014 + _clock * 3.0) + 3.5 * sin(x * 0.047 - _clock * 4.0)
		var near := 1.0 - smoothstep(22, 157, absf(_near.x - x))
		var pressure := sin(PI * (begin + u) / roll) * (1.0 - roll)
		var below := Vector2(x, y + pitch[i] + curl - pressure * 24)
		if under:
			below.y -= 18 * near
		top.append(Vector2(x, y - 51 * pressure))
		bottom.append(below)
		var lift := 0.90 + 0.09 * sin(x * 0.049 + _clock * 1.7) + near * _snow * 0.26
		tint.append(Color(lift, lift, lift))
		yarn.append(Vector2((span.position.x + span.size.x * u * 2.0) / Cloth.SILK.get_width(),
				span.position.y / Cloth.SILK.get_height()))
	var patches := PackedInt32Array()
	for j in range(count, -1, -1):
		top.append(bottom[j])
		yarn.append(yarn[j] + Vector2.DOWN * span.size.y / Cloth.SILK.get_height())
		tint.append(tint[j].darkened(0.09))
		if j > 0:
			var k := count * 2 + 1 - j
			patches.append_array([j-1, j, k, j-1, k, k+1])
	RenderingServer.canvas_item_add_triangle_array(fabric.get_canvas_item(), patches, top, tint,
			yarn, PackedInt32Array(), PackedFloat32Array(), Cloth.SILK.get_rid())
	var edge := top.slice(0, count + 1)
	if begin > 0.0:
		fabric.draw_line(top[0], bottom[0], SHADE, 6.2, true)
		fabric.draw_line(top[0], bottom[0], Lamp.GILT, 3.2, true)
		var clasp := top[0].lerp(bottom[0], 0.5)
		fabric.draw_circle(clasp, 7.5, SHADE, true, -1, true)
		fabric.draw_circle(clasp, 5.0, Lamp.GILT, true, -1, true)
	fabric.draw_polyline(edge, SHADE, 5.0, true)
	fabric.draw_polyline(edge, Color("#fff3c9") if roll == 1 else Color("#cc814f"), 2.7, true)
