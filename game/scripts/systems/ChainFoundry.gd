extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")

const SECTION := preload("res://scripts/systems/IceworksSection.gd")
const IRON := Color("#46585b")
const BRASS := Color("#c29570")
const BED := [Vector2(3490,1520),Vector2(3750,1520),Vector2(4020,1578),Vector2(4250,1590),Vector2(4490,1646),
	Vector2(4770,1680),Vector2(4980,1694),Vector2(5270,1731),Vector2(5520,1740),Vector2(5800,1703),
	Vector2(6030,1665),Vector2(6280,1620),Vector2(6480,1610),Vector2(6670,1620)]

func _ready() -> void:
	var shape := PackedVector2Array(BED)
	shape.append_array(PackedVector2Array([Vector2(6670,1940),Vector2(3490,1940)]))
	_solid("CastFloor",shape)
	_solid("EndWall",PackedVector2Array([Vector2(6640,1090),Vector2(6670,1090),Vector2(6670,1710),Vector2(6640,1710)]))
	var backdrop := Node2D.new()
	backdrop.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	backdrop.z_index = -5
	backdrop.draw.connect(_paint.bind(backdrop))
	add_child(backdrop)

func _solid(id: String, shape: PackedVector2Array) -> void:
	var hull := StaticBody2D.new()
	hull.name = id
	var col := CollisionPolygon2D.new()
	col.polygon = shape
	hull.add_child(col)
	add_child(hull)

func _paint(c: Node2D) -> void:
	var bed := PackedVector2Array(BED)
	bed[0] = Vector2(3520,1520)
	SECTION.wall(c,bed[0].x,bed[-1].x)
	SECTION.floor_face(c,bed)
	for beam in [[4850,1533,1686],[5110,1450,1710],[5800,1350,1703],[6125,1387,1649],[6310,1480,1618]]:
		var a := Vector2(beam[0],beam[1])
		var height := float(beam[2])-a.y+3
		c.draw_texture_rect_region(Art.PIERS,Rect2(a.x-23,a.y,46,height),Art.TIMBER_PIER,Color("#a4b9c7"))
	Art.stamp(c,Art.PRESS,Vector2(6060,1370),Vector2(154,151),Color("#b7cfdb"))
	Art.stamp(c,Art.WINCH,Vector2(6649,1618),Vector2(104,96),Color("#a0b7c2"))
