extends Node2D

# The three constellations are engravings on the observatory glass.
# The stars on the gold leaf and the ones you can jump to share a colour.
const GLASS := preload("res://assets/generated/foregrounds/celestial_tableau.png")
const LENS := preload("res://scripts/effects/StarChart.gdshader")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const STAND := Rect2(978, 427, 458, 585)
enum { STAG, FISH, CRANE }
const PICTURES := [
	[Vector2(4,0), Vector2(788,0), Vector2(788,414), Vector2(194,414), Vector2(116,460), Vector2(4,460)],
	[Vector2(794,44), Vector2(1530,44), Vector2(1530,418), Vector2(794,418)],
	[Vector2(22,534), Vector2(226,417), Vector2(735,417), Vector2(735,654), Vector2(929,674),
			Vector2(929,809), Vector2(120,1021), Vector2(22,1021)],
]
const SEEDS := [
	[Vector2(354,249), Vector2(514,266)],
	[Vector2(1038,316), Vector2(1135,243), Vector2(1230,165)],
	[Vector2(346,789), Vector2(344,691), Vector2(500,675)],
]
const HEART := [Vector2(402,222), Vector2(1158,242), Vector2(450,712)]
const AMBER := Color("#ffca54")
const ICE := Color("#5df5fb")
var _image := Polygon2D.new()
var _glass := ShaderMaterial.new()
var _marks := PackedVector2Array()
var _stand: Vector2
var _origin: Vector2
var _lit := 0.0
var _time := 0.0


func project(kind: int, root: Vector2, center: Vector2, way: int, span: float) -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var scale_factor := span / (767.0 if kind == CRANE else 704.0)
	var offset := Vector2(scale_factor * way, scale_factor)
	var uv := PackedVector2Array(PICTURES[kind])
	var outline := PackedVector2Array()
	for point in uv:
		outline.append((point - HEART[kind]) * offset)
	_image.polygon = outline
	_image.uv = uv
	_image.texture = GLASS
	_image.position = center
	_glass.shader = LENS
	_image.material = _glass
	add_child(_image)
	var stand := Sprite2D.new()
	stand.texture = GLASS
	stand.region_rect = STAND
	stand.region_enabled = true
	stand.position = root + Vector2.UP * 56
	stand.scale = Vector2(way, 1) * 0.22
	add_child(stand)
	_stand = root
	_origin = stand.position + Vector2(27 * way, -34)
	for star: Vector2 in SEEDS[kind]:
		_marks.append(center + (star - HEART[kind]) * offset)


func develop(dt: float, amount: float, rider: Vector2) -> void:
	_time = fposmod(_time + dt, 100)
	_lit = move_toward(_lit, amount, dt * 3.6)
	_glass.set_shader_parameter("light", _lit)
	_glass.set_shader_parameter("rider", rider - _image.position)
	_glass.set_shader_parameter("phase", _time)
	queue_redraw()


static func star(canvas: CanvasItem, at: Vector2, r: float, ink: Color, clock: float) -> void:
	if r < 1.6:
		return
	var size := r * (1 + 0.1 * sin(clock * 4.3))
	Wash.glow(canvas, at, Vector2.ONE * size * 2.7, Color(ink, ink.a * 0.67))
	# Work near the origin. Tiny sparks at the far end of a long valley
	# otherwise lose the area of a triangle to floating-point cancellation.
	canvas.draw_set_transform(at)
	for j in 4:
		var ray := Vector2.RIGHT.rotated(float(j) * PI * 0.25) * size
		if j % 2 == 1:
			ray *= 0.43
		elif j == 2:
			ray *= 1.3
		var v := ray.orthogonal() * 0.18
		var ends := PackedVector2Array([-ray, v, ray, -v])
		canvas.draw_polygon(ends, PackedColorArray([ink, Color(Color.WHITE, ink.a), ink, Color(Color.WHITE, ink.a)]))
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_circle(at, size * 0.18, Color(Color.WHITE, ink.a), true, -1, true)


func _draw() -> void:
	var center := _image.position
	var half := (center - _origin).normalized().orthogonal()
	var aqua := Color(ICE, 0.25 + 0.2 * _lit)
	var clear := Color(ICE, 0.0)
	for i in 4:
		var drift := sin(_time * 1.38 + i) * 13
		var end := center + half * (drift + i * 56 - 82)
		var edge := half * (56 + drift * 0.52)
		draw_polygon(PackedVector2Array([_origin - half * 11, end - edge, end + edge, _origin + half * 11]),
				PackedColorArray([aqua, clear, clear, aqua]))
	for j in 29:
		var t := fposmod(_time * (0.36 + 0.06 * (j % 6)) + j * 0.31, 1.0)
		var p := _origin.lerp(center, t) + half * (t * 103 * sin(j * 4.35 + t))
		draw_circle(p, 1.2 + _lit, Color(ICE, sin(PI * t)), true, -1, true)
	Wash.glow(self, _origin, Vector2.ONE * 79, Color(ICE, 0.57 + _lit * 0.35))
	Wash.glow(self, _stand, Vector2(100, 23), Color(ICE, 0.47))
	for j in _marks.size():
		if j:
			draw_line(_marks[j - 1], _marks[j], Color(AMBER, 0.73), 1.2, true)
		star(self, _marks[j], 12.5 + _lit * 9, AMBER, _time + j)
