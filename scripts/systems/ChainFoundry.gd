extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")

const Rig := preload("res://scripts/systems/TrailEdges.gd")
const HOIST := preload("res://assets/generated/foregrounds/astral_hoist.webp")
const WHEEL := Rect2(640, 63, 574, 574)
const FOOT := Vector2(6060, 1370)
@onready var _drive := AudioStreamPlayer2D.new()
var _bucket_origin := 0.0
var _flywheel: Sprite2D
var _head: Sprite2D

const SECTION := preload("res://scripts/systems/IceworksSection.gd")
const IRON := Color("#46585b")
const BRASS := Color("#c29570")
const BED := [Vector2(3490,1520),Vector2(3750,1520),Vector2(4020,1578),Vector2(4250,1590),Vector2(4490,1646),
	Vector2(4770,1680),Vector2(4980,1694),Vector2(5270,1731),Vector2(5520,1740),Vector2(5800,1703),
	Vector2(6030,1665),Vector2(6280,1620),Vector2(6480,1610),Vector2(6670,1620),
	Vector2(6880,1662),Vector2(7110,1732),Vector2(7310,1750),Vector2(7540,1741),Vector2(7690,1722),
	Vector2(7900,1664),Vector2(8080,1665),Vector2(8220,1684),Vector2(8380,1684),Vector2(8510,1650)]

func _ready() -> void:
	var shape := PackedVector2Array(BED)
	shape.append_array(PackedVector2Array([Vector2(BED[-1].x,1940),Vector2(3490,1940)]))
	var ground := _solid("CastFloor",shape)
	# Bury the last plank and the feet of the arches in the same snow face.
	ground.z_index = -1
	var bed := PackedVector2Array(BED)
	bed[0] = Vector2(3520,1520)
	ground.draw.connect(SECTION.floor_face.bind(ground,bed))
	_solid("EndWall",PackedVector2Array([Vector2(8434,640),Vector2(8510,640),Vector2(8510,1770),Vector2(8434,1770)]))
	Art.place(self,"BlueButtress",Art.CRAG,Vector2(8580,1694),Vector2(357,760),Color("#4779a5"),-4)
	Art.place(self,"SplitIce",Art.SERAC,Vector2(8544,1694),Vector2(315,344),Color("#72b2d5"),-2).flip_h = true
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
	Span.beneath($LoadingRack, Span.TRESTLE, 4765, 5332, _bed_y, -4)
	Span.beneath($PressWalk, Span.FOUNDRY, 5705, 6250, _bed_y, -4, true)
	Span.beneath($LoadingRack, Span.FOUNDRY, 4690, 4802, _bed_y, -4, true)
	Span.span(self, Span.PRISM, $EchoVault.transform * $EchoVault.profile, bed, -4)
	var backdrop := Node2D.new()
	backdrop.name = "CastingHall"
	backdrop.z_index = -5
	backdrop.draw.connect(_paint.bind(backdrop))
	add_child(backdrop)
	# Work in the press's original atlas coordinates; only the piston travels.
	backdrop.position = FOOT - Vector2(77,151)
	backdrop.scale = Vector2(154,151) / Art.PRESS.size
	backdrop.modulate = Color("#b7cfdb")
	_head = Rig.piece(backdrop, Rect2(Art.PRESS.position + Vector2(178,254),Vector2(126,116)),
		Vector2(126,116), Art.WORKS)
	_head.show_behind_parent = true
	_flywheel = Rig.piece(backdrop, WHEEL, Vector2(162,162), HOIST)
	_flywheel.position = Vector2(419,321)
	_flywheel.modulate = Color("#b69c87")
	_drive.name = "LineShaft"
	_drive.position = FOOT + Vector2(-200,0)
	_drive.stream = preload("res://assets/audio/foundry_drive.wav")
	_drive.bus = "Trail"
	_drive.max_distance = 1220.0
	_drive.volume_db = -21.0
	add_child(_drive)
	_bucket_origin = $Bucket.position.x
	_update_drive()

func _physics_process(_dt: float) -> void:
	var listener := get_canvas_transform().affine_inverse() * get_viewport_rect().get_center()
	var nearby := listener.distance_squared_to(_drive.global_position) < _drive.max_distance ** 2
	if nearby != _drive.playing:
		if nearby:
			_drive.play()
		else:
			_drive.stop()
	if nearby:
		_update_drive()

func _update_drive() -> void:
	var travel: float = $Bucket.position.x - _bucket_origin
	_flywheel.rotation = travel / 23.0
	# One slow lift and a short downstroke per half crossing. Cam stops at the dock.
	var cam := fposmod(travel * 2.0 / $Bucket.travel_offset.x, 1.0)
	var lift := smoothstep(0.0, 0.72, cam) - smoothstep(0.72, 1.0, cam)
	_head.position = Vector2(241, 330 - lift * 43)
	_drive.pitch_scale = 0.90 + lift * 0.10

func _solid(id: String, shape: PackedVector2Array) -> StaticBody2D:
	var hull := StaticBody2D.new()
	hull.name = id
	var col := CollisionPolygon2D.new()
	col.polygon = shape
	hull.add_child(col)
	add_child(hull)
	return hull

func _bed_y(x: float, _top: float) -> float:
	return preload("res://scripts/systems/RidgeContour.gd").height_at(PackedVector2Array(BED), x)

func _paint(c: Node2D) -> void:
	# Retain both uprights, the die and the upper sleeve around the moving head.
	for strip in [Rect2(0,0,511,254), Rect2(0,254,178,116),
			Rect2(304,254,207,116), Rect2(0,370,511,141)]:
		c.draw_texture_rect_region(Art.WORKS, strip, Rect2(Art.PRESS.position + strip.position, strip.size))
	c.draw_texture_rect_region(Art.WORKS, Rect2(217,254,49,21),
		Rect2(Art.PRESS.position + Vector2(217,257), Vector2(49,21)))
