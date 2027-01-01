extends Node2D

# The two wing pairs hinge at the thorax. Project the outstretched tips
# at a slight angle so the lower tails lead through the upstroke.
const Kiln := preload("res://scripts/effects/EmberKiln.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const ROOT := Vector2(1152, 643)
const BODY := [Vector2(1037, 525), Vector2(1268, 525), Vector2(1268, 586), Vector2(1188, 621),
		Vector2(1182, 712), Vector2(1165, 798), Vector2(1137, 798), Vector2(1123, 703),
		Vector2(1112, 614), Vector2(1037, 580)]
const LEFT := [Vector2(1115, 614), Vector2(997, 552), Vector2(768, 552), Vector2(768, 775),
		Vector2(937, 1019), Vector2(1069, 1019), Vector2(1128, 733), Vector2(1127, 641)]
const RIGHT := [Vector2(1180, 614), Vector2(1300, 552), Vector2(1535, 552), Vector2(1535, 779),
		Vector2(1360, 1019), Vector2(1238, 1019), Vector2(1173, 737), Vector2(1179, 641)]

var _phase := 0.0
var _beat := 0.0


func fly(at: Vector2, t: float, width: float, roll: float, flight: float) -> void:
	position = at
	scale = Vector2.ONE * width / 768.0
	rotation = roll
	_phase = t
	_beat = flight
	queue_redraw()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _part(panel: Array, side: int) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var hinge := side * 22
	var angle := side * _beat * (0.41 + 0.86 * sin(_phase))
	var tilt := 0.12 + 0.05 * sin(_phase - 0.55)
	for p: Vector2 in panel:
		var local := p - ROOT
		var tip := Vector3(local.x - hinge, local.y, 0)
		tip = tip.rotated(Vector3.UP, angle).rotated(Vector3.RIGHT, tilt)
		points.append(Vector2(tip.x + hinge, tip.y))
		uv.append(p / Kiln.SHEET.get_size())
	var tint := Color(1.06, 1.02, 1.0).darkened(0.18 * absf(angle))
	draw_polygon(points, PackedColorArray([tint]), uv, Kiln.SHEET)


func _draw() -> void:
	Wash.glow(self, Vector2.ZERO, Vector2(532, 371), Color(1, 0.56, 0.06, 0.45))
	_part(LEFT, -1)
	_part(RIGHT, 1)
	_part(BODY, 0)
