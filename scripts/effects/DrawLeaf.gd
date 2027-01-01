extends Node2D

# All six cuts share the same evening light. The rotating leaf is drawn
# about its bronze pin, but the lantern always hangs upright.
const PLATE := preload("res://assets/generated/foregrounds/lunar_span.png")
const BRIDGE := Rect2(21, 32, 1502, 159)
const TOWER := Rect2(15, 194, 469, 798)
const LAMP := Rect2(1176, 184, 176, 496)
const FOOT := Rect2(996, 704, 525, 292)
const PULLEY := Rect2(579, 201, 335, 343)
const WHEEL := Rect2(545, 561, 398, 406)
const Land := preload("res://scripts/patrol/Relief.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const PIN := Vector2(0, 14)

var _axle: Vector2
var _lamp: Sprite2D
var _wheel: Sprite2D
var _pulley: Sprite2D
var _cable := PackedVector2Array()
var _length: float
var _arm := Node2D.new()
var _tilt: float
var _side: int
var _burning := false


func _piece(root: Node2D, cut: Rect2, at: Vector2, ratio: Vector2) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = PLATE
	art.region_enabled = true
	art.region_filter_clip_enabled = true
	art.region_rect = cut
	art.position = at
	art.scale = ratio
	root.add_child(art)
	return art


func build(bed: PackedVector2Array, a: Vector2, b: Vector2, side: int, line: Vector2) -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_side = side
	_tilt = (b - a).angle()
	_length = a.distance_to(b)
	var heel := a if side > 0 else b
	_axle = heel + PIN.rotated(_tilt)
	var foot := Land.foot(bed, _axle.x)
	# Bury the wide foot in the actual grade, including the east bank.
	var tower := Polygon2D.new()
	tower.texture = PLATE
	tower.position = foot
	Land.fit_stonework(tower, foot, bed, TOWER, foot.y - _axle.y + 261)
	tower.modulate = Color("#bcc5ed")
	add_child(tower)
	var bracket := Polygon2D.new()
	bracket.texture = PLATE
	bracket.position = foot
	Land.fit_stonework(bracket, foot, bed, FOOT, (foot.y - _axle.y) * 1.38)
	add_child(bracket)

	var crown := _axle + Vector2(-6 * side, -194)
	_pulley = _piece(self, PULLEY, crown, Vector2.ONE * 0.106)
	_cable = PackedVector2Array([line, _axle, crown + Vector2(-15 * side, -3),
			crown + Vector2(0, -16), crown + Vector2(14 * side, -7), Vector2.ZERO])
	add_child(_arm)
	var beam := _piece(_arm, BRIDGE, Vector2((_length * 0.5 - 5) * side, 13),
			Vector2((_length + 13) / BRIDGE.size.x, 0.214))
	beam.flip_h = side < 0
	_wheel = _piece(self, WHEEL, _axle, Vector2.ONE * 0.098)
	_lamp = _piece(_arm, LAMP, Vector2((_length - 42) * side, 2), Vector2.ONE * 0.128)
	_lamp.offset = Vector2.UP * 240
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/effects/LanternGlass.gdshader")
	_lamp.material = material


func light(lit: bool) -> void:
	_burning = lit
	_lamp.material.set_shader_parameter("burning", lit)
	_lamp.modulate = Color(1.36, 1.22, 1.0) if lit else Color("#c1daf4")
	queue_redraw()


func lower(fraction: float) -> void:
	_arm.rotation = lerpf(-1.02 if _side > 0 else 0.92, _tilt, fraction)
	_arm.position = _axle - PIN.rotated(_arm.rotation)
	_lamp.rotation = -_arm.rotation
	_pulley.rotation = fraction * TAU * 2.0 * _side
	_wheel.rotation = fraction * TAU * _side
	_cable[-1] = _arm.transform * Vector2(_side * _length * 0.57, 13)
	queue_redraw()


func window() -> Vector2:
	return _arm.transform * _lamp.position + Vector2.UP * 43


func _draw() -> void:
	if not _lamp:
		return
	draw_polyline(_cable, Color("#291e38"), 4.6, true)
	draw_polyline(_cable, Color("#ca8e4c"), 1.67, true)
	if _burning:
		var shade := window()
		Glow.glow(self, shade, Vector2(133, 110), Color(1, 0.72, 0.29, 0.69))
		Glow.glow(self, shade + Vector2.DOWN * 43, Vector2(119, 26), Color(1, 0.84, 0.35, 0.55))
