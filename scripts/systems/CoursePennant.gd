extends Node2D

# The eye of the post is fixed. Only the cloth changes shape, so a pennant
# remains planted even when the skier snaps it taut on a successful pass.
const ATLAS := preload("res://assets/generated/foregrounds/relay_pennants.webp")
const POST := Rect2(48, 0, 305, 1254)
const RED := Rect2(462, 149, 751, 385)
const BLUE := Rect2(462, 716, 751, 385)
const RING := Vector2(4, -63)
const STRIPS := 12

enum Trim { WAITING, SLACK, OPEN, OVER, TAKEN, MISSED }
var trim := Trim.WAITING
var _wave := 0.0
var _kick := 0.0
var _tension := 0.60
var _cloth := Polygon2D.new()
var _points := PackedVector2Array()

func _init() -> void:
	add_child(_cloth)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_wave = position.x * 0.05
	var faces: Array[PackedInt32Array] = []
	for i in STRIPS:
		var k := i * 2
		faces.append(PackedInt32Array([k, k+2, k+3, k+1]))
	_points.resize((STRIPS + 1) * 2)
	_cloth.texture = ATLAS
	_cloth.polygons = faces
	_cloth.position = RING
	_set_silk()
	_billow()

func _draw() -> void:
	draw_texture_rect_region(ATLAS, Rect2(-10, -81, 20, 87), POST)

func guide(speed: float, slow: float, fast: float) -> void:
	var state := Trim.SLACK if speed < slow else (Trim.OVER if speed > fast else Trim.OPEN)
	if trim != state:
		trim = state
		_set_silk()

func reset() -> void:
	trim = Trim.WAITING
	_kick = 0
	_set_silk()

func cross_gate(success: bool) -> void:
	trim = Trim.TAKEN if success else Trim.MISSED
	_kick = 1.0
	_set_silk()

func cloth_frame() -> Rect2:
	return BLUE if trim in [Trim.OPEN, Trim.TAKEN] else RED


func _set_silk() -> void:
	var patch := cloth_frame()
	var coords := PackedVector2Array()
	for i in STRIPS + 1:
		var top := patch.position + Vector2(patch.size.x * i / STRIPS, 0)
		coords.append(top)
		coords.append(top + Vector2(0, patch.size.y))
	_cloth.uv = coords

func _process(delta: float) -> void:
	if not get_viewport_rect().grow(150).has_point(get_global_transform_with_canvas().origin):
		_kick = 0.0
		return
	var pull: float = [0.60, 0.29, 0.94, 1.13, 0.84, 0.20][trim]
	_tension = move_toward(_tension, pull, delta * 4.8)
	_wave = fmod(_wave + delta * (4.0 + _tension * 5.0), TAU)
	_kick = maxf(0, _kick - delta * 2.2)
	_billow()

func _billow() -> void:
	var flick := _kick * sin((1.0 - _kick) * 7.5) * (-15.0 if trim == Trim.TAKEN else 13.0)
	for i in STRIPS + 1:
		var t := float(i) / STRIPS
		var ripple := sin(_wave - 6.2 * t) * (1.6 + 2.6 * _tension)
		var y := (1.0 - _tension) * t * t * 33.0 + (flick + ripple) * t
		var x := (22.0 + _tension * 29.0) * t
		_points[i*2] = Vector2(x, y - 8.0)
		_points[i*2+1] = Vector2(x, y + 16.0)
	_cloth.polygon = _points
