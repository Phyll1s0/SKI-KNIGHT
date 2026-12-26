extends Node2D

const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const BRONZE := Color("#643c31")
const GOLD := Color("#ffc059")
const PITCH := Color("#e88119")

var _tube: PackedVector2Array
var _mouth: Vector2
var _end: Vector2
var _flue: Vector2
var _jar: Sprite2D
var _steam: CPUParticles2D
var _spray: CPUParticles2D
var _hot := false
var _time := 0.0
var _cut := 0.0


func greenhouse(roof: Vector2, tray: Vector2, flue: Vector2) -> void:
	_jar = Goods.at(self, Goods.SAP, tray + Vector2.DOWN * 3, 59)
	_flue = flue + Vector2.UP * 8
	_end = tray + Vector2.UP * 52
	_mouth = roof + Vector2.DOWN * 116
	_tube = PackedVector2Array([roof + Vector2.DOWN * 21, _mouth - Vector2.DOWN * 35,
		_flue + Vector2(-72, -92), _flue + Vector2(-57, -75), _flue + Vector2(-57, 0)])
	_steam = _plume(_flue, 60, 367, Color("#ffd18b"))
	_steam.direction = Vector2(-0.32, -1)
	_steam.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_steam.emission_rect_extents = Vector2(54, 2)
	_steam.gravity = Vector2(0, 85)
	_steam.spread = 14
	_fit_tap()


func spout(drop: Vector2, pine: Vector2, bank: PackedVector2Array) -> void:
	_mouth = drop + Vector2.UP * 48
	_end = drop
	var mast := Polygon2D.new()
	mast.position = Land.foot(bank, 7210)
	mast.texture = Goods.WIND
	mast.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mast.z_index = -2
	mast.modulate = Color("#c7d6e3")
	Land.fit_stonework(mast, mast.position, bank, Goods.DETAIL[Goods.MAST], 238)
	add_child(mast)
	_tube = PackedVector2Array([pine + Vector2(10, -116), pine + Vector2(25, -191),
		_mouth + Vector2.UP * 36, mast.position + Vector2.UP * 212])
	_fit_tap()


func _fit_tap() -> void:
	var pipe := Goods.at(self, Goods.PIPE, _mouth + Vector2.UP * 21, 24)
	pipe.offset = Vector2.ZERO
	pipe.rotation = -PI * 0.5
	_spray = _plume(_mouth, 26, 196, GOLD)
	_spray.one_shot = true
	_spray.explosiveness = 0.91
	_spray.spread = 71
	_spray.gravity = Vector2(0, 485)
	_spray.lifetime = 0.53


func _plume(at: Vector2, count: int, speed: float, color: Color) -> CPUParticles2D:
	var plume := CPUParticles2D.new()
	plume.emitting = false
	plume.position = at
	plume.amount = count
	plume.direction = Vector2.UP
	plume.initial_velocity_min = speed * 0.68
	plume.initial_velocity_max = speed
	plume.scale_amount_min = 2.0
	plume.scale_amount_max = 5.0
	plume.color_ramp = Gradient.new()
	plume.color_ramp.colors = PackedColorArray([color, Color("#fff4ce"), Color("#fff8e600")])
	add_child(plume)
	return plume


func heat(open: bool) -> void:
	_hot = open
	if _jar:
		_jar.modulate = Color(1.35, 1.12, 0.84) if open else Color("#aec5db")


func burst(at: Vector2) -> void:
	_spray.position = at
	_spray.restart()
	if at == _end:
		_cut = 0.7


func flow(dt: float, near: bool) -> void:
	visible = near
	if _steam:
		_steam.emitting = near and _hot
	if not near:
		return
	_time = fposmod(_time + dt, TAU)
	_cut = maxf(0.0, _cut - dt)
	queue_redraw()


func _draw() -> void:
	draw_polyline(_tube, BRONZE, 9, true)
	draw_polyline(_tube, GOLD if _hot else Color("#c08d60"), 4, true)
	for joint in _tube:
		draw_circle(joint, 7, BRONZE)
		draw_circle(joint, 4, GOLD if _hot else Color("#c08d60"))
	if _jar:
		draw_line(_flue + Vector2.LEFT * 67, _flue + Vector2.RIGHT * 67, BRONZE, 14)
		for i in range(-6, 7):
			var at := _flue + Vector2(i * 10, 0)
			draw_line(at + Vector2(-2, -6), at + Vector2(2, 5), GOLD if _hot else Color("#9ba9b6"), 4)
		var t := fposmod(_time * (3.0 if _hot else 2.0), PI) / PI
		_drop(_mouth.lerp(_end, t * t), 6)
	else:
		var tip := _end + Vector2.DOWN * (sin(4 * _time) * 3 - 42 * _cut)
		if _hot:
			tip.y += 90
		draw_line(_mouth, tip, BRONZE, 7, true)
		draw_line(_mouth, tip, GOLD, 4, true)
		_drop(tip, (10 if _hot else 16) * (1.0 - _cut))
		if _hot:
			for i in 3:
				var t := fposmod(_time * 6 + TAU * i / 3, TAU) / TAU
				_drop(_mouth.lerp(tip, t), 5)


func _drop(at: Vector2, size: float) -> void:
	var point := at - Vector2.DOWN * size * 1.85
	draw_colored_polygon(PackedVector2Array([point, at + Vector2(-size, 0), at + Vector2(size, 0)]), BRONZE)
	draw_circle(at, size + 1.5, BRONZE)
	draw_colored_polygon(PackedVector2Array([point + Vector2.DOWN * 3,
			at + Vector2(-size * 0.9, 0), at + Vector2(size * 0.9, 0)]), PITCH)
	draw_circle(at, size, PITCH)
	draw_circle(at + Vector2(-0.2, 0.24) * size, size * 0.67, GOLD)
	draw_circle(at + Vector2(-0.28, -0.35) * size, size * 0.29, Color("#fff8df"))
