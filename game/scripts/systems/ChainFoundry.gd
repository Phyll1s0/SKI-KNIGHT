extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")

const SECTION := preload("res://scripts/systems/IceworksSection.gd")
const IRON := Color("#46585b")
const BRASS := Color("#c29570")
const BED := [Vector2(3490,1520),Vector2(3750,1520),Vector2(4020,1578),Vector2(4250,1590),Vector2(4490,1646),
	Vector2(4770,1680),Vector2(4980,1694),Vector2(5270,1731),Vector2(5520,1740),Vector2(5800,1703),
	Vector2(6030,1665),Vector2(6280,1620),Vector2(6480,1610),Vector2(6670,1620),
	Vector2(6880,1662),Vector2(7110,1732),Vector2(7310,1750),Vector2(7540,1741),Vector2(7690,1722),
	Vector2(7900,1664),Vector2(8080,1665),Vector2(8220,1686),Vector2(8380,1686),Vector2(8510,1650)]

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
	Span.span(self, Span.PRISM, $EchoVault.transform * $EchoVault.profile, PackedVector2Array(BED), -4)
	var backdrop := Node2D.new()
	backdrop.name = "CastingHall"
	backdrop.z_index = -5
	backdrop.draw.connect(_paint.bind(backdrop))
	add_child(backdrop)

func _solid(id: String, shape: PackedVector2Array) -> StaticBody2D:
	var hull := StaticBody2D.new()
	hull.name = id
	var col := CollisionPolygon2D.new()
	col.polygon = shape
	hull.add_child(col)
	add_child(hull)
	return hull

func _paint(c: Node2D) -> void:
	SECTION.wall(c,3520,6670)
	for beam in [[4850,1533,1686],[5110,1450,1710],[5800,1350,1703],[6125,1387,1649],[6310,1480,1618]]:
		var a := Vector2(beam[0],beam[1])
		var height := float(beam[2])-a.y+3
		c.draw_texture_rect_region(Art.PIERS,Rect2(a.x-23,a.y,46,height),Art.TIMBER_PIER,Color("#a4b9c7"))
	Art.stamp(c,Art.PRESS,Vector2(6060,1370),Vector2(154,151),Color("#b7cfdb"))
	Art.stamp(c,Art.WINCH,Vector2(6649,1618),Vector2(104,96),Color("#a0b7c2"))
