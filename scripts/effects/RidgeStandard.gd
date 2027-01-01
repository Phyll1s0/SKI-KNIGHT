extends Node2D

# The three lamps are visible even with the old flag furled. Their brass
# numbers repeat on the pennant course, the descent and the home doorway.
const Lamp := preload("res://scripts/effects/DoorLight.gd")
const Star := preload("res://scripts/effects/StarChart.gd")
const SILK := preload("res://assets/generated/foregrounds/homestead_silk.png")
const FLAG := Rect2(8, 17, 2150, 411)
const RUNNER := Rect2(26, 474, 2115, 218)
const RISE := 292.0
const EYE := Vector2(0, -232)
const HUB := Vector2(14, -120)
const ROOM := ["低旗阵", "蓝旗阵", "上弦旗"]
const COLS := 32
const SPAN := 463.0
const HEM := 89.0

var hoisted := false
var _lamps: Array[Lamp] = []
var _light: Array[float] = []
var _lit: Array[bool] = []
var _cloth := Polygon2D.new()
var _rider: CharacterBody2D
var _clock := 0.0
var _roll := 0.0
var _bar := 0.0
var _length := 0.0
var _grip := Vector2.INF
var _swirl := 0.0
var _points := PackedVector2Array()
var _thread := Node2D.new()


func mount(stop) -> Sprite2D:
	name = "RidgeStandard"
	stop.add_child(self)
	_rider = stop.rider
	for i in 3:
		var lamp := Lamp.new()
		lamp.hang(self, i, 92)
		_lamps.append(lamp)
		_light.append(0.0)
		_lit.append(false)
	add_child(_cloth)
	_cloth.texture = SILK
	_cloth.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var seam := PackedVector2Array()
	var patches: Array[PackedInt32Array] = []
	for i in COLS + 1:
		var u := i / float(COLS)
		var x := FLAG.end.x - FLAG.size.x * u
		seam.append(Vector2(x, FLAG.position.y))
		seam.append(Vector2(x, FLAG.end.y))
		var k := i * 2
		if i > 0:
			patches.append(PackedInt32Array([k - 2, k - 1, k + 1, k]))
	_points.resize(seam.size())
	_cloth.uv = seam
	_cloth.polygons = patches
	var mast := Lamp.piece(self, Lamp.MAST, Vector2(0, 6), RISE + 6.0)
	add_child(_thread)
	_thread.draw.connect(_numbers)
	return mast


func refresh(raised: bool) -> void:
	hoisted = raised
	_roll = 1.0 if hoisted else 0.0
	for i in 3:
		_lit[i] = raised or GameManager.has_story_flag(Lamp.JOBS[i])
		_light[i] = float(_lit[i])
	_pose(0.0)


func start() -> void:
	_roll = 0.0
	_pose(0.0)


func missing() -> String:
	for i in 3:
		if not _lit[i]:
			return ROOM[i] + "　从桥头跳到对岸，点亮屋灯"
	return ""


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or absf(_rider.global_position.x - global_position.x) > 1610:
		return
	_clock = fposmod(_clock + dt, 20 * TAU)
	if hoisted:
		_roll = minf(1.0, _roll + dt * 0.54)
	_pose(dt)


func _pose(dt: float) -> void:
	var up := smoothstep(0.0, 0.43, _roll)
	_bar = lerpf(-137, -157, up)
	_grip = Vector2.INF
	if hoisted and _roll < 0.27:
		var palm: Vector2 = _rider.work_grip("haul")
		if palm.is_finite() and absf(palm.x - global_position.x) < 101:
			_grip = to_local(palm)
	_length = smoothstep(0.19, 0.93, _roll)
	_swirl = sin(PI * _length)
	_cloth.self_modulate = Color("#918aa4").lerp(Color.WHITE, _length)
	for i in COLS + 1:
		var t := float(i) / COLS
		var wave := sin(_clock * 4.35 - t * 8.3) + 0.32 * sin(_clock * 6.1 - t * 17.0)
		var sag := t * (4 + wave * 8 + _swirl * sin(t * PI) * 18)
		var x := -lerpf(43, SPAN, _length) * t
		var y := _bar - HEM + sag + 5
		_points[2*i] = Vector2(x, y)
		_points[2*i+1] = Vector2(x + t * wave * 4, y + HEM)
	_cloth.polygon = _points
	for i in 3:
		var house := _lamps[i]
		house.position = Vector2(-lerpf(323 - 97 * i, 390 - 128 * i, _length), _bar + 11.0)
		house.rotation = 0.06 * sin(_clock * 2.1 - i * 0.73) + _swirl * 0.27 * sin(_clock * 7 - i)
		var flash := maxf(0.0, 1.0 - absf(6.0 * _roll - i - 2.4))
		_light[i] = move_toward(_light[i], float(_lit[i]), dt * 3.1)
		house.light(_light[i] + 0.7 * flash)
		house.modulate = Color("#8c9cc1").lerp(Color.WHITE, _light[i])
	queue_redraw()
	_thread.queue_redraw()


func _draw() -> void:
	# The spar hangs from the eye at the top of the post.
	var end := Vector2(_lamps[0].position.x - 21, _bar)
	draw_line(EYE, end, Lamp.INK, 4, true)
	draw_line(EYE, end, Color("#d2a465"), 1.8, true)
	draw_line(end, Vector2(0, _bar), Lamp.INK, 8, true)
	draw_line(end, Vector2(0, _bar), Color("#b68042"), 4, true)
	for lamp in _lamps:
		var loop := lamp.position
		draw_line(loop + Vector2.UP * 13, loop, Lamp.INK, 4.6, true)
		draw_line(loop + Vector2.UP * 13, loop, Lamp.GILT, 1.8, true)
		draw_circle(loop + Vector2.UP * 11, 4.1, Lamp.GILT, true, -1, true)


func _numbers() -> void:
	if _grip.is_finite():
		_thread.draw_line(_grip, HUB, Lamp.INK, 5, true)
		_thread.draw_line(_grip, HUB, Lamp.GILT, 2.2, true)
	if _length < 0.76:
		return
	# Embroidered, not a screen overlay. Follow the upper seam of the
	# cloth, leaving the houses and the three larger plaques unobstructed.
	var ink := Color(Lamp.GILT, smoothstep(0.76, 1.0, _length))
	for i in 3:
		var point := _points[2 * (11 - i * 4)] + Vector2(-11, 28)
		_thread.draw_string(Lamp.FACE, point, Lamp.NUMBERS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, ink)
	if _swirl > 0.0:
		for i in 22:
			var t := float(i) / 22.0
			var at := Vector2(-SPAN * _length * t, _bar + 19 + sin(_clock * 6 - t * 8) * 0.16 * _length * i * i)
			Star.star(_thread, at, _swirl * (3 + i % 4), Lamp.GILT, _clock + i)
