extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const DYES := [Color("#c33032"), Color("#00788a"), Color("#bb5124"), Color("#71437e")]
const OUTLINE := Color("#362734")
const LACQUER := Color("#8d433a")
const GOLD := Color("#f8bf6b")

var _bed: PackedVector2Array
var _web := ShaderMaterial.new()
var _hue: Color
var _tassels := PackedVector2Array()
var _beat := 0.0
var _lit := 0.0
var _pin := Vector2.ZERO


func attach(parent: Node2D, profile: PackedVector2Array, tint: int) -> void:
	position = profile[0]
	z_index = -2
	parent.add_child(self)
	_bed = Transform2D(0, -position) * profile
	_hue = DYES[tint]
	var width := _bed[-1].x
	_web.shader = preload("res://scripts/effects/Brocade.gdshader")
	_web.set_shader_parameter("dye", _hue)
	_web.set_shader_parameter("width_px", width)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var span := ceili(width / 9.0)
	for i in span + 1:
		var at := Land.foot(_bed, width * i / span)
		points.append(at)
		colors.append(Color.BLACK)
	for i in range(span, -1, -1):
		points.append(points[i] + Vector2.DOWN * 33)
		colors.append(Color.WHITE)
	var panel := Polygon2D.new()
	panel.polygon = points
	# Keep the weave upright even on a concave frame. Automatic
	# triangulation can stretch one embroidered rhombus across a bend.
	var panels := []
	for i in span:
		var j := points.size() - 1 - i
		panels.append(PackedInt32Array([i, i + 1, j - 1, j]))
	panel.polygons = panels
	panel.vertex_colors = colors
	panel.material = _web
	panel.show_behind_parent = true
	add_child(panel)
	for i in floori(width / 92):
		_tassels.append(Land.foot(_bed, 46 + 92 * i))


func flutter(dt: float, x: float, tension: float) -> void:
	_beat += dt
	_pin = Land.foot(_bed, clampf(x - position.x, 0, _bed[-1].x))
	_lit = tension
	_web.set_shader_parameter("beat", _beat)
	_web.set_shader_parameter("stroke", _pin.x)
	_web.set_shader_parameter("tension", _lit)
	queue_redraw()


func _draw() -> void:
	draw_polyline(_bed, OUTLINE, 7, true)
	draw_polyline(_bed, Color("#fbe4ac"), 3, true)
	for peg: Vector2 in [_bed[0], _bed[-1]]:
		var foot := peg + Vector2.DOWN * 48
		var top := peg + Vector2.UP * 14
		draw_line(foot, top, OUTLINE, 11, true)
		draw_line(foot, top, LACQUER, 7, true)
		for y in [-8, 3, 29, 34, 43]:
			draw_line(peg + Vector2(-6, y), peg + Vector2(6, y), GOLD, 2, true)
		draw_circle(top, 6, OUTLINE, true, -1, true)
		draw_circle(top, 4.5, GOLD, true, -1, true)
	for p in _tassels:
		var response := _lit * exp(-absf(p.x - _pin.x) * 0.012)
		var pulse := p.x * 0.031 - 5.4 * _beat
		var a := p + Vector2.DOWN * 29
		var b := a + Vector2(4 + 4 * sin(pulse), 12 + 3 * sin(pulse))
		var end := b + Vector2(4 + 10 * sin(pulse + 0.6), 14) * (1.0 - 0.85 * response)
		draw_line(a, b, OUTLINE, 3.1, true)
		draw_line(a, b, GOLD, 1.4, true)
		draw_line(b, end, OUTLINE, 5.6, true)
		draw_line(b, end, _hue.lightened(0.2), 3.5, true)
		draw_circle(b, 3.4, GOLD.lerp(Color.WHITE, response), true, -1, true)
	if _lit < 0.02:
		return
	Wash.glow(self, _pin, Vector2(132, 71), Color(1, 0.62, 0.18, 0.52 * _lit))
	for i in 24:
		var t := fposmod(i * 0.13 + 1.52 * _beat, 1.0)
		var at := _pin + Vector2((68 + 29 * t) * sin(i * 5.9 + t * 2), -t * (87 + 34 * sin(i)))
		draw_line(at, at + Vector2(1 + 3 * sin(i + t), -5 - 9 * t),
				Color(1, 0.91, 0.55, _lit * sin(t * PI)), 2.1, true)
